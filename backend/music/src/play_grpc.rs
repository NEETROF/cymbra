// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

//! The play module's gRPC **server** adapter (change: add-play-activity-profile):
//! exposes `PlayService` by translating each RPC into a [`PlayModule`] call. The
//! caller's identity comes from the internal-token interceptor (request
//! extension), never the body; ingestion is scoped to that caller and the
//! activity read is gated fail-closed inside the module.

// tonic's `Status` makes `Result<_, Status>` large; unavoidable on the generated
// service signatures.
#![allow(clippy::result_large_err)]

use std::sync::Arc;

use cymbra_platform::AuthIdentity;
use tonic::{Request, Response, Status};

use crate::catalog_search::CatalogSearchRepo;
use crate::curation_rewards::CurationRewardsSink;
use crate::erasure::{ErasureMarks, predates_erasure};
use crate::module::{DrumsEligibility, is_rateable_catalog_score};
use crate::piece_runs::{
    MAX_PLACE_CHANGES, PieceProgress, PieceRun, PlaceChange, PlaceState, PlayedWay,
};
use crate::play_core::local_day;
use crate::play_module::{PieceCard, PlayModule, PlayedPiece, RecordInput, RecordPracticeInput};
use crate::proto::{
    CatalogLocalizedName, DayActivity as ProtoDayActivity, GetPlayActivityRequest,
    GetPlayActivityResponse, GetStreakRequest, GetStreakResponse, ListPlayedPiecesRequest,
    ListPlayedPiecesResponse, PartBest as ProtoPartBest, PieceProgress as ProtoPieceProgress,
    PieceRun as ProtoPieceRun, PlaceState as ProtoPlaceState, PlayedPiece as ProtoPlayedPiece,
    PlayedPieceCard, PlayedWay as ProtoPlayedWay, RecordPlaySessionRequest,
    RecordPlaySessionResponse, RecordPracticeRequest, RecordPracticeResponse, RecoverStreakRequest,
    RecoverStreakResponse, RunTry as ProtoRunTry, SetPlacesRequest, SetPlacesResponse,
    StreakStanding as ProtoStreakStanding,
    play_service_server::{PlayService, PlayServiceServer},
};
use crate::streak_core::RecoverDecision;
use crate::streak_module::{StreakModule, StreakStanding};

/// Wraps the play module as a tonic `PlayService`.
pub struct PlayGrpc {
    module: Arc<PlayModule>,
    rewards: Option<Arc<dyn CurationRewardsSink>>,
    catalog: Option<Arc<dyn CatalogSearchRepo>>,
    /// Practice streak (change: add-practice-streak): advanced on each ingested
    /// session and read by the streak RPCs. `None` where the streak is not wired
    /// — ingest is then unchanged and the streak RPCs report a flat zero, so a
    /// deployment without it stays fully functional (design Rollback).
    streak: Option<Arc<StreakModule>>,
    /// Recognises a session played before the player erased their Music data.
    erasures: ErasureMarks,
    /// Who may see drum pieces. Unwired, nobody (change: add-music-played-pieces).
    drums: Option<Arc<dyn DrumsEligibility>>,
}

impl PlayGrpc {
    pub fn new(module: Arc<PlayModule>) -> Self {
        Self {
            module,
            rewards: None,
            catalog: None,
            streak: None,
            erasures: ErasureMarks::default(),
            drums: None,
        }
    }

    /// Wire the drum audience, which decides whether drum pieces are listed.
    pub fn with_drums(mut self, drums: Arc<dyn DrumsEligibility>) -> Self {
        self.drums = Some(drums);
        self
    }

    /// Wire the practice-streak seam (change: add-practice-streak). Like the
    /// rewards seam this lives at the composition edge rather than inside
    /// [`PlayModule`]: the streak is a retention mechanic layered on the ingest,
    /// not part of what recording a session means.
    pub fn with_streak(mut self, streak: Arc<StreakModule>) -> Self {
        self.streak = Some(streak);
        self
    }

    /// Wire the curation-rewards seam so an ingested play session records the
    /// coverage **engagement** signal (change: add-post-play-rating-prompt).
    ///
    /// This lives here, at the composition seam, rather than inside [`PlayModule`]:
    /// play ingest has nothing to do with rewards, and threading a rewards
    /// dependency through the module would couple two unrelated capabilities. It
    /// exists for the offline case — a score opened from the encrypted local cache
    /// never fetches bytes, so the player-open signal never fires for it, and the
    /// session ingest is the only server-observed evidence that it was played.
    ///
    /// `catalog` is required to tell a catalog score from anything else: a session's
    /// `score_id` is whatever the player ranked by, which for a **user upload** is a
    /// UUID from `music.user_scores`. Only a real, rateable catalog score may be
    /// recorded.
    pub fn with_rewards(
        mut self,
        rewards: Arc<dyn CurationRewardsSink>,
        catalog: Arc<dyn CatalogSearchRepo>,
    ) -> Self {
        self.rewards = Some(rewards);
        self.catalog = Some(catalog);
        self
    }

    /// Wire the erasure marks (change: add-music-data-erasure), so a session played
    /// before an erasure is acknowledged and has no effect.
    pub fn with_erasures(mut self, erasures: ErasureMarks) -> Self {
        self.erasures = erasures;
        self
    }

    /// Whether the session was played before its player erased their Music data. An
    /// unreadable mark fails the call: the client keeps the session and retries.
    async fn erased_since(&self, user_id: &str, played_at_ms: i64) -> Result<bool, Status> {
        let erased_at = self.erasures.erased_at(user_id).await?;
        Ok(predates_erasure(played_at_ms, erased_at))
    }

    /// Mountable tonic server.
    pub fn into_server(self) -> PlayServiceServer<Self> {
        PlayServiceServer::new(self)
    }

    /// Record the coverage engagement signal for a just-ingested session,
    /// best-effort.
    ///
    /// Only a **rateable catalog** score counts, and that has to be *resolved*, not
    /// guessed: a session's `score_id` is whatever the player ranked by — a slug for
    /// a bundled piece (`"ode-to-joy"`), a `music.user_scores` UUID for an upload, a
    /// `music.catalog_scores` UUID for a catalog score. Only the last is rateable,
    /// and only it satisfies `score_engagements`' foreign key. Anything else is
    /// skipped silently: playing your own upload is perfectly normal, not an anomaly
    /// worth logging.
    ///
    /// A genuine failure only costs the user coverage points on a later rating — it
    /// never fails the ingest, which the client is waiting on as its persisted-ack.
    async fn record_engagement(&self, user_id: &str, score_id: Option<&str>) {
        let (Some(rewards), Some(catalog), Some(score_id)) =
            (&self.rewards, &self.catalog, score_id)
        else {
            return;
        };
        match is_rateable_catalog_score(catalog.as_ref(), score_id).await {
            Ok(true) => {}
            Ok(false) => return, // a bundled piece or a user upload — not rateable
            Err(e) => {
                tracing::warn!(
                    user_id = %user_id, score_id = %score_id, error = %e,
                    "curation: could not resolve played score, engagement skipped"
                );
                return;
            }
        }
        if let Err(e) = rewards.record_engagement(user_id, score_id).await {
            tracing::warn!(
                user_id = %user_id, catalog_id = %score_id, error = %e,
                "curation: play engagement not recorded"
            );
        }
    }

    /// The piece's catalog difficulty, for the play award's weighting (change:
    /// add-play-rewards, task 4.2). Resolved through the SAME `CatalogSearchRepo`
    /// seam that already tells a catalog score from an upload here.
    ///
    /// `None` for a bundled piece, a user upload, an unleveled catalog row, or a
    /// catalog read that failed — every one of which weighs **neutrally**, never
    /// zero: a missing level is a metadata gap, not a reason to tell a player their
    /// run was worthless (design D7).
    async fn piece_level(&self, score_id: &str) -> Option<String> {
        let catalog = self.catalog.as_ref()?;
        match catalog.hit_by_id(score_id, true).await {
            Ok(hit) => hit.and_then(|h| h.level),
            Err(e) => {
                tracing::warn!(
                    score_id = %score_id, error = %e,
                    "play rewards: could not resolve piece difficulty, weighing it neutrally"
                );
                None
            }
        }
    }

    /// Award performance points for a just-stored session, best-effort (change:
    /// add-play-rewards, design D5).
    ///
    /// **Never fails the ingest.** The client's outbox treats a failed call as
    /// undelivered and retries the whole session, so a player would see their run
    /// "not saved" because points could not be written. A lost award is a handful
    /// of points; a failed ack is a user-visible bug. Returns the points awarded,
    /// which the ack carries back (0 when the seam is not wired).
    ///
    /// A session with no `score_id` awards nothing: the per-piece diminishing curve
    /// has nothing to count against, and paying an unidentifiable piece would be
    /// precisely the infinite well the curve exists to close.
    async fn award_performance(
        &self,
        user_id: &str,
        score_id: Option<&str>,
        accuracy_pct: f32,
        session_id: &str,
    ) -> i32 {
        let (Some(rewards), Some(score_id)) = (&self.rewards, score_id) else {
            return 0;
        };
        let level = self.piece_level(score_id).await;
        match rewards
            .award_performance(user_id, score_id, accuracy_pct, level, session_id)
            .await
        {
            Ok(points) => points as i32,
            Err(e) => {
                tracing::warn!(
                    user_id = %user_id, score_id = %score_id, error = %e,
                    "play rewards: performance award not recorded"
                );
                0
            }
        }
    }

    /// Award the once-a-day practice award for a just-stored practice session,
    /// best-effort — same ack contract as [`Self::award_performance`].
    async fn award_practice(
        &self,
        user_id: &str,
        score_id: Option<String>,
        practiced_at_ms: i64,
        tz_offset: i32,
    ) -> i32 {
        let Some(rewards) = &self.rewards else {
            return 0;
        };
        // The PLAYER's local day, not the server's: the same bucketing the heatmap
        // and the streak badges use, so midnight UTC falling mid-evening never
        // costs someone their daily award (design D3).
        let day = local_day(practiced_at_ms, tz_offset).to_string();
        match rewards.award_practice(user_id, &day, score_id).await {
            Ok(points) => points as i32,
            Err(e) => {
                tracing::warn!(
                    user_id = %user_id, local_day = %day, error = %e,
                    "play rewards: practice award not recorded"
                );
                0
            }
        }
    }

    /// Advance the practice streak for a just-ingested session, best-effort.
    ///
    /// Deliberately non-fatal: the ingest's success IS the client's persisted-ack
    /// for a durable outbox entry, and losing a streak day is a far smaller harm
    /// than making the client re-send a session it already delivered. A retried
    /// delivery re-advances harmlessly — the same local day is a no-op.
    async fn advance_streak(&self, user_id: &str, played_at_ms: i64, tz_offset_minutes: i32) {
        let Some(streak) = &self.streak else { return };
        if let Err(e) = streak
            .record_play(user_id, played_at_ms, tz_offset_minutes)
            .await
        {
            tracing::warn!(
                user_id = %user_id, error = %e,
                "streak: play not counted toward the practice streak"
            );
        }
    }

    /// The caller's local day, from the offset they report — the same day
    /// convention the ingest buckets by, so the chip and the ingest can never
    /// disagree about whether today is already secured.
    fn today_for(tz_offset_minutes: i32) -> chrono::NaiveDate {
        crate::play_core::local_day(chrono::Utc::now().timestamp_millis(), tz_offset_minutes)
    }
}

/// Map a standing to the wire shape. `recoverable` is true only for an offer the
/// user can actually accept, so the app has exactly one condition to test.
fn to_proto_standing(s: &StreakStanding) -> ProtoStreakStanding {
    let (recoverable, recover_cost, recoverable_streak) = match s.recover {
        RecoverDecision::Allow { restored, cost } => (true, cost, restored),
        // Not on offer — but still report what it WOULD cost so the app can
        // explain an unaffordable break rather than silently hiding it.
        RecoverDecision::InsufficientPoints { needed, .. } => (false, needed, s.state.current),
        _ => (false, 0, 0),
    };
    ProtoStreakStanding {
        // The LIVE run, zero once it is broken — a stored count that nothing
        // decays must never reach the chip raw (see `display_streak`).
        current: s.display_streak() as i32,
        longest: s.state.longest as i32,
        played_today: s.played_today,
        recoverable,
        recover_cost: recover_cost as i32,
        recoverable_streak: recoverable_streak as i32,
    }
}

fn to_proto_piece(p: PlayedPiece) -> ProtoPlayedPiece {
    ProtoPlayedPiece {
        catalog_id: p.piece.catalog_id,
        own_score_id: p.piece.own_score_id,
        included_id: p.piece.included_id,
        last_played_at_ms: p.piece.last_played_at_ms,
        best_sync_pct: p.piece.best_sync_pct,
        card: p.card.map(to_proto_card),
        progress: Some(to_proto_progress(p.piece.progress)),
    }
}

fn to_proto_progress(p: PieceProgress) -> ProtoPieceProgress {
    ProtoPieceProgress {
        best_mastering_pct: p.best_mastering_pct,
        one_handed: p.one_handed,
        part_bests: p
            .part_bests
            .into_iter()
            .map(|b| ProtoPartBest {
                way: to_proto_way(b.way).into(),
                score: b.score,
                muted_kit_pieces: b.muted,
            })
            .collect(),
        run_count: p.run_count as i32,
        tries: p
            .tries
            .into_iter()
            .map(|t| ProtoRunTry {
                session_id: t.session_id,
                played_at_ms: t.played_at_ms,
                score: t.score,
                way: to_proto_way(t.way).into(),
                muted_kit_pieces: t.muted,
            })
            .collect(),
        place: p.place.map(|s| ProtoPlaceState {
            held: s.held,
            changed_at_ms: s.changed_at_ms,
            started_at_ms: s.started_at_ms,
        }),
    }
}

fn to_proto_way(way: PlayedWay) -> ProtoPlayedWay {
    match way {
        PlayedWay::Whole => ProtoPlayedWay::Whole,
        PlayedWay::RightHand => ProtoPlayedWay::RightHand,
        PlayedWay::LeftHand => ProtoPlayedWay::LeftHand,
        PlayedWay::PartOfKit => ProtoPlayedWay::PartOfKit,
    }
}

fn from_proto_run(r: ProtoPieceRun) -> PieceRun {
    let way = match r.way() {
        ProtoPlayedWay::Unspecified | ProtoPlayedWay::Whole => PlayedWay::Whole,
        ProtoPlayedWay::RightHand => PlayedWay::RightHand,
        ProtoPlayedWay::LeftHand => PlayedWay::LeftHand,
        ProtoPlayedWay::PartOfKit => PlayedWay::PartOfKit,
    };
    PieceRun {
        score: r.score,
        way,
        muted: r.muted_kit_pieces,
        at_speed: r.at_speed,
        without_wait: r.without_wait,
        one_handed: r.one_handed,
    }
}

fn to_proto_card(c: PieceCard) -> PlayedPieceCard {
    PlayedPieceCard {
        title: c.title,
        composer: c.composer,
        localized_names: c
            .names
            .into_iter()
            .map(|n| CatalogLocalizedName {
                lang: n.lang,
                title: n.title,
                composer: n.composer,
            })
            .collect(),
        level: c.level,
        instrument: c.instrument.as_str().to_string(),
        opening_notes: c.opening_notes,
        time_sig: c.time_sig,
        tempo_bpm: c.tempo_bpm,
    }
}

fn caller<T>(req: &Request<T>) -> Result<String, Status> {
    req.extensions()
        .get::<AuthIdentity>()
        .map(|id| id.user_id.clone())
        .ok_or_else(|| Status::unauthenticated("missing identity"))
}

#[tonic::async_trait]
impl PlayService for PlayGrpc {
    async fn record_play_session(
        &self,
        req: Request<RecordPlaySessionRequest>,
    ) -> Result<Response<RecordPlaySessionResponse>, Status> {
        let owner = caller(&req)?;
        let r = req.into_inner();
        // Checked before any effect: acknowledged so an old queue empties, never stored.
        if self.erased_since(&owner, r.played_at_ms).await? {
            return Ok(Response::new(RecordPlaySessionResponse {
                points_awarded: 0,
            }));
        }
        // A percussion session engages every artifact exactly like a keyboard one
        // (change: add-drum-scoring): instrument-aware scoring now exists, so the
        // interim's three fail-closed branches here (engagement, award, streak)
        // are lifted and this handler is instrument-agnostic again — it no longer
        // resolves the played piece's instrument at all.
        //
        // Nothing is retroactive: every effect below is keyed to THIS ingest event
        // (the session id for the award, the player's local day for the streak),
        // applied at ingest time only, so the sessions stored during the interim
        // stay inert — no pass re-scans them.
        //
        // Playing a catalog score is genuine engagement for coverage points (change:
        // add-post-play-rating-prompt) — recorded before the ingest so it is not lost
        // if the ingest fails, and idempotent per (user, score) at the repo.
        self.record_engagement(&owner, r.score_id.as_deref()).await;
        let session_id = r.session_id.clone();
        let score_id = r.score_id.clone();
        let accuracy = r.overall_sync_pct;

        let (played_at_ms, tz_offset_minutes) = (r.played_at_ms, r.tz_offset_minutes);
        // A successful return IS the persisted-ack the client waits for.
        self.module
            .record_session(
                &owner,
                RecordInput {
                    session_id: r.session_id,
                    score_id: r.score_id,
                    played_at_ms: r.played_at_ms,
                    tz_offset_minutes: r.tz_offset_minutes,
                    overall_sync_pct: r.overall_sync_pct,
                    session_result_json: r.session_result_json,
                    run: r.run.map(from_proto_run),
                },
            )
            .await?;
        // The run is stored; now pay for it (change: add-play-rewards). Keyed on the
        // session id, so this is exactly-once even though the ingest is
        // at-least-once — and best-effort, so a failure to pay never fails the ack.
        // A percussion session pays through this same floor/curve/weight/cap
        // (change: add-drum-scoring): the floor reads the percussion blend and the
        // weight the piece's (now honestly graded) catalog level, so the anti-
        // farming configuration is one, not two.
        let points_awarded = self
            .award_performance(&owner, score_id.as_deref(), accuracy, &session_id)
            .await;
        // Playing on a day keeps the practice streak alive (change:
        // add-practice-streak). After the durable record, so the ack the client
        // waits for still means "your session is stored". The streak measures
        // showing up, which is instrument-agnostic.
        self.advance_streak(&owner, played_at_ms, tz_offset_minutes)
            .await;
        Ok(Response::new(RecordPlaySessionResponse { points_awarded }))
    }

    async fn record_practice(
        &self,
        req: Request<RecordPracticeRequest>,
    ) -> Result<Response<RecordPracticeResponse>, Status> {
        let owner = caller(&req)?;
        let r = req.into_inner();
        if self.erased_since(&owner, r.practiced_at_ms).await? {
            return Ok(Response::new(RecordPracticeResponse { points_awarded: 0 }));
        }
        let score_id = r.score_id.clone();
        let practiced_at_ms = r.practiced_at_ms;
        let tz_offset_minutes = r.tz_offset_minutes;
        // A successful return IS the persisted-ack the client's outbox waits for.
        self.module
            .record_practice(
                &owner,
                RecordPracticeInput {
                    session_id: r.session_id,
                    score_id: r.score_id,
                    practiced_at_ms: r.practiced_at_ms,
                    tz_offset_minutes: r.tz_offset_minutes,
                    run: r.run.map(from_proto_run),
                },
            )
            .await?;
        // Showing up is worth acknowledging, once for the player's local day
        // (change: add-play-rewards). Best-effort, exactly like the scored path.
        let points_awarded = self
            .award_practice(&owner, score_id, practiced_at_ms, tz_offset_minutes)
            .await;
        // Drilling a passage keeps the streak alive exactly like a scored run
        // (change: add-practice-streak). The streak answers "did you sit down at
        // the keyboard today", which is the same line the activity heatmap and
        // the consistency badges already draw — and the alternative punished the
        // player who worked hardest on the day they worked hardest.
        self.advance_streak(&owner, practiced_at_ms, tz_offset_minutes)
            .await;
        Ok(Response::new(RecordPracticeResponse { points_awarded }))
    }

    async fn get_play_activity(
        &self,
        req: Request<GetPlayActivityRequest>,
    ) -> Result<Response<GetPlayActivityResponse>, Status> {
        let viewer = caller(&req)?;
        let r = req.into_inner();
        // An empty target means "my own activity" (convenience for the self view).
        let target = if r.user_id.is_empty() {
            viewer.clone()
        } else {
            r.user_id
        };
        let today = chrono::Utc::now().date_naive();
        let activity = self.module.play_activity(&viewer, &target, today).await?;
        Ok(Response::new(GetPlayActivityResponse {
            days: activity
                .days
                .into_iter()
                .map(|d| ProtoDayActivity {
                    day: d.day.to_string(),
                    count: d.count as i32,
                    avg_sync_pct: d.avg_sync_pct,
                    practice_count: d.practice_count as i32,
                })
                .collect(),
            total_sessions: activity.total_sessions as i32,
            total_practices: activity.total_practices as i32,
        }))
    }

    async fn list_played_pieces(
        &self,
        req: Request<ListPlayedPiecesRequest>,
    ) -> Result<Response<ListPlayedPiecesResponse>, Status> {
        let owner = caller(&req)?;
        let staff = req.extensions().get::<AuthIdentity>().is_some_and(|id| {
            cymbra_platform::guard::is_staff_in_scope(id, cymbra_platform::MUSIC_SCOPE)
        });
        let eligible = match &self.drums {
            Some(drums) => drums.eligible_for_percussion(&owner, staff).await,
            None => false,
        };
        let pieces = self.module.played_pieces(&owner, eligible).await?;
        Ok(Response::new(ListPlayedPiecesResponse {
            pieces: pieces.into_iter().map(to_proto_piece).collect(),
        }))
    }

    async fn set_places(
        &self,
        req: Request<SetPlacesRequest>,
    ) -> Result<Response<SetPlacesResponse>, Status> {
        let owner = caller(&req)?;
        let changes = req.into_inner().changes;
        if changes.len() > MAX_PLACE_CHANGES {
            return Err(Status::invalid_argument("too many places"));
        }
        // One reading for all: a change from before an erasure is acknowledged and dropped.
        let erased_at = self.erasures.erased_at(&owner).await?;
        let changes = changes
            .into_iter()
            .filter_map(|c| {
                let state = c.state?;
                Some(PlaceChange {
                    score_id: c.score_id,
                    state: PlaceState {
                        held: state.held,
                        changed_at_ms: state.changed_at_ms,
                        started_at_ms: state.started_at_ms,
                    },
                })
            })
            .filter(|c| !predates_erasure(c.state.changed_at_ms, erased_at))
            .collect();
        let now = chrono::Utc::now().timestamp_millis();
        self.module.set_places(&owner, changes, now).await?;
        Ok(Response::new(SetPlacesResponse {}))
    }

    async fn get_streak(
        &self,
        req: Request<GetStreakRequest>,
    ) -> Result<Response<GetStreakResponse>, Status> {
        let owner = caller(&req)?;
        let offset = req.into_inner().tz_offset_minutes;
        // Unwired streak (or a user who never played) reads as a flat zero: the
        // chip renders its muted "start a streak" state rather than erroring.
        let Some(streak) = &self.streak else {
            return Ok(Response::new(GetStreakResponse {
                standing: Some(ProtoStreakStanding::default()),
            }));
        };
        let standing = streak.standing(&owner, Self::today_for(offset)).await?;
        Ok(Response::new(GetStreakResponse {
            standing: Some(to_proto_standing(&standing)),
        }))
    }

    async fn recover_streak(
        &self,
        req: Request<RecoverStreakRequest>,
    ) -> Result<Response<RecoverStreakResponse>, Status> {
        let owner = caller(&req)?;
        let offset = req.into_inner().tz_offset_minutes;
        let streak = self
            .streak
            .as_ref()
            .ok_or_else(|| Status::failed_precondition("streak recovery is not available"))?;
        let standing = streak.recover(&owner, Self::today_for(offset)).await?;
        let new_balance = streak.spendable_points(&owner).await?;
        Ok(Response::new(RecoverStreakResponse {
            standing: Some(to_proto_standing(&standing)),
            new_balance,
        }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::catalog_search::{FakeCatalogRow, FakeCatalogSearchRepo};
    use crate::curation_rewards::{
        CurationRewardsRepo, FakeCurationRewardsRepo, MockCurationRewardsSink,
    };
    use crate::curation_rewards_module::CurationRewardsModule;
    use crate::piece_runs::{PartBest, RunTry};
    use crate::play::{FakePlayRepo, PlayRepo, PlaySession};
    use crate::play_module::PlayModule;
    use crate::proto::PlaceChange as ProtoPlaceChange;
    use cymbra_platform::AppError;
    use cymbra_user_port::MockUserPort;

    fn grpc(allow: bool) -> PlayGrpc {
        let mut user = MockUserPort::new();
        user.expect_activity_visible_to()
            .returning(move |_, _, _| Ok(allow));
        let module = Arc::new(PlayModule::new(
            Arc::new(FakePlayRepo::default()),
            Arc::new(user),
        ));
        PlayGrpc::new(module)
    }

    fn authed<T>(msg: T, user_id: &str) -> Request<T> {
        let mut req = Request::new(msg);
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: "music".into(),
            roles: vec!["user".into()],
            ..Default::default()
        });
        req
    }

    #[tokio::test]
    async fn record_then_read_own_activity() {
        let g = grpc(true);
        let sid = uuid::Uuid::now_v7().to_string();
        g.record_play_session(authed(
            RecordPlaySessionRequest {
                session_id: sid,
                score_id: Some("s".into()),
                played_at_ms: 1_718_494_200_000,
                tz_offset_minutes: 0,
                overall_sync_pct: 80.0,
                session_result_json: "{}".into(),
                run: None,
            },
            "u1",
        ))
        .await
        .unwrap();
        // Empty user_id → own activity.
        let resp = g
            .get_play_activity(authed(
                GetPlayActivityRequest {
                    user_id: String::new(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.total_sessions, 1);
        assert_eq!(resp.days.len(), 1);
    }

    #[tokio::test]
    async fn played_pieces_are_those_of_the_caller_with_their_drum_audience() {
        let mut repo = crate::play::MockPlayRepo::new();
        repo.expect_played_pieces()
            .withf(|user, eligible, _| user == "u1" && *eligible)
            .return_once(|_, _, _| {
                Ok(vec![crate::play::PlayedPieceRef {
                    catalog_id: Some(CATALOG_ID.into()),
                    last_played_at_ms: PLAYED_AT,
                    best_sync_pct: Some(72.0),
                    ..Default::default()
                }])
            });
        let row = FakeCatalogRow::new(CATALOG_ID, "Song", "Someone", Some("beginner")).named(
            "fr",
            Some("Chanson"),
            None,
        );
        let module = PlayModule::new(Arc::new(repo), Arc::new(MockUserPort::new())).with_pieces(
            Arc::new(FakeCatalogSearchRepo::with(vec![row])),
            Arc::new(crate::user_scores::FakeUserScoreRepo::default()),
        );
        let mut drums = crate::module::MockDrumsEligibility::new();
        drums
            .expect_eligible_for_percussion()
            .return_once(|_, _| true);
        let grpc = PlayGrpc::new(Arc::new(module)).with_drums(Arc::new(drums));

        let anonymous = grpc.list_played_pieces(Request::new(ListPlayedPiecesRequest {}));
        assert_eq!(
            anonymous.await.unwrap_err().code(),
            tonic::Code::Unauthenticated
        );
        let answer = grpc
            .list_played_pieces(authed(ListPlayedPiecesRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner();
        let piece = &answer.pieces[0];
        assert_eq!(piece.catalog_id.as_deref(), Some(CATALOG_ID));
        assert_eq!(piece.best_sync_pct, Some(72.0));
        assert_eq!(piece.last_played_at_ms, PLAYED_AT);
        let card = piece.card.as_ref().unwrap();
        assert_eq!(card.localized_names[0].title.as_deref(), Some("Chanson"));
    }

    // --- Runs and places (change: add-music-practice-places) ---

    #[test]
    fn a_run_and_a_record_cross_the_wire_unchanged() {
        for way in [
            PlayedWay::Whole,
            PlayedWay::RightHand,
            PlayedWay::LeftHand,
            PlayedWay::PartOfKit,
        ] {
            let sent = ProtoPieceRun {
                score: 64.0,
                way: to_proto_way(way).into(),
                muted_kit_pieces: vec!["kick".into()],
                at_speed: true,
                without_wait: true,
                one_handed: true,
            };
            let run = from_proto_run(sent);
            assert_eq!(run.way, way);
            assert_eq!(run.muted, ["kick"]);
            assert!(run.at_speed && run.without_wait && run.one_handed);
        }
        let unsaid = from_proto_run(ProtoPieceRun::default());
        assert_eq!(unsaid.way, PlayedWay::Whole);

        let progress = to_proto_progress(PieceProgress {
            best_mastering_pct: Some(91.0),
            one_handed: false,
            part_bests: vec![PartBest {
                way: PlayedWay::LeftHand,
                score: 40.0,
                muted: vec![],
            }],
            run_count: 25,
            tries: vec![RunTry {
                session_id: "s".into(),
                played_at_ms: PLAYED_AT,
                score: 91.0,
                way: PlayedWay::PartOfKit,
                muted: vec!["kick".into()],
            }],
            place: Some(PlaceState {
                held: true,
                changed_at_ms: 7,
                started_at_ms: Some(5),
            }),
        });
        assert_eq!(progress.best_mastering_pct, Some(91.0));
        assert_eq!(progress.part_bests[0].way(), ProtoPlayedWay::LeftHand);
        assert_eq!(progress.run_count, 25);
        assert_eq!(progress.tries[0].way(), ProtoPlayedWay::PartOfKit);
        assert_eq!(progress.tries[0].muted_kit_pieces, ["kick"]);
        assert_eq!(progress.place.unwrap().started_at_ms, Some(5));
    }

    fn places(dates: &[i64]) -> SetPlacesRequest {
        SetPlacesRequest {
            changes: dates
                .iter()
                .map(|at| ProtoPlaceChange {
                    score_id: "s".into(),
                    state: Some(ProtoPlaceState {
                        held: true,
                        changed_at_ms: *at,
                        started_at_ms: None,
                    }),
                })
                .collect(),
        }
    }

    #[tokio::test]
    async fn only_the_places_changed_after_an_erasure_are_stored() {
        let mut repo = crate::play::MockPlayRepo::new();
        repo.expect_set_places()
            .withf(|user, changes| {
                user == "u1" && changes.len() == 1 && changes[0].state.changed_at_ms == 200
            })
            .return_once(|_, _| Ok(()));
        let mut marks = crate::erasure::MockMusicDataRepo::new();
        marks.expect_erased_at().return_once(|_| Ok(100));
        let module = PlayModule::new(Arc::new(repo), Arc::new(MockUserPort::new()));
        let grpc =
            PlayGrpc::new(Arc::new(module)).with_erasures(ErasureMarks::new(Arc::new(marks)));
        let anonymous = grpc.set_places(Request::new(places(&[1])));
        assert_eq!(
            anonymous.await.unwrap_err().code(),
            tonic::Code::Unauthenticated
        );
        grpc.set_places(authed(places(&[100, 200]), "u1"))
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn too_many_places_are_refused() {
        let refused = grpc(true).set_places(authed(places(&[1; 201]), "u1")).await;
        assert_eq!(refused.unwrap_err().code(), tonic::Code::InvalidArgument);
    }

    // --- Sessions from before an erasure (change: add-music-data-erasure) ---

    /// A [`PlayGrpc`] whose player erased their data at `erased_at`, and its store.
    fn grpc_erased_at(erased_at: Result<i64, AppError>) -> (PlayGrpc, Arc<FakePlayRepo>) {
        let repo = Arc::new(FakePlayRepo::default());
        let module = PlayModule::new(repo.clone(), Arc::new(MockUserPort::new()));
        let mut marks = crate::erasure::MockMusicDataRepo::new();
        marks.expect_erased_at().return_once(|_| erased_at);
        // No expectation: any award or engagement fails the test.
        let rewards = Arc::new(MockCurationRewardsSink::new());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![]));
        let grpc = PlayGrpc::new(Arc::new(module))
            .with_rewards(rewards, catalog)
            .with_erasures(ErasureMarks::new(Arc::new(marks)));
        (grpc, repo)
    }

    const PLAYED_AT: i64 = 1_718_494_200_000;

    fn played(score_id: Option<&str>) -> Request<RecordPlaySessionRequest> {
        authed(
            RecordPlaySessionRequest {
                session_id: uuid::Uuid::now_v7().to_string(),
                score_id: score_id.map(Into::into),
                played_at_ms: PLAYED_AT,
                tz_offset_minutes: 0,
                overall_sync_pct: 80.0,
                session_result_json: "{}".into(),
                run: None,
            },
            "u1",
        )
    }

    fn practised() -> Request<RecordPracticeRequest> {
        authed(
            RecordPracticeRequest {
                session_id: uuid::Uuid::now_v7().to_string(),
                score_id: Some(CATALOG_ID.into()),
                practiced_at_ms: PLAYED_AT,
                tz_offset_minutes: 0,
                run: None,
            },
            "u1",
        )
    }

    #[tokio::test]
    async fn a_session_from_before_the_erasure_is_acknowledged_and_has_no_effect() {
        let (grpc, repo) = grpc_erased_at(Ok(PLAYED_AT));
        let ack = grpc.record_play_session(played(Some(CATALOG_ID))).await;
        assert_eq!(ack.unwrap().into_inner().points_awarded, 0);
        assert!(repo.session_points("u1").await.unwrap().is_empty());

        let (grpc, repo) = grpc_erased_at(Ok(PLAYED_AT));
        let ack = grpc.record_practice(practised()).await;
        assert_eq!(ack.unwrap().into_inner().points_awarded, 0);
        assert!(repo.practice_points("u1").await.unwrap().is_empty());
    }

    #[tokio::test]
    async fn a_session_played_after_the_erasure_is_stored() {
        let (grpc, repo) = grpc_erased_at(Ok(PLAYED_AT - 1));
        grpc.record_play_session(played(None)).await.unwrap();
        assert_eq!(repo.session_points("u1").await.unwrap().len(), 1);
    }

    #[tokio::test]
    async fn an_unreadable_mark_leaves_the_session_with_the_client() {
        let down = || Err(AppError::Internal(anyhow::anyhow!("db down")));
        let (grpc, repo) = grpc_erased_at(down());
        assert!(grpc.record_play_session(played(None)).await.is_err());
        assert!(repo.session_points("u1").await.unwrap().is_empty());
        let (grpc, _) = grpc_erased_at(down());
        assert!(grpc.record_practice(practised()).await.is_err());
    }

    /// A catalog holding one accepted score. A `score_id` absent from it models a
    /// bundled piece or a user upload — neither is a catalog score.
    const CATALOG_ID: &str = "11111111-1111-7111-8111-111111111111";
    /// A UUID shaped exactly like a catalog id but living in `music.user_scores`:
    /// the user-upload case that used to slip past a UUID-shape check and violate
    /// `score_engagements`' foreign key.
    const UPLOAD_ID: &str = "22222222-2222-7222-8222-222222222222";

    /// A [`PlayGrpc`] with the rewards + catalog seams wired, plus the fake rewards
    /// repo so a test can assert what engagement the ingest recorded.
    fn grpc_with_rewards() -> (PlayGrpc, Arc<FakeCurationRewardsRepo>) {
        let repo = Arc::new(FakeCurationRewardsRepo::default());
        let rewards = Arc::new(CurationRewardsModule::new(repo.clone()));
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![FakeCatalogRow::new(
            CATALOG_ID,
            "Clair de Lune",
            "Claude Debussy",
            Some("advanced"),
        )]));
        (grpc(true).with_rewards(rewards, catalog), repo)
    }

    fn session(score_id: Option<&str>) -> RecordPlaySessionRequest {
        RecordPlaySessionRequest {
            session_id: uuid::Uuid::now_v7().to_string(),
            score_id: score_id.map(str::to_string),
            played_at_ms: 1_718_494_200_000,
            tz_offset_minutes: 0,
            overall_sync_pct: 80.0,
            session_result_json: "{}".into(),
            run: None,
        }
    }

    // --- play rewards (change: add-play-rewards) ---------------------------

    fn practice(at_ms: i64, tz_offset_minutes: i32) -> RecordPracticeRequest {
        RecordPracticeRequest {
            session_id: uuid::Uuid::now_v7().to_string(),
            score_id: Some(CATALOG_ID.into()),
            practiced_at_ms: at_ms,
            tz_offset_minutes,
            run: None,
        }
    }

    #[tokio::test]
    async fn the_ack_carries_what_the_session_earned() {
        let (g, _rewards) = grpc_with_rewards();
        // A good run of an ADVANCED catalog piece: the first band, difficulty-weighted.
        let resp = g
            .record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.points_awarded, 16);
    }

    #[tokio::test]
    async fn a_sub_floor_session_is_stored_and_reports_zero() {
        let (g, _rewards) = grpc_with_rewards();
        let mut req = session(Some(CATALOG_ID));
        req.overall_sync_pct = 20.0; // keys mashed / walked away
        let resp = g
            .record_play_session(authed(req, "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.points_awarded, 0);
        // Still recorded as activity — the run happened.
        let activity = g
            .get_play_activity(authed(
                GetPlayActivityRequest {
                    user_id: String::new(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(activity.total_sessions, 1);
    }

    #[tokio::test]
    async fn a_redelivered_session_reports_zero_the_second_time() {
        // The client's outbox retries until acked, so the SAME request arrives
        // twice. It must pay once and report 0 on the retry.
        let (g, _rewards) = grpc_with_rewards();
        let req = session(Some(CATALOG_ID));
        let first = g
            .record_play_session(authed(req.clone(), "u1"))
            .await
            .unwrap()
            .into_inner();
        let second = g
            .record_play_session(authed(req, "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(first.points_awarded, 16);
        assert_eq!(second.points_awarded, 0);
    }

    #[tokio::test]
    async fn an_unleveled_piece_still_pays_neutrally() {
        // A user upload carries no catalog level: neutral weight, never zero.
        let (g, _rewards) = grpc_with_rewards();
        let resp = g
            .record_play_session(authed(session(Some(UPLOAD_ID)), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.points_awarded, 8);
    }

    #[tokio::test]
    async fn practice_pays_once_for_the_players_local_day() {
        let (g, _rewards) = grpc_with_rewards();
        // 2024-06-15T23:30Z at +60min is already the 16th LOCALLY...
        const JUN15_2330Z: i64 = 1_718_494_200_000;
        let first = g
            .record_practice(authed(practice(JUN15_2330Z, 60), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(first.points_awarded, 3);
        // ...so an hour later — a different UTC day, the SAME local day — pays
        // nothing more.
        let same_local_day = g
            .record_practice(authed(practice(JUN15_2330Z + 3_600_000, 60), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(same_local_day.points_awarded, 0);
        // The next local day pays again.
        let next_day = g
            .record_practice(authed(practice(JUN15_2330Z + 86_400_000, 60), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(next_day.points_awarded, 3);
    }

    #[tokio::test]
    async fn a_failing_award_still_stores_and_acks_the_session() {
        // The contract that protects the player (design D5): the outbox treats a
        // failed call as undelivered and retries the whole session, so an award
        // failure must NEVER fail the ack — the player would see their run "not
        // saved" over a handful of points.
        let mut sink = MockCurationRewardsSink::new();
        sink.expect_record_engagement().returning(|_, _| Ok(()));
        sink.expect_award_performance()
            .returning(|_, _, _, _, _| Err(AppError::Internal(anyhow::anyhow!("ledger down"))));
        sink.expect_award_practice()
            .returning(|_, _, _| Err(AppError::Internal(anyhow::anyhow!("ledger down"))));
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![FakeCatalogRow::new(
            CATALOG_ID,
            "Clair de Lune",
            "Claude Debussy",
            Some("advanced"),
        )]));
        let g = grpc(true).with_rewards(Arc::new(sink), catalog);

        let played = g
            .record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .expect("a failed award must not fail the ingest")
            .into_inner();
        assert_eq!(played.points_awarded, 0);
        let practised = g
            .record_practice(authed(practice(1_718_494_200_000, 0), "u1"))
            .await
            .expect("a failed award must not fail the ingest")
            .into_inner();
        assert_eq!(practised.points_awarded, 0);

        // Both runs are stored and readable, which is what the client is waiting on.
        let activity = g
            .get_play_activity(authed(
                GetPlayActivityRequest {
                    user_id: String::new(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(activity.total_sessions, 1);
        assert_eq!(activity.total_practices, 1);
    }

    #[tokio::test]
    async fn an_unwired_rewards_seam_reports_zero() {
        // A deployment without rewards wired: ingest works, the ack simply says 0.
        let g = grpc(true);
        let resp = g
            .record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.points_awarded, 0);
        let p = g
            .record_practice(authed(practice(1_718_494_200_000, 0), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(p.points_awarded, 0);
    }

    #[tokio::test]
    async fn ingest_records_engagement_for_a_catalog_score() {
        // change: add-post-play-rating-prompt — the offline case: a score played from
        // the local cache never fetches bytes, so the ingest is the only evidence it
        // was played. Without this the post-play rating would earn no coverage.
        let (g, rewards) = grpc_with_rewards();
        g.record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap();
        assert!(rewards.has_engagement("u1", CATALOG_ID).await.unwrap());
        // Idempotent across repeated sessions on the same score.
        g.record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap();
        assert!(rewards.has_engagement("u1", CATALOG_ID).await.unwrap());
    }

    #[tokio::test]
    async fn ingest_ignores_a_user_upload_that_merely_looks_like_a_catalog_id() {
        // REGRESSION: a user upload's `score_id` is a UUID too, but it lives in
        // `music.user_scores`. Recording it violated `score_engagements`' foreign key
        // to `music.catalog_scores` — an internal error on every session of an
        // uploaded score. The id must be RESOLVED against the catalog, not sniffed.
        let (g, rewards) = grpc_with_rewards();
        g.record_play_session(authed(session(Some(UPLOAD_ID)), "u1"))
            .await
            .unwrap();
        assert!(!rewards.has_engagement("u1", UPLOAD_ID).await.unwrap());
    }

    #[tokio::test]
    async fn ingest_ignores_bundled_and_missing_score_ids() {
        // A bundled score's id is a slug, not a UUID: it is not in the catalog, is
        // not rateable, and must never reach the rewards store.
        let (g, rewards) = grpc_with_rewards();
        g.record_play_session(authed(session(Some("ode-to-joy")), "u1"))
            .await
            .unwrap();
        assert!(!rewards.has_engagement("u1", "ode-to-joy").await.unwrap());
        // A session with no score id at all is ingested normally and records nothing.
        g.record_play_session(authed(session(None), "u1"))
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn ingest_ignores_a_rejected_catalog_score() {
        // A rejected score is not rateable, so playing it earns no engagement.
        let repo = Arc::new(FakeCurationRewardsRepo::default());
        let rewards = Arc::new(CurationRewardsModule::new(repo.clone()));
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(CATALOG_ID, "Rejected", "Anon", Some("beginner"))
                .with_moderation_status("rejected"),
        ]));
        let g = grpc(true).with_rewards(rewards, catalog);
        g.record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap();
        assert!(!repo.has_engagement("u1", CATALOG_ID).await.unwrap());
    }

    #[tokio::test]
    async fn ingest_succeeds_without_the_rewards_seam() {
        // The seam is optional (a deployment without rewards wired): ingest — the
        // client's persisted-ack — must not depend on it.
        let g = grpc(true);
        g.record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn record_practice_shows_up_as_activity_but_not_as_a_play() {
        let g = grpc(true);
        g.record_practice(authed(
            RecordPracticeRequest {
                session_id: uuid::Uuid::now_v7().to_string(),
                score_id: Some("s".into()),
                practiced_at_ms: 1_718_494_200_000,
                tz_offset_minutes: 0,
                run: None,
            },
            "u1",
        ))
        .await
        .unwrap();
        let resp = g
            .get_play_activity(authed(
                GetPlayActivityRequest {
                    user_id: String::new(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.total_sessions, 0);
        assert_eq!(resp.total_practices, 1);
        assert_eq!(resp.days.len(), 1);
        assert_eq!(resp.days[0].count, 0);
        assert_eq!(resp.days[0].practice_count, 1);
    }

    /// A [`PlayGrpc`] with the streak seam wired over an in-memory repo.
    fn grpc_with_streak() -> (PlayGrpc, Arc<crate::streak::FakeStreakRepo>) {
        let repo = Arc::new(crate::streak::FakeStreakRepo::default());
        let streak = Arc::new(crate::streak_module::StreakModule::new(repo.clone()));
        (grpc(true).with_streak(streak), repo)
    }

    #[tokio::test]
    async fn ingesting_a_session_advances_the_streak() {
        let (g, repo) = grpc_with_streak();
        let mut req = session(Some("ode-to-joy"));
        // A play "now", so it lands on the caller's current local day and the
        // read below reports it as already secured.
        req.played_at_ms = chrono::Utc::now().timestamp_millis();
        g.record_play_session(authed(req, "u1")).await.unwrap();
        let resp = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        let s = resp.standing.unwrap();
        assert_eq!(s.current, 1);
        assert_eq!(s.longest, 1);
        assert!(s.played_today);
        assert!(!s.recoverable, "an intact streak is never on offer");
        assert_eq!(repo.debits(), vec![], "reading a streak spends nothing");
    }

    #[tokio::test]
    async fn practising_advances_the_streak_exactly_like_a_scored_run() {
        // The streak asks "did you sit down at the keyboard today", not "did you
        // produce a grade" — the same line the heatmap and the consistency badges
        // draw. Drilling a measure range is never scored, so this is the ONLY
        // thing standing between an evening of real work and a lost streak.
        let (g, _repo) = grpc_with_streak();
        g.record_practice(authed(
            RecordPracticeRequest {
                session_id: uuid::Uuid::now_v7().to_string(),
                score_id: Some("ode-to-joy".into()),
                practiced_at_ms: chrono::Utc::now().timestamp_millis(),
                tz_offset_minutes: 0,
                run: None,
            },
            "u1",
        ))
        .await
        .unwrap();
        let s = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .standing
            .unwrap();
        assert_eq!(s.current, 1);
        assert!(s.played_today, "today is secured by practice alone");
    }

    #[tokio::test]
    async fn a_practice_and_a_play_on_the_same_day_count_once() {
        // Both paths advance the same streak, and `advance` is a same-day no-op —
        // so working a passage and then playing it through is one day, not two.
        let (g, _repo) = grpc_with_streak();
        let now = chrono::Utc::now().timestamp_millis();
        g.record_practice(authed(
            RecordPracticeRequest {
                session_id: uuid::Uuid::now_v7().to_string(),
                score_id: Some("ode-to-joy".into()),
                practiced_at_ms: now,
                tz_offset_minutes: 0,
                run: None,
            },
            "u1",
        ))
        .await
        .unwrap();
        let mut req = session(Some("ode-to-joy"));
        req.played_at_ms = now;
        g.record_play_session(authed(req, "u1")).await.unwrap();
        let s = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .standing
            .unwrap();
        assert_eq!(s.current, 1);
        assert_eq!(s.longest, 1);
    }

    #[tokio::test]
    async fn a_broken_streak_is_offered_then_recovered_on_confirmation() {
        let (g, repo) = grpc_with_streak();
        // A 7-day streak whose last play was the day before yesterday (broken,
        // still inside the default one-day grace window) and enough points.
        let today = crate::play_core::local_day(chrono::Utc::now().timestamp_millis(), 0);
        repo.seed(
            "u1",
            crate::streak_core::StreakState {
                current: 7,
                longest: 7,
                last_played: Some(today - chrono::Duration::days(2)),
            },
        );
        repo.seed_balance("u1", 100);
        let before = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .standing
            .unwrap();
        assert!(before.recoverable);
        assert_eq!(before.recover_cost, 30);
        assert_eq!(before.recoverable_streak, 7);
        assert!(!before.played_today);
        assert_eq!(
            before.current, 0,
            "the run is broken: the chip must not keep claiming it while the \
             dialog offers to buy it back"
        );
        // Merely LOOKING at the offer must never charge (design: no silent debit).
        assert!(repo.debits().is_empty());

        let resp = g
            .recover_streak(authed(
                RecoverStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        let after = resp.standing.unwrap();
        assert_eq!(after.current, 7, "the pre-break run is back");
        assert!(after.played_today);
        assert!(!after.recoverable);
        assert_eq!(resp.new_balance, 70);
        assert_eq!(repo.debits(), vec![("u1".to_string(), 30)]);
    }

    #[tokio::test]
    async fn a_streak_past_the_grace_window_reads_as_zero() {
        // The row keeps `current_streak = 7` forever — nothing decays it, and
        // nothing should: `longest` is measured from it. What the app must not be
        // told is that the run is still going, or the flame stays lit (and the
        // at-risk nudge keeps firing) on a streak lost weeks ago.
        let (g, repo) = grpc_with_streak();
        let today = crate::play_core::local_day(chrono::Utc::now().timestamp_millis(), 0);
        repo.seed(
            "u1",
            crate::streak_core::StreakState {
                current: 7,
                longest: 7,
                last_played: Some(today - chrono::Duration::days(30)),
            },
        );
        repo.seed_balance("u1", 1000);
        let s = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .standing
            .unwrap();
        assert_eq!(s.current, 0, "the run is gone");
        assert_eq!(s.longest, 7, "the record it set is not");
        assert!(!s.played_today);
        assert!(
            !s.recoverable,
            "past the grace window there is nothing to buy"
        );
        assert_eq!(s.recoverable_streak, 0);
    }

    #[tokio::test]
    async fn an_unaffordable_recovery_is_refused_without_charging() {
        let (g, repo) = grpc_with_streak();
        let today = crate::play_core::local_day(chrono::Utc::now().timestamp_millis(), 0);
        repo.seed(
            "u1",
            crate::streak_core::StreakState {
                current: 7,
                longest: 7,
                last_played: Some(today - chrono::Duration::days(2)),
            },
        );
        repo.seed_balance("u1", 5);
        // The offer is reported as unavailable, but still priced so the app can
        // say WHY rather than hiding the broken streak.
        let s = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .standing
            .unwrap();
        assert!(!s.recoverable);
        assert_eq!(s.recover_cost, 30);
        let err = g
            .recover_streak(authed(
                RecoverStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::FailedPrecondition);
        assert!(repo.debits().is_empty());
    }

    #[tokio::test]
    async fn the_streak_surface_is_inert_when_unwired() {
        // A deployment without the streak still ingests sessions and reports a
        // flat zero (the chip's muted state) rather than failing.
        let g = grpc(true);
        g.record_play_session(authed(session(None), "u1"))
            .await
            .unwrap();
        let s = g
            .get_streak(authed(
                GetStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .standing
            .unwrap();
        assert_eq!((s.current, s.longest), (0, 0));
        assert!(!s.recoverable);
        let err = g
            .recover_streak(authed(
                RecoverStreakRequest {
                    tz_offset_minutes: 0,
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::FailedPrecondition);
    }

    #[tokio::test]
    async fn rpcs_reject_unauthenticated() {
        let g = grpc(true);
        let err = g
            .get_play_activity(Request::new(GetPlayActivityRequest {
                user_id: "u1".into(),
            }))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
    }

    // --- the drum ingest lift (change: add-drum-scoring) -------------------
    //
    // The interim (`add-drums-access`) stored a percussion session and engaged
    // NOTHING; these tests are that requirement inverted, site by site, plus the
    // three properties the lift must not break: nothing retroactive, idempotence
    // per artifact, and the integrity checks.

    /// Every artifact a scored ingest can mint, wired over in-memory stores so a
    /// test can assert what a percussion run actually produced. The leaderboard
    /// sink is the REAL [`crate::leaderboard_module::LeaderboardModule`], not a
    /// spy: "the bests are maintained" is a claim about bests, and the monotone
    /// upsert is exactly what idempotence rests on.
    struct DrumIngest {
        grpc: PlayGrpc,
        plays: Arc<FakePlayRepo>,
        rewards: Arc<FakeCurationRewardsRepo>,
        boards: Arc<crate::leaderboard::FakeLeaderboardRepo>,
    }

    /// The harness over a catalog holding ONE percussion piece, graded `advanced`
    /// like the keyboard piece of `the_ack_carries_what_the_session_earned` — so
    /// an equal run pays the same 16 points and the "unchanged floor/curve/weight/
    /// cap" claim is visible in the number.
    fn drum_ingest() -> DrumIngest {
        let plays = Arc::new(FakePlayRepo::default());
        let rewards = Arc::new(FakeCurationRewardsRepo::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(CATALOG_ID, "Groove", "Anon", Some("advanced")).percussion(),
        ]));
        let boards = Arc::new(crate::leaderboard::FakeLeaderboardRepo::default());
        boards.accept(CATALOG_ID);
        // The board maintenance path never reads the user port (only board READS
        // do), so a bare mock proves no read sneaked into the ingest.
        let leaderboard: Arc<dyn crate::leaderboard::LeaderboardSink> =
            Arc::new(crate::leaderboard_module::LeaderboardModule::new(
                boards.clone(),
                Arc::new(MockUserPort::new()),
            ));
        let mut user = MockUserPort::new();
        user.expect_activity_visible_to()
            .returning(|_, _, _| Ok(true));
        let module =
            Arc::new(PlayModule::new(plays.clone(), Arc::new(user)).with_leaderboard(leaderboard));
        let grpc = PlayGrpc::new(module)
            .with_rewards(
                Arc::new(CurationRewardsModule::new(rewards.clone())),
                catalog,
            )
            .with_streak(Arc::new(crate::streak_module::StreakModule::new(Arc::new(
                crate::streak::FakeStreakRepo::default(),
            ))));
        DrumIngest {
            grpc,
            plays,
            rewards,
            boards,
        }
    }

    /// The caller's live streak run, read back through the RPC.
    async fn streak_of(g: &PlayGrpc, user: &str) -> ProtoStreakStanding {
        g.get_streak(authed(
            GetStreakRequest {
                tz_offset_minutes: 0,
            },
            user,
        ))
        .await
        .unwrap()
        .into_inner()
        .standing
        .unwrap()
    }

    /// A percussion run's session-result record: timing + correctness only. There
    /// is deliberately no sustain aggregate in it (absent, not zero) — the boards
    /// read the same per-mode fields either way.
    fn drum_result(sync: f64, onsets: i64) -> String {
        format!(r#"{{"freeSyncPct": {sync}, "freeOnsetCount": {onsets}, "avgFreeOffsetMs": 12.0}}"#)
    }

    /// A scored percussion session on the catalog piece, ended "now" so its local
    /// day is the streak's today.
    fn drum_session(sync: f32, result: String) -> RecordPlaySessionRequest {
        RecordPlaySessionRequest {
            session_id: uuid::Uuid::now_v7().to_string(),
            score_id: Some(CATALOG_ID.into()),
            played_at_ms: chrono::Utc::now().timestamp_millis(),
            tz_offset_minutes: 0,
            overall_sync_pct: sync,
            session_result_json: result,
            run: None,
        }
    }

    async fn total_sessions(g: &PlayGrpc, user: &str) -> i32 {
        g.get_play_activity(authed(
            GetPlayActivityRequest {
                user_id: String::new(),
            },
            user,
        ))
        .await
        .unwrap()
        .into_inner()
        .total_sessions
    }

    #[tokio::test]
    async fn a_percussion_session_engages_every_artifact() {
        // The inverted interim: a scored percussion run records engagement, pays
        // through the unchanged curve, maintains the per-piece best and credits
        // the streak day — the four sites lifted in one ingest.
        let h = drum_ingest();
        let resp = h
            .grpc
            .record_play_session(authed(drum_session(80.0, drum_result(82.0, 12)), "u1"))
            .await
            .unwrap()
            .into_inner();
        // Award: the same 16 an equal run on an `advanced` KEYBOARD piece pays.
        assert_eq!(resp.points_awarded, 16);
        // Engagement (coverage): recorded for the played piece.
        assert!(h.rewards.has_engagement("u1", CATALOG_ID).await.unwrap());
        // Per-piece best: the drum matcher's free-run sub-score.
        let best = h
            .boards
            .best_for("u1", CATALOG_ID, crate::leaderboard::Mode::Tempo)
            .expect("a percussion session maintains its board");
        assert_eq!(best.subscore, 82.0);
        // Streak: the day is credited.
        let s = streak_of(&h.grpc, "u1").await;
        assert_eq!(s.current, 1);
        assert!(s.played_today);
        // …and the session is still the player's own history, as in the interim.
        assert_eq!(total_sessions(&h.grpc, "u1").await, 1);
    }

    #[tokio::test]
    async fn a_below_floor_percussion_run_is_stored_and_pays_nothing() {
        // The floor is the same one, read from the percussion blend: a mashed or
        // abandoned drum run is activity, not a performance.
        let h = drum_ingest();
        let resp = h
            .grpc
            .record_play_session(authed(drum_session(20.0, drum_result(20.0, 12)), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.points_awarded, 0);
        assert_eq!(h.rewards.ledger_len(), 0);
        assert_eq!(total_sessions(&h.grpc, "u1").await, 1);
    }

    #[tokio::test]
    async fn a_resent_percussion_session_mints_each_artifact_once() {
        // Idempotence per site under the at-least-once outbox: one stored row, one
        // ledger entry, one (monotone) best, one streak day, one engagement row.
        let h = drum_ingest();
        let req = drum_session(80.0, drum_result(82.0, 12));
        let first = h
            .grpc
            .record_play_session(authed(req.clone(), "u1"))
            .await
            .unwrap()
            .into_inner();
        let second = h
            .grpc
            .record_play_session(authed(req, "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!((first.points_awarded, second.points_awarded), (16, 0));
        assert_eq!(h.rewards.ledger_len(), 1, "the award key paid once");
        assert_eq!(h.plays.count_for("u1"), 1, "no double record");
        let best = h
            .boards
            .best_for("u1", CATALOG_ID, crate::leaderboard::Mode::Tempo)
            .unwrap();
        assert_eq!(best.subscore, 82.0, "the replay never raised or duplicated");
        assert_eq!(total_sessions(&h.grpc, "u1").await, 1);
        assert_eq!(
            streak_of(&h.grpc, "u1").await.current,
            1,
            "one day, not two"
        );
    }

    #[tokio::test]
    async fn interim_percussion_sessions_stay_inert_after_the_lift() {
        // Nothing is retroactive. A session the interim stored engages nothing
        // once the lift lands, because every effect is keyed to its own INGEST
        // event and no pass re-scans stored sessions.
        let h = drum_ingest();
        let stored_id = uuid::Uuid::now_v7().to_string();
        // What the interim left behind: a stored row, and nothing else. The app
        // never armed the scorer on a drum score then, so the record carries no
        // sub-scores and no accuracy either.
        h.plays
            .record(
                &PlaySession {
                    session_id: stored_id.clone(),
                    user_id: "u1".into(),
                    score_id: Some(CATALOG_ID.into()),
                    played_at_ms: chrono::Utc::now().timestamp_millis() - 86_400_000,
                    tz_offset_minutes: 0,
                    overall_sync_pct: 0.0,
                    session_result_json: "{}".into(),
                },
                &PieceRun::default(),
            )
            .await
            .unwrap();
        // The lift runs; nothing looks at history.
        assert_eq!(h.rewards.ledger_len(), 0);
        assert!(!h.rewards.has_engagement("u1", CATALOG_ID).await.unwrap());
        assert!(
            h.boards
                .best_for("u1", CATALOG_ID, crate::leaderboard::Mode::Tempo)
                .is_none()
        );
        let s = streak_of(&h.grpc, "u1").await;
        assert_eq!((s.current, s.played_today), (0, false), "no day credited");
        // …and it is still readable as the player's own history.
        assert_eq!(total_sessions(&h.grpc, "u1").await, 1);

        // Re-delivering that interim session is the no-op it always was: the row
        // is already stored (no double record), and the payload itself is what
        // keeps it from paying — no accuracy to clear the floor, no sub-score for
        // a board. A late award would have to be invented, not merely allowed.
        let resp = h
            .grpc
            .record_play_session(authed(
                RecordPlaySessionRequest {
                    session_id: stored_id,
                    score_id: Some(CATALOG_ID.into()),
                    played_at_ms: chrono::Utc::now().timestamp_millis() - 86_400_000,
                    tz_offset_minutes: 0,
                    overall_sync_pct: 0.0,
                    session_result_json: "{}".into(),
                    run: None,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.points_awarded, 0, "no late award");
        assert_eq!(h.rewards.ledger_len(), 0);
        assert_eq!(h.plays.count_for("u1"), 1, "no double record");
        assert!(
            h.boards
                .best_for("u1", CATALOG_ID, crate::leaderboard::Mode::Tempo)
                .is_none(),
            "no late best"
        );
    }

    #[tokio::test]
    async fn an_implausible_percussion_result_is_kept_off_the_boards() {
        // The ingest invariants are instrument-agnostic and keep holding over a
        // percussion result: a sub-score outside [0,100], a mode claiming a score
        // with no onsets, and an implausible timing metric are each excluded from
        // the boards while the session itself is still stored. The onset count is
        // the drum matcher's own — of the piece's notes, which have counted
        // unpitched ones since `add-drums-access`, so a drum part is not the empty
        // score the keyboard-era checks would have seen.
        for (why, result) in [
            (
                "sub-score out of range",
                r#"{"freeSyncPct": 150.0, "freeOnsetCount": 12, "avgFreeOffsetMs": 12.0}"#,
            ),
            (
                "a score with no onsets",
                r#"{"freeSyncPct": 99.0, "freeOnsetCount": 0, "avgFreeOffsetMs": 12.0}"#,
            ),
            (
                "an implausible reaction time",
                r#"{"waitSyncPct": 99.0, "waitOnsetCount": 8, "avgReactionMs": 99999.0}"#,
            ),
        ] {
            let h = drum_ingest();
            h.grpc
                .record_play_session(authed(drum_session(80.0, result.into()), "u1"))
                .await
                .unwrap();
            for mode in [
                crate::leaderboard::Mode::Tempo,
                crate::leaderboard::Mode::Reaction,
            ] {
                assert!(
                    h.boards.best_for("u1", CATALOG_ID, mode).is_none(),
                    "{why} must not reach a board"
                );
            }
            assert_eq!(
                total_sessions(&h.grpc, "u1").await,
                1,
                "{why}: still stored"
            );
        }
    }

    /// The ingest hands the piece and the run's score to the ledger (change:
    /// extend-music-list-details).
    #[tokio::test]
    async fn the_points_history_knows_the_piece_and_the_score() {
        let (g, rewards) = grpc_with_rewards();
        g.record_play_session(authed(session(Some(CATALOG_ID)), "u1"))
            .await
            .unwrap();
        g.record_practice(authed(practice(1_718_494_200_000, 0), "u1"))
            .await
            .unwrap();
        let recent = rewards.recent_awards("u1", 10).await.unwrap();
        let seen: Vec<_> = recent.iter().map(|e| (e.piece(), e.score_pct)).collect();
        assert_eq!(
            seen,
            [(Some(CATALOG_ID), None), (Some(CATALOG_ID), Some(80.0))]
        );
    }
}
