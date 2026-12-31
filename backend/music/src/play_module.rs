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

//! Play-activity domain logic (change: add-play-activity-profile): idempotent
//! ingestion of end-of-session stats and the per-day activity read that drives
//! the profile heatmap.
//!
//! The activity read is **gated fail-closed** on the target's profile visibility.
//! Visibility lives in the `user_account` schema, which this (`music`) module
//! cannot read directly (role isolation), so the gate is delegated in-process to
//! the [`UserPort`] — the same seam `cymbra-auth` uses — via
//! [`UserPort::activity_visible_to`]. No cross-schema access, no bypass: a
//! modified client calling the activity read directly still can't see a private
//! user's heatmap.

use std::collections::HashMap;
use std::sync::Arc;

use chrono::NaiveDate;
use cymbra_platform::{AppError, Result};
use cymbra_user_port::UserPort;

use crate::catalog_names::LocalizedName;
use crate::catalog_search::{CatalogHit, CatalogSearchRepo};
use crate::leaderboard::LeaderboardSink;
use crate::piece_runs::{PieceRun, PlaceChange, checked_changes};
use crate::play::{PlayActivity, PlayRepo, PlaySession, PlayedPieceRef, PracticeSession};
use crate::play_core;
use crate::repo::Instrument;
use crate::user_scores::{UserScore, UserScoreRepo};

/// Max plausible client UTC offset (±14h) — anything larger is a bad client.
const MAX_TZ_OFFSET_MINUTES: i32 = 14 * 60;

/// How many played pieces are listed: what a device keeps.
const MAX_PLAYED_PIECES: i64 = 200;

/// A played piece with what its card shows (change: add-music-played-pieces).
#[derive(Debug, Clone, PartialEq)]
pub struct PlayedPiece {
    pub piece: PlayedPieceRef,
    /// `None` for a piece shipped in the app, which has its own.
    pub card: Option<PieceCard>,
}

#[derive(Debug, Clone, PartialEq)]
pub struct PieceCard {
    pub title: Option<String>,
    pub composer: Option<String>,
    pub names: Vec<LocalizedName>,
    pub level: Option<String>,
    pub instrument: Instrument,
    pub opening_notes: Option<String>,
    pub time_sig: String,
    pub tempo_bpm: Option<i32>,
}

impl From<CatalogHit> for PieceCard {
    fn from(h: CatalogHit) -> Self {
        Self {
            title: h.title,
            composer: h.composer,
            names: h.names,
            level: h.level,
            instrument: h.instrument,
            opening_notes: h.opening_notes,
            time_sig: h.time_sig,
            tempo_bpm: h.tempo_bpm,
        }
    }
}

impl From<UserScore> for PieceCard {
    fn from(s: UserScore) -> Self {
        Self {
            title: s.meta.title,
            composer: s.meta.composer,
            names: Vec::new(),
            level: Some(s.level),
            instrument: s.meta.instrument,
            opening_notes: s.meta.facets.opening_notes,
            time_sig: s.meta.time_sig,
            tempo_bpm: s.meta.facets.tempo_bpm.map(i32::from),
        }
    }
}

/// The caller-supplied fields of a session to record. `user_id` is NOT here — it
/// is always the authenticated caller, set by the module (a client cannot record
/// under another account).
#[derive(Debug, Clone)]
pub struct RecordInput {
    pub session_id: String,
    pub score_id: Option<String>,
    pub played_at_ms: i64,
    pub tz_offset_minutes: i32,
    pub overall_sync_pct: f32,
    pub session_result_json: String,
    /// What the run counts for its piece, `None` from an older app.
    pub run: Option<PieceRun>,
}

/// The caller-supplied fields of a **practice** session to record (change:
/// add-measure-range-practice, D4). There is deliberately no score field: a
/// practice is activity, never a scored session. `user_id` is the authenticated
/// caller, set by the module.
#[derive(Debug, Clone)]
pub struct RecordPracticeInput {
    pub session_id: String,
    pub score_id: Option<String>,
    pub practiced_at_ms: i64,
    pub tz_offset_minutes: i32,
    /// What it counts for its piece when it was a run with part of the kit muted.
    pub run: Option<PieceRun>,
}

/// Ingestion + per-day activity, over an owner-scoped [`PlayRepo`] and the
/// [`UserPort`] visibility gate. Optionally feeds a [`LeaderboardSink`] on each
/// ingested session (change: add-play-leaderboards) to maintain the boards.
pub struct PlayModule {
    repo: Arc<dyn PlayRepo>,
    user: Arc<dyn UserPort>,
    /// Maintains the leaderboard bests from each persisted session. `None` where
    /// leaderboards are not wired (then ingest is unchanged from #5).
    leaderboard: Option<Arc<dyn LeaderboardSink>>,
    /// Where the card of a played piece comes from: the catalogue, and the uploads.
    pieces: Option<(Arc<dyn CatalogSearchRepo>, Arc<dyn UserScoreRepo>)>,
}

impl PlayModule {
    pub fn new(repo: Arc<dyn PlayRepo>, user: Arc<dyn UserPort>) -> Self {
        Self {
            repo,
            user,
            leaderboard: None,
            pieces: None,
        }
    }

    /// Wire what names the played pieces (change: add-music-played-pieces). Without
    /// it, only the pieces shipped in the app are listed.
    pub fn with_pieces(
        mut self,
        catalog: Arc<dyn CatalogSearchRepo>,
        own: Arc<dyn UserScoreRepo>,
    ) -> Self {
        self.pieces = Some((catalog, own));
        self
    }

    /// Attach the leaderboard maintenance hook, run after each session is
    /// persisted (change: add-play-leaderboards).
    pub fn with_leaderboard(mut self, sink: Arc<dyn LeaderboardSink>) -> Self {
        self.leaderboard = Some(sink);
        self
    }

    /// Record one completed session for `owner_id`, idempotently by session id.
    /// Validates the id + summary fields; `overall_sync_pct` is clamped to
    /// `0..=100` (the score is a percentage). Retried deliveries of the same id
    /// are no-ops (no double-count).
    pub async fn record_session(&self, owner_id: &str, input: RecordInput) -> Result<()> {
        // A well-formed client session id (UUID v7) is the idempotency key.
        uuid::Uuid::parse_str(&input.session_id)
            .map_err(|_| AppError::InvalidArgument("invalid session id".into()))?;
        if !input.overall_sync_pct.is_finite() {
            return Err(AppError::InvalidArgument(
                "overall_sync_pct must be a finite number".into(),
            ));
        }
        if input.tz_offset_minutes.abs() > MAX_TZ_OFFSET_MINUTES {
            return Err(AppError::InvalidArgument(
                "implausible timezone offset".into(),
            ));
        }
        let score = input.overall_sync_pct.clamp(0.0, 100.0);
        let run = match input.run {
            Some(run) => PieceRun {
                score,
                ..run.checked()?
            },
            None => PieceRun::from_detail(score, &input.session_result_json),
        };
        let session = PlaySession {
            session_id: input.session_id,
            user_id: owner_id.to_string(),
            score_id: input.score_id,
            played_at_ms: input.played_at_ms,
            tz_offset_minutes: input.tz_offset_minutes,
            overall_sync_pct: score,
            session_result_json: input.session_result_json,
        };
        self.repo.record(&session, &run).await?;
        // Maintain the leaderboard bests from this session (monotonic + integrity-
        // gated). Idempotent, so a retried delivery is safe; runs after the durable
        // record so the client ack still reflects the persisted session. Every
        // session reaches the sink whatever its instrument (change:
        // add-drum-scoring): the drum matcher produces the same sub-scores the
        // boards rank, and boards are per-piece, so a drum board ranks drum plays
        // against drum plays by construction.
        if let Some(sink) = &self.leaderboard {
            sink.ingest_session(&session).await?;
        }
        Ok(())
    }

    /// Record one completed **practice** session for `owner_id`, idempotently by
    /// session id (change: add-measure-range-practice, D4). Validates the id and
    /// the timezone offset exactly like the scored path, then stores it in the
    /// separate practice table — it never reaches the leaderboard sink, so a
    /// practice can never produce a ranking entry.
    pub async fn record_practice(&self, owner_id: &str, input: RecordPracticeInput) -> Result<()> {
        // A well-formed client session id (UUID v7) is the idempotency key.
        uuid::Uuid::parse_str(&input.session_id)
            .map_err(|_| AppError::InvalidArgument("invalid session id".into()))?;
        if input.tz_offset_minutes.abs() > MAX_TZ_OFFSET_MINUTES {
            return Err(AppError::InvalidArgument(
                "implausible timezone offset".into(),
            ));
        }
        self.repo
            .record_practice(&PracticeSession {
                session_id: input.session_id,
                user_id: owner_id.to_string(),
                score_id: input.score_id,
                practiced_at_ms: input.practiced_at_ms,
                tz_offset_minutes: input.tz_offset_minutes,
                run: input.run.map(PieceRun::checked).transpose()?,
            })
            .await
    }

    /// Store the places `user_id` took and left (change: add-music-practice-places).
    pub async fn set_places(
        &self,
        user_id: &str,
        changes: Vec<PlaceChange>,
        now_ms: i64,
    ) -> Result<()> {
        let changes = checked_changes(changes, now_ms)?;
        if changes.is_empty() {
            return Ok(());
        }
        self.repo.set_places(user_id, &changes).await
    }

    /// The pieces `user_id` has played and can open now, latest first (change:
    /// add-music-played-pieces). One without a card, such as a piece removed since the
    /// first read, is left out rather than returned nameless.
    pub async fn played_pieces(
        &self,
        user_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<Vec<PlayedPiece>> {
        let played = self
            .repo
            .played_pieces(user_id, eligible_for_percussion, MAX_PLAYED_PIECES)
            .await?;
        let mut cards: HashMap<String, PieceCard> = HashMap::new();
        if let Some((catalog, own)) = &self.pieces {
            if played
                .iter()
                .any(|p| p.catalog_id.is_none() && p.own_score_id.is_some())
            {
                let scores = own.list_by_owner(user_id).await?;
                cards.extend(scores.into_iter().map(|s| (s.id.clone(), s.into())));
            }
            let ids: Vec<String> = played.iter().filter_map(|p| p.catalog_id.clone()).collect();
            let hits = catalog.hits_by_ids(&ids).await?;
            cards.extend(
                hits.into_iter()
                    .filter(|h| h.moderation_status.as_deref() == Some("accepted"))
                    .map(|h| (h.id.clone(), h.into())),
            );
        }
        Ok(played
            .into_iter()
            .filter_map(|piece| {
                let id = piece.catalog_id.as_ref().or(piece.own_score_id.as_ref());
                let card = id.and_then(|id| cards.remove(id));
                (card.is_some() || piece.included_id.is_some())
                    .then_some(PlayedPiece { piece, card })
            })
            .collect())
    }

    /// Read `target_id`'s per-day activity as seen by `viewer_id`. Fail-closed: if
    /// the viewer may not see the target's activity (private / not age-eligible,
    /// and not the owner), this is `NotFound` — never revealing a private heatmap.
    /// `today` (UTC) is injected for the deterministic eligibility check.
    pub async fn play_activity(
        &self,
        viewer_id: &str,
        target_id: &str,
        today: NaiveDate,
    ) -> Result<PlayActivity> {
        if !self
            .user
            .activity_visible_to(target_id, viewer_id, today)
            .await?
        {
            return Err(AppError::NotFound("profile".into()));
        }
        let points = self.repo.session_points(target_id).await?;
        let practices = self.repo.practice_points(target_id).await?;
        Ok(play_core::aggregate_with_practice(&points, &practices))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::catalog_search::{FakeCatalogRow, FakeCatalogSearchRepo};
    use crate::piece_runs::{PlaceState, PlayedWay};
    use crate::play::{FakePlayRepo, MockPlayRepo};
    use crate::repo::ScoreMeta;
    use crate::user_scores::FakeUserScoreRepo;
    use cymbra_user_port::MockUserPort;

    fn catalogue(id: &str) -> PlayedPieceRef {
        PlayedPieceRef {
            catalog_id: Some(id.into()),
            last_played_at_ms: 1,
            best_sync_pct: Some(72.0),
            ..Default::default()
        }
    }

    fn own(id: &str) -> PlayedPieceRef {
        PlayedPieceRef {
            own_score_id: Some(id.into()),
            ..Default::default()
        }
    }

    /// A module whose player has played `played`, over `rows` of the catalogue and one
    /// upload, `mine`, of `u1`.
    async fn played_module(
        eligible: bool,
        played: Vec<PlayedPieceRef>,
        rows: Vec<FakeCatalogRow>,
    ) -> PlayModule {
        let mut repo = MockPlayRepo::new();
        repo.expect_played_pieces()
            .withf(move |user, e, limit| user == "u1" && *e == eligible && *limit == 200)
            .return_once(|_, _, _| Ok(played));
        let uploads = FakeUserScoreRepo::default();
        uploads
            .insert(&UserScore {
                id: "mine".into(),
                owner_id: "u1".into(),
                level: "advanced".into(),
                rights_basis: "own_work".into(),
                rights_ack: true,
                sha256: "s".into(),
                size_bytes: 1,
                object_key: "k".into(),
                created_at: 0,
                favorite: true,
                proposed_catalog_id: None,
                meta: ScoreMeta {
                    title: Some("My tune".into()),
                    time_sig: "3/4".into(),
                    instrument: Instrument::Keyboard,
                    ..Default::default()
                },
            })
            .await
            .unwrap();
        PlayModule::new(Arc::new(repo), Arc::new(MockUserPort::new())).with_pieces(
            Arc::new(FakeCatalogSearchRepo::with(rows)),
            Arc::new(uploads),
        )
    }

    #[tokio::test]
    async fn played_pieces_carry_their_card_in_the_order_played() {
        let included = PlayedPieceRef {
            included_id: Some("ode-to-joy".into()),
            ..Default::default()
        };
        let row = FakeCatalogRow::new("c1", "Song", "Someone", Some("beginner")).named(
            "fr",
            Some("Chanson"),
            None,
        );
        let played = vec![own("mine"), included, catalogue("c1")];
        let m = played_module(true, played.clone(), vec![row]).await;
        let listed = m.played_pieces("u1", true).await.unwrap();

        let refs: Vec<_> = listed.iter().map(|p| p.piece.clone()).collect();
        assert_eq!(refs, played);
        let mine = listed[0].card.as_ref().unwrap();
        assert_eq!(mine.title.as_deref(), Some("My tune"));
        assert_eq!(mine.level.as_deref(), Some("advanced"));
        assert_eq!(mine.time_sig, "3/4");
        assert!(listed[1].card.is_none(), "the app has it");
        let song = listed[2].card.as_ref().unwrap();
        assert_eq!(song.title.as_deref(), Some("Song"));
        assert_eq!(song.names[0].title.as_deref(), Some("Chanson"));
    }

    #[tokio::test]
    async fn a_piece_gone_or_withdrawn_since_is_left_out() {
        let mut withdrawn = FakeCatalogRow::new("c1", "Secret", "Someone", None);
        withdrawn.moderation_status = "rejected".into();
        let played = vec![catalogue("c1"), catalogue("gone"), own("not-mine")];
        let m = played_module(false, played, vec![withdrawn]).await;
        assert_eq!(m.played_pieces("u1", false).await.unwrap(), vec![]);
    }

    #[tokio::test]
    async fn an_accepted_upload_shows_its_catalogue_card() {
        let both = PlayedPieceRef {
            own_score_id: Some("mine".into()),
            ..catalogue("c1")
        };
        let row = FakeCatalogRow::new("c1", "Published", "Someone", None);
        let m = played_module(true, vec![both.clone()], vec![row]).await;
        let listed = m.played_pieces("u1", true).await.unwrap();
        assert_eq!(listed.len(), 1);
        assert_eq!(listed[0].piece, both);
        let card = listed[0].card.as_ref().unwrap();
        assert_eq!(card.title.as_deref(), Some("Published"));
    }

    fn today() -> NaiveDate {
        NaiveDate::from_ymd_opt(2026, 7, 28).unwrap()
    }

    fn input(session_id: &str, sync: f32) -> RecordInput {
        RecordInput {
            session_id: session_id.into(),
            score_id: Some("score-1".into()),
            played_at_ms: 1_718_494_200_000,
            tz_offset_minutes: 0,
            overall_sync_pct: sync,
            session_result_json: "{}".into(),
            run: None,
        }
    }

    /// A module whose visibility gate is stubbed to `allow`.
    fn module(repo: Arc<FakePlayRepo>, allow: bool) -> PlayModule {
        let mut user = MockUserPort::new();
        user.expect_activity_visible_to()
            .returning(move |_, _, _| Ok(allow));
        PlayModule::new(repo, Arc::new(user))
    }

    #[tokio::test]
    async fn record_is_idempotent_by_session_id() {
        let repo = Arc::new(FakePlayRepo::default());
        let m = module(repo.clone(), true);
        let sid = uuid::Uuid::now_v7().to_string();
        m.record_session("u1", input(&sid, 80.0)).await.unwrap();
        // Same id again → no-op (no double-count).
        m.record_session("u1", input(&sid, 80.0)).await.unwrap();
        assert_eq!(repo.count_for("u1"), 1);
    }

    /// Records every session id handed to the leaderboard sink.
    #[derive(Default)]
    struct RecordingSink(std::sync::Mutex<Vec<String>>);

    #[async_trait::async_trait]
    impl LeaderboardSink for RecordingSink {
        async fn ingest_session(&self, session: &crate::play::PlaySession) -> Result<()> {
            self.0.lock().unwrap().push(session.session_id.clone());
            Ok(())
        }
    }

    #[tokio::test]
    async fn every_ingested_session_reaches_the_leaderboard_sink() {
        // The ingest is instrument-agnostic again (change: add-drum-scoring): the
        // interim's percussion carve-out is gone, so the sink sees every session.
        // A retried delivery is handed the SAME session again — idempotence lives
        // in the sink's monotone upsert, not in a second gate here.
        let repo = Arc::new(FakePlayRepo::default());
        let sink = Arc::new(RecordingSink::default());
        let m = module(repo.clone(), true).with_leaderboard(sink.clone());
        let sid = uuid::Uuid::now_v7().to_string();
        m.record_session("u1", input(&sid, 80.0)).await.unwrap();
        m.record_session("u1", input(&sid, 80.0)).await.unwrap();
        assert_eq!(repo.count_for("u1"), 1, "no double record");
        assert_eq!(*sink.0.lock().unwrap(), vec![sid.clone(), sid]);
    }

    #[tokio::test]
    async fn record_rejects_bad_session_id_and_clamps_sync() {
        let repo = Arc::new(FakePlayRepo::default());
        let m = module(repo.clone(), true);
        assert!(matches!(
            m.record_session("u1", input("not-a-uuid", 50.0)).await,
            Err(AppError::InvalidArgument(_))
        ));
        // Out-of-range sync is clamped to 0..=100.
        let sid = uuid::Uuid::now_v7().to_string();
        m.record_session("u1", input(&sid, 150.0)).await.unwrap();
        let pts = repo.session_points("u1").await.unwrap();
        assert_eq!(pts[0].overall_sync_pct, 100.0);
    }

    #[tokio::test]
    async fn activity_aggregates_when_visible() {
        let repo = Arc::new(FakePlayRepo::default());
        let m = module(repo.clone(), true);
        let day = 24 * 3600 * 1000i64;
        for (i, sync) in [70.0f32, 90.0].iter().enumerate() {
            let mut inp = input(&uuid::Uuid::now_v7().to_string(), *sync);
            inp.played_at_ms = 1_718_494_200_000 + i as i64 * day;
            m.record_session("owner", inp).await.unwrap();
        }
        let a = m.play_activity("viewer", "owner", today()).await.unwrap();
        assert_eq!(a.total_sessions, 2);
        assert_eq!(a.days.len(), 2);
    }

    fn practice_input(session_id: &str) -> RecordPracticeInput {
        RecordPracticeInput {
            session_id: session_id.into(),
            score_id: Some("score-1".into()),
            practiced_at_ms: 1_718_494_200_000,
            tz_offset_minutes: 0,
            run: None,
        }
    }

    #[tokio::test]
    async fn record_practice_is_idempotent_and_stays_out_of_the_scored_table() {
        let repo = Arc::new(FakePlayRepo::default());
        let m = module(repo.clone(), true);
        let sid = uuid::Uuid::now_v7().to_string();
        m.record_practice("u1", practice_input(&sid)).await.unwrap();
        // A retried delivery of the same id is a no-op (no double-count).
        m.record_practice("u1", practice_input(&sid)).await.unwrap();
        assert_eq!(repo.practice_count_for("u1"), 1);
        // ...and it never lands among the scored sessions.
        assert_eq!(repo.count_for("u1"), 0);
    }

    #[tokio::test]
    async fn record_practice_rejects_a_bad_id_and_an_absurd_offset() {
        let repo = Arc::new(FakePlayRepo::default());
        let m = module(repo.clone(), true);
        assert!(matches!(
            m.record_practice("u1", practice_input("not-a-uuid")).await,
            Err(AppError::InvalidArgument(_))
        ));
        let mut inp = practice_input(&uuid::Uuid::now_v7().to_string());
        inp.tz_offset_minutes = 20 * 60;
        assert!(matches!(
            m.record_practice("u1", inp).await,
            Err(AppError::InvalidArgument(_))
        ));
        assert_eq!(repo.practice_count_for("u1"), 0);
    }

    #[tokio::test]
    async fn activity_reports_practice_counts_without_a_success_score() {
        let repo = Arc::new(FakePlayRepo::default());
        let m = module(repo.clone(), true);
        m.record_practice("owner", practice_input(&uuid::Uuid::now_v7().to_string()))
            .await
            .unwrap();
        let a = m.play_activity("viewer", "owner", today()).await.unwrap();
        assert_eq!(a.total_sessions, 0);
        assert_eq!(a.total_practices, 1);
        assert_eq!(a.days.len(), 1);
        assert_eq!(a.days[0].count, 0);
        assert_eq!(a.days[0].practice_count, 1);
    }

    #[tokio::test]
    async fn activity_is_not_found_when_gate_refuses() {
        let repo = Arc::new(FakePlayRepo::default());
        // Even with recorded sessions, a refused gate hides them (fail-closed).
        let m = module(repo.clone(), false);
        m.record_session("owner", input(&uuid::Uuid::now_v7().to_string(), 80.0))
            .await
            .unwrap();
        assert!(matches!(
            m.play_activity("viewer", "owner", today()).await,
            Err(AppError::NotFound(_))
        ));
    }

    /// A module over a store that expects one session and gives back its run.
    async fn stored_run(input: RecordInput) -> Result<PieceRun> {
        let kept = Arc::new(std::sync::Mutex::new(None));
        let mut repo = MockPlayRepo::new();
        let to = kept.clone();
        repo.expect_record().returning(move |_, run| {
            *to.lock().unwrap() = Some(run.clone());
            Ok(())
        });
        let module = PlayModule::new(Arc::new(repo), Arc::new(MockUserPort::new()));
        module.record_session("u1", input).await?;
        let run = kept.lock().unwrap().take();
        Ok(run.expect("a stored run"))
    }

    #[tokio::test]
    async fn a_run_is_stored_as_described_with_the_score_of_its_session() {
        let id = uuid::Uuid::now_v7().to_string();
        let described = PieceRun {
            score: 12.0,
            way: PlayedWay::RightHand,
            one_handed: true,
            ..Default::default()
        };
        let run = stored_run(RecordInput {
            run: Some(described.clone()),
            ..input(&id, 72.0)
        });
        let expected = PieceRun {
            score: 72.0,
            ..described
        };
        assert_eq!(run.await.unwrap(), expected);
    }

    #[tokio::test]
    async fn a_run_of_an_older_app_is_read_from_its_detail() {
        let id = uuid::Uuid::now_v7().to_string();
        let run = stored_run(RecordInput {
            session_result_json: r#"{"hands":"left","speed":1.0}"#.into(),
            ..input(&id, 150.0)
        });
        let run = run.await.unwrap();
        assert_eq!((run.score, run.way), (100.0, PlayedWay::LeftHand));
        assert!(run.at_speed);
    }

    #[tokio::test]
    async fn a_practice_keeps_the_score_of_part_of_the_kit() {
        let mut repo = MockPlayRepo::new();
        repo.expect_record_practice()
            .withf(|s| s.run.as_ref().is_some_and(|r| r.score == 100.0))
            .return_once(|_| Ok(()));
        let module = PlayModule::new(Arc::new(repo), Arc::new(MockUserPort::new()));
        let id = uuid::Uuid::now_v7().to_string();
        let practice = |score| RecordPracticeInput {
            run: Some(PieceRun {
                score,
                way: PlayedWay::PartOfKit,
                ..Default::default()
            }),
            ..practice_input(&id)
        };
        module.record_practice("u1", practice(130.0)).await.unwrap();
        let refused = module.record_practice("u1", practice(f32::NAN)).await;
        assert!(matches!(refused, Err(AppError::InvalidArgument(_))));
    }

    #[tokio::test]
    async fn places_are_stored_for_their_player_and_nothing_for_none() {
        let mut repo = MockPlayRepo::new();
        repo.expect_set_places()
            .withf(|user, changes| user == "u1" && changes[0].state.changed_at_ms == 50)
            .times(1)
            .returning(|_, _| Ok(()));
        let module = PlayModule::new(Arc::new(repo), Arc::new(MockUserPort::new()));
        let change = PlaceChange {
            score_id: "s".into(),
            state: PlaceState {
                held: true,
                changed_at_ms: 90,
                started_at_ms: None,
            },
        };
        module.set_places("u1", vec![change], 50).await.unwrap();
        module.set_places("u1", vec![], 50).await.unwrap();
    }
}
