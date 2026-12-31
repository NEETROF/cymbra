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

//! The music module's gRPC **server** adapter: exposes `ScoreService` by
//! translating each RPC into a [`ScoreModule`] call. The caller's identity comes
//! from the internal-token interceptor (request extension), never the body, and
//! every op is scoped to that `owner_id`.

// tonic's `Status` makes `Result<_, Status>` large; unavoidable on the generated
// service signatures.
#![allow(clippy::result_large_err)]

use std::collections::HashMap;
use std::sync::Arc;

use cymbra_platform::AuthIdentity;
use tonic::{Request, Response, Status};

use crate::badges_core::{BadgeFamily, BadgeStanding, family_badges};
use crate::badges_module::BadgesModule;
use crate::catalog_daily_access::AccessState;
use crate::catalog_edit::MetadataChanges;
use crate::catalog_limits::CatalogAccessLimiter;
use crate::catalog_names::LocalizedName;
use crate::catalog_search::{CatalogHit, CatalogQuery, SortKey, is_moderation_sort_field};
use crate::course::CourseRepo;
use crate::course_progress::CourseProgressStore;
use crate::curation_rewards::{CuratorMetrics, LedgerEntry};
use crate::curation_rewards_module::{CurationRewardsModule, CuratorRewards};
use crate::erasure::{ErasureMarks, missed_erasure};
use crate::module::{PieceName, PlayerCaller, PlayerOpen};
use crate::module::{ScoreModule, UploadInput};
use crate::proto::{
    AchievementBadge, AddCatalogScoreToCollectionRequest, AddCatalogScoreToCollectionResponse,
    AddScoreToCollectionRequest, AddScoreToCollectionResponse, AdminListSoundFontsRequest,
    AdminListSoundFontsResponse, AdminRemoveUserScoreRequest, AdminRemoveUserScoreResponse,
    AdminSearchUserScoresRequest, AdminSearchUserScoresResponse, AdminSoundFont, AdminUserScore,
    CatalogAccessState as ProtoAccessState, CatalogHit as ProtoCatalogHit, CatalogLocalizedName,
    ComposerSuggestion, Course as ProtoCourse, CourseProgress as ProtoCourseProgress,
    CourseSummary as ProtoCourseSummary, CreateScoreCollectionRequest,
    CreateScoreCollectionResponse, CuratorBadge, CuratorReliability,
    CuratorRewards as ProtoRewards, DeleteScoreCollectionRequest, DeleteScoreCollectionResponse,
    DeleteScoreRequest, DeleteScoreResponse, DeleteSoundFontRequest, DeleteSoundFontResponse,
    FiledCatalogScore, GetAchievementsRequest, GetAchievementsResponse,
    GetCatalogDailyAccessRequest, GetCatalogDailyAccessResponse, GetCatalogScoreBytesRequest,
    GetCatalogScoreBytesResponse, GetCatalogScoreRequest, GetCourseProgressRequest,
    GetCourseProgressResponse, GetCourseRequest, GetCourseResponse, GetCuratorReliabilityRequest,
    GetCuratorRewardsRequest, GetMyScoreRatingRequest, GetMyScoreRatingResponse,
    GetOfflineCacheKeyRequest, GetOfflineCacheKeyResponse, GetRatingPreviewBytesRequest,
    GetRatingPreviewBytesResponse, GetScoreBytesRequest, GetScoreBytesResponse,
    GetUploadAllowanceRequest, GetUploadAllowanceResponse, ListCoursesRequest, ListCoursesResponse,
    ListFiledCatalogScoresRequest, ListFiledCatalogScoresResponse, ListMyScoresRequest,
    ListMyScoresResponse, ListRatingDeckRequest, ListRatingDeckResponse, ListRewardShopRequest,
    ListRewardShopResponse, ListSavedCatalogScoresRequest, ListSavedCatalogScoresResponse,
    ListScoreCollectionsRequest, ListScoreCollectionsResponse, ListSoundFontsRequest,
    ListSoundFontsResponse, ProposeScoreRequest, ProposeScoreResponse,
    RecordCourseCompletionRequest, RecordCourseCompletionResponse, RecordCoursePieceResultRequest,
    RecordCoursePieceResultResponse, RedeemRewardRequest, RedeemRewardResponse,
    RemoveCatalogScoreFromCollectionRequest, RemoveCatalogScoreFromCollectionResponse,
    RemoveSavedCatalogScoreRequest, RemoveSavedCatalogScoreResponse,
    RemoveScoreFromCollectionRequest, RemoveScoreFromCollectionResponse,
    RenameScoreCollectionRequest, RenameScoreCollectionResponse, ReportContentRequest,
    ReportContentResponse, RewardActivity, RewardShopItem, SaveCatalogScoreRequest,
    SaveCatalogScoreResponse, ScoreCollection, ScoreRecord, SearchCatalogRequest,
    SearchCatalogResponse, SetCatalogScoreIncludedRequest, SetCatalogScoreIncludedResponse,
    SetModerationStatusRequest, SetModerationStatusResponse, SetScoreFavoriteRequest,
    SetScoreFavoriteResponse, SetSoundFontModerationStatusRequest,
    SetSoundFontModerationStatusResponse, SetSoundFontPricingRequest, SetSoundFontPricingResponse,
    SoundFont as ProtoSoundFont, SubmitScoreRatingRequest, SubmitScoreRatingResponse,
    SuggestComposersRequest, SuggestComposersResponse, UnlockCatalogScoreForTodayRequest,
    UnlockCatalogScoreForTodayResponse, UpdateCatalogScoreRequest, UpdateCatalogScoreResponse,
    UpdateSoundFontRequest, UpdateSoundFontResponse, UploadScoreRequest,
    score_service_server::{ScoreService, ScoreServiceServer},
};
use crate::soundfont::SoundFontRepo;
use crate::user_scores::UserScore;
use cymbra_storage::ObjectStorage;

/// Wraps the score module as a tonic `ScoreService`.
pub struct ScoreGrpc {
    module: Arc<ScoreModule>,
    /// Per-user catalog access guardrail (change: add-catalog-access-limits). `None`
    /// leaves the service un-limited (used by unit tests); production wires it via
    /// [`Self::with_limiter`].
    limiter: Option<Arc<CatalogAccessLimiter>>,
    /// Persisted SoundFont catalog (change: add-soundfont-catalog-db). `None` leaves
    /// `ListSoundFonts` reporting the feature as unavailable; production wires it via
    /// [`Self::with_soundfonts`].
    soundfonts: Option<Arc<dyn SoundFontRepo>>,
    /// Private SoundFont object store (change: add-soundfont-back-office-management),
    /// so `DeleteSoundFont` can remove the object alongside the row and the admin list
    /// can report object presence. `None` when the store is unconfigured.
    soundfont_store: Option<Arc<dyn ObjectStorage>>,
    /// Curation-rewards service (change: add-curation-rewards). `None` leaves the
    /// reward RPCs reporting the feature as unavailable; production wires it via
    /// [`Self::with_rewards`].
    rewards: Option<Arc<CurationRewardsModule>>,
    /// Cross-domain badge service (change: add-achievement-badges). `None` leaves
    /// `GetAchievements` reporting the feature as unavailable; production wires it
    /// via [`Self::with_badges`].
    badges: Option<Arc<BadgesModule>>,
    /// User directory seam (change: add-soundfont-uploader-attribution): resolves a
    /// font's `uploaded_by` to the uploader pseudo (privileged read) and the opt-in
    /// public contributor credit. `None` (tests without attribution) simply leaves
    /// both absent.
    user: Option<Arc<dyn cymbra_user_port::UserPort>>,
    /// Persisted course catalog (change: add-notation-courses). `None` leaves
    /// `ListCourses`/`GetCourse` reporting the feature as unavailable; production
    /// wires it via [`Self::with_courses`].
    courses: Option<Arc<dyn CourseRepo>>,
    /// Per-user course completion (change: add-notation-courses). `None` leaves
    /// the completion RPCs reporting the feature as unavailable.
    course_progress: Option<Arc<dyn CourseProgressStore>>,
    /// Recognises a completion from before an erasure (change: add-music-data-erasure).
    erasures: ErasureMarks,
}

impl ScoreGrpc {
    pub fn new(module: Arc<ScoreModule>) -> Self {
        Self {
            module,
            limiter: None,
            soundfonts: None,
            soundfont_store: None,
            rewards: None,
            badges: None,
            user: None,
            courses: None,
            course_progress: None,
            erasures: ErasureMarks::default(),
        }
    }

    /// Attach the per-user course-progress store (cross-device completion).
    pub fn with_course_progress(mut self, store: Arc<dyn CourseProgressStore>) -> Self {
        self.course_progress = Some(store);
        self
    }

    /// Attach the erasure marks (change: add-music-data-erasure).
    pub fn with_erasures(mut self, erasures: ErasureMarks) -> Self {
        self.erasures = erasures;
        self
    }

    /// The wired course-progress store, or `UNAVAILABLE` when unconfigured.
    fn course_progress(&self) -> Result<&Arc<dyn CourseProgressStore>, Status> {
        self.course_progress
            .as_ref()
            .ok_or_else(|| Status::unavailable("course progress unavailable"))
    }

    /// Attach the persisted course catalog that backs `ListCourses`/`GetCourse`.
    pub fn with_courses(mut self, courses: Arc<dyn CourseRepo>) -> Self {
        self.courses = Some(courses);
        self
    }

    /// The wired course catalog, or `UNAVAILABLE` when unconfigured.
    fn course_repo(&self) -> Result<&Arc<dyn CourseRepo>, Status> {
        self.courses
            .as_ref()
            .ok_or_else(|| Status::unavailable("course catalog unavailable"))
    }

    /// Attach the user directory that resolves soundfont uploader attribution
    /// (change: add-soundfont-uploader-attribution).
    pub fn with_user_port(mut self, user: Arc<dyn cymbra_user_port::UserPort>) -> Self {
        self.user = Some(user);
        self
    }

    /// Attach the curation-rewards service that backs the reward RPCs.
    pub fn with_rewards(mut self, rewards: Arc<CurationRewardsModule>) -> Self {
        self.rewards = Some(rewards);
        self
    }

    /// The wired rewards service, or `UNAVAILABLE` when unconfigured.
    fn rewards(&self) -> Result<&Arc<CurationRewardsModule>, Status> {
        self.rewards
            .as_ref()
            .ok_or_else(|| Status::unavailable("curation rewards unavailable"))
    }

    /// Attach the badge service that backs `GetAchievements`.
    pub fn with_badges(mut self, badges: Arc<BadgesModule>) -> Self {
        self.badges = Some(badges);
        self
    }

    /// The wired badge service, or `UNAVAILABLE` when unconfigured.
    fn badges(&self) -> Result<&Arc<BadgesModule>, Status> {
        self.badges
            .as_ref()
            .ok_or_else(|| Status::unavailable("achievements unavailable"))
    }

    /// Attach the per-user access limiter that guards browse/search/download egress.
    pub fn with_limiter(mut self, limiter: Arc<CatalogAccessLimiter>) -> Self {
        self.limiter = Some(limiter);
        self
    }

    /// Attach the persisted SoundFont catalog that backs `ListSoundFonts` and the
    /// admin catalog RPCs.
    pub fn with_soundfonts(mut self, soundfonts: Arc<dyn SoundFontRepo>) -> Self {
        self.soundfonts = Some(soundfonts);
        self
    }

    /// Attach the private SoundFont object store so `DeleteSoundFont` removes the
    /// object with the row and the admin list can report object presence.
    pub fn with_soundfont_store(mut self, store: Arc<dyn ObjectStorage>) -> Self {
        self.soundfont_store = Some(store);
        self
    }

    /// Like [`Self::with_soundfont_store`] but takes an already-optional store (the
    /// store is `None` when unconfigured at the call site).
    pub fn with_soundfont_store_opt(mut self, store: Option<Arc<dyn ObjectStorage>>) -> Self {
        self.soundfont_store = store;
        self
    }

    /// The wired SoundFont catalog, or `UNAVAILABLE` when unconfigured.
    fn soundfont_repo(&self) -> Result<&Arc<dyn SoundFontRepo>, Status> {
        self.soundfonts
            .as_ref()
            .ok_or_else(|| Status::unavailable("soundfont catalog unavailable"))
    }

    /// Mountable tonic server.
    pub fn into_server(self) -> ScoreServiceServer<Self> {
        ScoreServiceServer::new(self)
    }

    /// Enforce the download guardrail (burst + play-aware volume) when a limiter is
    /// wired; a breach surfaces as `RESOURCE_EXHAUSTED` before any storage read.
    /// Whether the caller holds a staff role — the same rule
    /// `EvalContext::authenticated` applies (admin or moderator).
    fn is_staff(id: &AuthIdentity) -> bool {
        cymbra_platform::guard::is_staff_in_scope(id, cymbra_platform::MUSIC_SCOPE)
    }

    /// The caller's drum eligibility (change: add-drums-access), resolved once
    /// per RPC from their own identity and memberships — never from the request.
    async fn drums_eligible(&self, id: &AuthIdentity) -> bool {
        self.module
            .caller_may_see_percussion(&id.user_id, Self::is_staff(id))
            .await
    }

    async fn guard_download(&self, id: &AuthIdentity) -> Result<(), Status> {
        if let Some(l) = &self.limiter {
            l.check_download(id).await?;
        }
        Ok(())
    }

    /// Enforce the enumeration (browse/search/deck) request-rate cap when wired.
    async fn guard_enumeration(&self, id: &AuthIdentity) -> Result<(), Status> {
        if let Some(l) = &self.limiter {
            l.check_enumeration(id).await?;
        }
        Ok(())
    }
}

fn owner<T>(req: &Request<T>) -> Result<String, Status> {
    req.extensions()
        .get::<AuthIdentity>()
        .map(|id| id.user_id.clone())
        .ok_or_else(|| Status::unauthenticated("missing identity"))
}

/// The full authenticated identity (for role checks). Same unauthenticated guard
/// as [`owner`]; cloned so it outlives `req.into_inner()`.
fn identity<T>(req: &Request<T>) -> Result<AuthIdentity, Status> {
    req.extensions()
        .get::<AuthIdentity>()
        .cloned()
        .ok_or_else(|| Status::unauthenticated("missing identity"))
}

fn to_record(s: UserScore) -> ScoreRecord {
    to_record_with_proposal(s, None, None)
}

/// Build a [`ScoreRecord`] with the proposal state joined from the linked catalog row
/// (change: add-score-catalog-proposal): `status` = not-proposed / pending / accepted /
/// rejected, `reason` = the moderator's motive for a rejected proposal.
fn to_record_with_proposal(
    s: UserScore,
    status: Option<String>,
    reason: Option<String>,
) -> ScoreRecord {
    let m = s.meta;
    ScoreRecord {
        id: s.id,
        title: m.title,
        composer: m.composer,
        level: s.level,
        created_at: s.created_at,
        measure_count: m.measure_count,
        time_sig: m.time_sig,
        key_fifths: m.key_fifths,
        min_note_value: m.facets.min_note_value.map(i32::from),
        tempo_bpm: m.facets.tempo_bpm.map(i32::from),
        note_count: m.facets.note_count as i32,
        lowest_midi: m.facets.lowest_midi.map(i32::from),
        highest_midi: m.facets.highest_midi.map(i32::from),
        favorite: s.favorite,
        proposal_status: status,
        rejection_reason: reason,
        instrument: m.instrument.as_str().to_string(),
        rights_basis: s.rights_basis,
        opening_notes: m.facets.opening_notes,
        kit_pieces: m.facets.kit_pieces.map(i32::from),
        has_open_hi_hat: m.facets.has_open_hi_hat,
        // Joined by the listing.
        collection_ids: Vec::new(),
    }
}

/// Wire shape of a private-library collection (change: add-private-score-catalog).
fn to_collection(c: crate::user_collections::Collection) -> ScoreCollection {
    ScoreCollection {
        id: c.id,
        name: c.name,
        created_at: c.created_at,
    }
}

/// Wire shape of a private score on the admin takedown surface (change:
/// add-private-score-catalog). Identifying metadata only — never the bytes, and
/// never the object key.
fn to_admin_user_score(s: UserScore) -> AdminUserScore {
    AdminUserScore {
        id: s.id,
        owner_id: s.owner_id,
        title: s.meta.title,
        composer: s.meta.composer,
        size_bytes: s.size_bytes,
        created_at: s.created_at,
        rights_basis: s.rights_basis,
    }
}

/// Current UTC date, for the public-profile age gate when resolving a contributor
/// credit (change: add-score-catalog-proposal).
fn today_utc() -> chrono::NaiveDate {
    chrono::Utc::now().date_naive()
}

fn to_hit(h: CatalogHit) -> ProtoCatalogHit {
    ProtoCatalogHit {
        id: h.id,
        title: h.title,
        composer: h.composer,
        level: h.level,
        license: h.license,
        source: h.source,
        arranger: h.arranger,
        min_note_value: h.min_note_value,
        tempo_bpm: h.tempo_bpm,
        note_count: h.note_count,
        lowest_midi: h.lowest_midi,
        highest_midi: h.highest_midi,
        time_sig: h.time_sig,
        key_fifths: h.key_fifths,
        needs_review: h.needs_review,
        moderation_status: h.moderation_status,
        proposed_by: h.proposed_by,
        proposer_display_name: h.proposer_display_name,
        contributor_credit: h.contributor_credit,
        review_reason: h.review_reason,
        resubmission_note: h.resubmission_note,
        has_preview: h.has_preview,
        instrument: h.instrument.as_str().to_string(),
        localized_names: h
            .names
            .into_iter()
            .map(|n| CatalogLocalizedName {
                lang: n.lang,
                title: n.title,
                composer: n.composer,
            })
            .collect(),
        opening_notes: h.opening_notes,
        measure_count: (h.measure_count > 0).then_some(h.measure_count),
        included: h.included,
    }
}

/// The player-open caller facts the daily-access gate needs (change:
/// add-score-daily-access-rewards), resolved from the identity once per call.
///
/// All three privileges now key on **music** staff (change: harden-module-
/// boundaries, group 3). `allow_unvalidated` used to keep a "historical
/// scope-agnostic test", which on a `back-office` token meant a moderator of any
/// product could open a music score in any moderation status; `exempt_from_quota`
/// was already scope-checked, so the two disagreed about who staff was.
fn player_caller(id: &AuthIdentity) -> PlayerCaller {
    // Reviewing is not consumption, and seeing an unvalidated score is a moderation
    // act: both answer the same question, so they are computed once.
    let music_staff = id.has_role_in_scope(cymbra_platform::MUSIC_SCOPE, "admin")
        || id.has_role_in_scope(cymbra_platform::MUSIC_SCOPE, "moderator");
    PlayerCaller {
        user_id: id.user_id.clone(),
        allow_unvalidated: music_staff,
        exempt_from_quota: music_staff,
        staff: music_staff,
        // Stamped by each handler from the async flag read (the helper stays
        // sync); the default fails closed.
        eligible_for_percussion: false,
    }
}

/// Map the daily-access state to the wire type (change: add-score-daily-access-rewards).
fn to_proto_access(a: AccessState) -> ProtoAccessState {
    ProtoAccessState {
        enabled: a.enabled,
        locked: a.locked,
        free_quota: a.free_quota as i32,
        free_used: a.free_used as i32,
        resets_at_ms: a.resets_at_ms,
        day_slot_cost: a.day_slot_cost,
        spendable_balance: a.spendable_balance,
        subscriber: a.subscriber,
        upsell: a.upsell,
        opened_today: a.opened_today,
        paid_today: a.paid_today,
    }
}

/// Map the domain curator standing to the wire type (change: add-curation-rewards).
///
/// The badge grid it carries is the CURATION subset of the registry, and is
/// deprecated (design D8): it exists so an app version released before
/// `GetAchievements` keeps rendering the grid it knows. New clients ignore it.
#[allow(deprecated)]
fn to_proto_rewards(r: CuratorRewards, names: &HashMap<String, PieceName>) -> ProtoRewards {
    let earned: std::collections::HashSet<&str> =
        r.earned_badges.iter().map(String::as_str).collect();
    let badges = family_badges(BadgeFamily::Curation)
        .map(|b| CuratorBadge {
            key: b.key.to_string(),
            metric: b.metric.as_str().to_string(),
            threshold: b.threshold,
            earned: earned.contains(b.key),
        })
        .collect();
    ProtoRewards {
        lifetime_points: r.lifetime_points,
        spendable_balance: r.spendable_balance,
        level: r.level,
        level_floor: r.level_floor,
        next_level_at: r.next_level_at,
        total_ratings: r.metrics.total_ratings,
        coverage_contribution: r.metrics.coverage_contribution,
        alignment_rate: r.metrics.alignment_rate(),
        badges,
        recent: r
            .recent
            .into_iter()
            .map(|e| to_proto_activity(e, names))
            .collect(),
    }
}

/// Map one evaluated badge to the wire (change: add-achievement-badges). The
/// localized label + description ship as inline JSON maps so the client renders
/// them in its ACTIVE DISPLAY language and a new badge needs no app release
/// (design D6).
fn to_proto_badge(s: BadgeStanding) -> AchievementBadge {
    AchievementBadge {
        key: s.def.key.to_string(),
        family: s.def.family.as_str().to_string(),
        metric: s.def.metric.as_str().to_string(),
        threshold: s.def.threshold,
        track: s.def.track.unwrap_or_default().to_string(),
        tier: s.def.tier,
        earned: s.earned,
        value: s.value,
        granted_at: s.granted_at_ms,
        label_json: s.def.label.to_json(),
        description_json: s.def.description.to_json(),
    }
}

/// Map one ledger entry to the wire activity feed row, named from `names` when its
/// piece can be (change: extend-music-list-details).
fn to_proto_activity(e: LedgerEntry, names: &HashMap<String, PieceName>) -> RewardActivity {
    let name = e
        .piece()
        .and_then(|id| names.get(id))
        .cloned()
        .unwrap_or_default();
    RewardActivity {
        title: name.title,
        localized_names: name
            .localized
            .into_iter()
            .filter(|n| n.title.is_some())
            .map(|n| CatalogLocalizedName {
                lang: n.lang,
                title: n.title,
                composer: None,
            })
            .collect(),
        score_pct: e.score_pct,
        kind: e.kind.as_str().to_string(),
        amount: e.amount.clamp(i32::MIN as i64, i32::MAX as i64) as i32,
        catalog_id: e.catalog_score_id,
        reward_key: e.reward_key,
        source: e.source.map(|s| s.as_str().to_string()),
        created_at: e.created_at_ms,
    }
}

/// Map one reward-shop item to the wire type.
fn to_proto_shop_item(i: crate::curation_rewards::ShopItem) -> RewardShopItem {
    RewardShopItem {
        key: i.key,
        label: i.label,
        instrument: i.instrument,
        license: i.license,
        attribution: i.attribution.unwrap_or_default(),
        point_cost: i.point_cost.clamp(0, i32::MAX as i64) as i32,
        redeemable: i.redeemable,
        owned: i.owned,
    }
}

/// Map curator metrics to the back-office reliability wire type.
fn to_proto_reliability(m: CuratorMetrics) -> CuratorReliability {
    CuratorReliability {
        total_ratings: m.total_ratings,
        coverage_contribution: m.coverage_contribution,
        alignment_rate: m.alignment_rate(),
        settled_count: m.settled_count,
        aligned_count: m.aligned_count,
    }
}

#[tonic::async_trait]
impl ScoreService for ScoreGrpc {
    async fn upload_score(
        &self,
        req: Request<UploadScoreRequest>,
    ) -> Result<Response<ScoreRecord>, Status> {
        let owner_id = owner(&req)?;
        let caller = identity(&req)?;
        let eligible = self.drums_eligible(&caller).await;
        let r = req.into_inner();
        let rec = self
            .module
            .upload(
                &owner_id,
                UploadInput {
                    data: r.data,
                    filename: r.filename,
                    level: r.level,
                    rights_basis: r.rights_basis,
                    rights_ack: r.rights_ack,
                    fallback_title: r.fallback_title,
                    fallback_composer: r.fallback_composer,
                },
                eligible,
            )
            .await?;
        Ok(Response::new(to_record(rec)))
    }

    async fn list_my_scores(
        &self,
        req: Request<ListMyScoresRequest>,
    ) -> Result<Response<ListMyScoresResponse>, Status> {
        let owner_id = owner(&req)?;
        // A collection filter narrows the listing to that collection, in its own
        // newest-added-first order (change: add-private-score-catalog); unset lists
        // the whole private library exactly as before.
        let scores = match req.into_inner().collection_id {
            Some(cid) => {
                self.module
                    .list_contributions_in_collection(&owner_id, &cid)
                    .await?
            }
            None => self.module.list_contributions(&owner_id).await?,
        };
        let mut collections = self.module.collection_ids_by_score(&owner_id).await?;
        Ok(Response::new(ListMyScoresResponse {
            scores: scores
                .into_iter()
                .map(|(s, status, reason)| {
                    let mut rec = to_record_with_proposal(s, status, reason);
                    rec.collection_ids = collections.remove(&rec.id).unwrap_or_default();
                    rec
                })
                .collect(),
        }))
    }

    async fn propose_score(
        &self,
        req: Request<ProposeScoreRequest>,
    ) -> Result<Response<ProposeScoreResponse>, Status> {
        let id = identity(&req)?;
        let owner_id = id.user_id.clone();
        // The initial catalog status branches on the caller's role, never the body: a
        // music-scope admin proposal is auto-accepted, everyone else is pending.
        let is_admin = id.has_role_in_scope("music", "admin");
        let eligible = self.drums_eligible(&id).await;
        let r = req.into_inner();
        self.module
            .propose(
                &owner_id,
                &r.score_id,
                &r.license,
                r.rights_ack,
                r.resubmission_note.as_deref(),
                is_admin,
                eligible,
            )
            .await?;
        Ok(Response::new(ProposeScoreResponse {}))
    }

    async fn delete_score(
        &self,
        req: Request<DeleteScoreRequest>,
    ) -> Result<Response<DeleteScoreResponse>, Status> {
        let owner_id = owner(&req)?;
        let id = req.into_inner().id;
        self.module.delete(&owner_id, &id).await?;
        Ok(Response::new(DeleteScoreResponse {}))
    }

    async fn get_score_bytes(
        &self,
        req: Request<GetScoreBytesRequest>,
    ) -> Result<Response<GetScoreBytesResponse>, Status> {
        let owner_id = owner(&req)?;
        let r = req.into_inner();
        let out = self
            .module
            .get_bytes(&owner_id, &r.id, r.if_none_match.as_deref())
            .await?;
        Ok(Response::new(GetScoreBytesResponse {
            data: out.data,
            etag: out.etag,
            unchanged: out.unchanged,
        }))
    }

    async fn get_offline_cache_key(
        &self,
        req: Request<GetOfflineCacheKeyRequest>,
    ) -> Result<Response<GetOfflineCacheKeyResponse>, Status> {
        // Owner-scoped: the secret is created on first request and returned unchanged
        // thereafter, so the same favorites decrypt across the caller's devices. The
        // value is sensitive — it is never logged (change: add-offline-score-cache).
        let owner_id = owner(&req)?;
        let secret = self.module.offline_cache_secret(&owner_id).await?;
        Ok(Response::new(GetOfflineCacheKeyResponse { secret }))
    }

    /// Lists the server-owned SoundFont catalog (change: add-soundfont-catalog-db)
    /// so the client offers only fonts that actually exist. Authenticated; the bytes
    /// are fetched separately via the `GET /soundfonts/{id}` delivery route.
    async fn list_sound_fonts(
        &self,
        req: Request<ListSoundFontsRequest>,
    ) -> Result<Response<ListSoundFontsResponse>, Status> {
        identity(&req)?; // authenticated-only; the public catalog is the same for everyone
        let repo = self.soundfont_repo()?;
        // Public listing: only validated (`accepted`) fonts are offered. Unvalidated
        // fonts are visible only through the admin listing (change: add-soundfont-moderation).
        let fonts = repo
            .list_accepted()
            .await
            .map_err(|e| Status::internal(format!("list soundfonts: {e}")))?;
        // Opt-in public contributor credit (change: add-soundfont-uploader-attribution):
        // resolve every uploader id in ONE batched, fail-closed directory call — only a
        // `Public`, age-eligible profile comes back, so a private/unresolvable/seeded
        // uploader simply yields no credit. The raw `uploaded_by` id never leaves here.
        let mut credits: std::collections::HashMap<String, String> = Default::default();
        if let Some(user) = &self.user {
            let ids: Vec<String> = {
                let mut ids: Vec<String> =
                    fonts.iter().filter_map(|f| f.uploaded_by.clone()).collect();
                ids.sort();
                ids.dedup();
                ids
            };
            if !ids.is_empty()
                && let Some(profiles) = crate::seam::optional(
                    "listable profiles",
                    user.listable_profiles(&ids, today_utc()).await,
                )
            {
                for p in profiles {
                    if let Some(name) = p.handle.or(p.display_name) {
                        credits.insert(p.user_id, name);
                    }
                }
            }
        }
        // `has_preview` lets the app grey a locked font's play control up front when no
        // preview clip exists yet (change: add-soundfont-entitlement-previews).
        let mut soundfonts = Vec::with_capacity(fonts.len());
        for f in fonts {
            let has_preview = match &self.soundfont_store {
                Some(s) => s
                    .size(&crate::soundfont_preview::preview_object_key(&f.id))
                    .await
                    .is_ok(),
                None => false,
            };
            let contributor_credit = f
                .uploaded_by
                .as_deref()
                .and_then(|id| credits.get(id).cloned())
                .unwrap_or_default();
            soundfonts.push(ProtoSoundFont {
                id: f.id,
                label: f.label,
                license: f.license,
                attribution: f.attribution.unwrap_or_default(),
                instrument: f.instrument,
                has_preview,
                contributor_credit,
                model: f.model.unwrap_or_default(),
            });
        }
        Ok(Response::new(ListSoundFontsResponse { soundfonts }))
    }

    /// The published course catalog (change: add-notation-courses) — metadata only,
    /// grouped by track/level; the manifest body is fetched per course by
    /// [`Self::get_course`]. Authenticated; the catalog is the same for everyone.
    async fn list_courses(
        &self,
        req: Request<ListCoursesRequest>,
    ) -> Result<Response<ListCoursesResponse>, Status> {
        identity(&req)?; // authenticated-only
        let repo = self.course_repo()?;
        let summaries = repo
            .list_published()
            .await
            .map_err(|e| Status::internal(format!("list courses: {e}")))?;
        let courses = summaries
            .into_iter()
            .map(|s| ProtoCourseSummary {
                id: s.id,
                instrument: s.instrument,
                track: s.track,
                level: s.level,
                sort_order: s.sort_order,
                schema_version: s.schema_version,
                title_json: s.title,
                unit: s.unit,
                unit_title_json: s.unit_title,
            })
            .collect();
        Ok(Response::new(ListCoursesResponse { courses }))
    }

    /// A single published course with its manifest blob (change:
    /// add-notation-courses). The manifest is served opaquely; the client
    /// interprets the blocks. An unknown/unpublished id yields an absent course.
    async fn get_course(
        &self,
        req: Request<GetCourseRequest>,
    ) -> Result<Response<GetCourseResponse>, Status> {
        identity(&req)?; // authenticated-only
        let repo = self.course_repo()?;
        let id = req.into_inner().id;
        let course = repo
            .get(&id)
            .await
            .map_err(|e| Status::internal(format!("get course: {e}")))?
            .map(|c| ProtoCourse {
                summary: Some(ProtoCourseSummary {
                    id: c.summary.id,
                    instrument: c.summary.instrument,
                    track: c.summary.track,
                    level: c.summary.level,
                    sort_order: c.summary.sort_order,
                    schema_version: c.summary.schema_version,
                    title_json: c.summary.title,
                    unit: c.summary.unit,
                    unit_title_json: c.summary.unit_title,
                }),
                content_json: c.content,
            });
        Ok(Response::new(GetCourseResponse { course }))
    }

    /// Records that the caller completed a course (change: add-notation-courses).
    /// Owner-scoped and idempotent: the first completion returns
    /// `newly_completed = true` (the once-per-course badge signal), a replay only
    /// bumps the count.
    async fn record_course_completion(
        &self,
        req: Request<RecordCourseCompletionRequest>,
    ) -> Result<Response<RecordCourseCompletionResponse>, Status> {
        let owner_id = owner(&req)?;
        let RecordCourseCompletionRequest {
            course_id,
            known_erased_at,
        } = req.into_inner();
        let store = self.course_progress()?;
        let erased_at = self.erasures.erased_at(&owner_id).await?;
        if missed_erasure(known_erased_at, erased_at) {
            return Ok(Response::new(RecordCourseCompletionResponse {
                newly_completed: false,
                play_count: 0,
            }));
        }
        let outcome = store
            .record_completion(&owner_id, &course_id)
            .await
            .map_err(|e| Status::internal(format!("record course completion: {e}")))?;
        Ok(Response::new(RecordCourseCompletionResponse {
            newly_completed: outcome.newly_completed,
            play_count: outcome.play_count as i32,
        }))
    }

    /// The caller's course completion, read back on any device (change:
    /// add-notation-courses). Owner-scoped.
    async fn get_course_progress(
        &self,
        req: Request<GetCourseProgressRequest>,
    ) -> Result<Response<GetCourseProgressResponse>, Status> {
        let owner_id = owner(&req)?;
        let store = self.course_progress()?;
        let progress = store
            .list(&owner_id)
            .await
            .map_err(|e| Status::internal(format!("get course progress: {e}")))?
            .into_iter()
            .map(|p| ProtoCourseProgress {
                course_id: p.course_id,
                completed: p.completed,
                play_count: p.play_count as i32,
                passed_at_ms: p.passed_at.map_or(0, |t| t.timestamp_millis()),
                best_sync_pct: p.best_sync_pct,
            })
            .collect();
        Ok(Response::new(GetCourseProgressResponse { progress }))
    }

    /// One piece-step run of a course (change: add-music-piece-lessons).
    /// Owner-scoped; first pass wins, the best only rises; never a completion.
    async fn record_course_piece_result(
        &self,
        req: Request<RecordCoursePieceResultRequest>,
    ) -> Result<Response<RecordCoursePieceResultResponse>, Status> {
        let owner_id = owner(&req)?;
        let RecordCoursePieceResultRequest {
            course_id,
            passed,
            sync_pct,
            known_erased_at,
        } = req.into_inner();
        if !(0.0..=100.0).contains(&sync_pct) || !sync_pct.is_finite() {
            return Err(Status::invalid_argument("sync_pct must be within 0..=100"));
        }
        let erased_at = self.erasures.erased_at(&owner_id).await?;
        if missed_erasure(known_erased_at, erased_at) {
            return Ok(Response::new(RecordCoursePieceResultResponse {
                newly_passed: false,
                best_sync_pct: 0.0,
            }));
        }
        let store = self.course_progress()?;
        let outcome = store
            .record_piece_result(&owner_id, &course_id, passed, sync_pct)
            .await
            .map_err(|e| Status::internal(format!("record course piece result: {e}")))?;
        Ok(Response::new(RecordCoursePieceResultResponse {
            newly_passed: outcome.newly_passed,
            best_sync_pct: outcome.best_sync_pct,
        }))
    }

    /// Admin list of the SoundFont catalog (change:
    /// add-soundfont-back-office-management). Music-scope moderator/admin only; carries
    /// the storage-facing fields the user listing omits and reports object presence.
    async fn admin_list_sound_fonts(
        &self,
        req: Request<AdminListSoundFontsRequest>,
    ) -> Result<Response<AdminListSoundFontsResponse>, Status> {
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &identity(&req)?,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let repo = self.soundfont_repo()?;
        let r = req.into_inner();
        // Paging (change: add-soundfont-moderation): clamp the page size, treat an
        // empty status filter as "all".
        const DEFAULT_LIMIT: i32 = 50;
        const MAX_LIMIT: i32 = 200;
        let limit = if r.limit <= 0 {
            DEFAULT_LIMIT
        } else {
            r.limit.min(MAX_LIMIT)
        };
        let offset = r.offset.max(0);
        let status = (!r.moderation_status.is_empty()).then_some(r.moderation_status.as_str());
        let (fonts, total) = repo
            .list_admin_page(status, limit as i64, offset as i64)
            .await
            .map_err(|e| Status::internal(format!("list soundfonts: {e}")))?;
        // Catalog-wide counts for the KPI cards (independent of the filter/page).
        let counts = repo
            .status_counts()
            .await
            .map_err(|e| Status::internal(format!("soundfont counts: {e}")))?;
        let page_len = fonts.len() as i32;
        // Privileged uploader attribution (change: add-soundfont-uploader-attribution):
        // resolve each page's `uploaded_by` ids (deduped) to the contributor's pseudo,
        // unconditionally (audit surface — independent of profile visibility). A seeded
        // font has no uploader and simply carries no pseudo; an unresolvable id degrades
        // to none rather than failing the listing.
        let mut pseudos: std::collections::HashMap<String, String> = Default::default();
        if let Some(user) = &self.user {
            let ids: Vec<&String> = {
                let mut ids: Vec<&String> = fonts
                    .iter()
                    .filter_map(|f| f.uploaded_by.as_ref())
                    .collect();
                ids.sort();
                ids.dedup();
                ids
            };
            for id in ids {
                if let Some(acct) =
                    crate::seam::optional("uploader account", user.get_account(id).await)
                    && let Some(name) = acct.handle.or(acct.display_name)
                {
                    pseudos.insert(id.clone(), name);
                }
            }
        }
        let mut soundfonts = Vec::with_capacity(fonts.len());
        for f in fonts {
            let (has_object, has_preview) = match &self.soundfont_store {
                Some(s) => (
                    s.size(&f.object_key).await.is_ok(),
                    s.size(&crate::soundfont_preview::preview_object_key(&f.id))
                        .await
                        .is_ok(),
                ),
                None => (false, false),
            };
            let uploader_display_name = f
                .uploaded_by
                .as_deref()
                .and_then(|id| pseudos.get(id).cloned())
                .unwrap_or_default();
            soundfonts.push(AdminSoundFont {
                id: f.id,
                label: f.label,
                object_key: f.object_key,
                instrument: f.instrument,
                license: f.license,
                attribution: f.attribution.unwrap_or_default(),
                size_bytes: f.size_bytes.unwrap_or(0),
                has_object,
                moderation_status: f.moderation_status,
                reviewed_by: f.reviewed_by.unwrap_or_default(),
                reviewed_at: f.reviewed_at.map(|t| t.to_rfc3339()).unwrap_or_default(),
                uploaded_by: f.uploaded_by.unwrap_or_default(),
                content_sha256: f.content_sha256.unwrap_or_default(),
                has_preview,
                uploader_display_name,
                resubmission_note: f.resubmission_note.unwrap_or_default(),
                // Pricing (change: add-soundfont-reward-pricing) — privileged listing
                // only, so the back office can show the current price and initialize
                // the pricing control. Never on the public `SoundFont`.
                point_cost: f.point_cost as i32,
                redeemable: f.redeemable,
                model: f.model.unwrap_or_default(),
            });
        }
        Ok(Response::new(AdminListSoundFontsResponse {
            soundfonts,
            next_offset: offset + page_len,
            total: total as i32,
            pending_count: counts.pending as i32,
            accepted_count: counts.accepted as i32,
            rejected_count: counts.rejected as i32,
            total_count: counts.total as i32,
        }))
    }

    /// Edit a font's metadata (music-scope moderator/admin only). Id and object_key
    /// are immutable; bytes are replaced by re-upload through the HTTP route.
    async fn update_sound_font(
        &self,
        req: Request<UpdateSoundFontRequest>,
    ) -> Result<Response<UpdateSoundFontResponse>, Status> {
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &identity(&req)?,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let repo = self.soundfont_repo()?;
        let r = req.into_inner();
        let attribution = (!r.attribution.is_empty()).then_some(r.attribution.as_str());
        // What the sound is (change: add-music-sound-models): checked against its
        // instrument before anything is written.
        let model = match r.model.as_deref() {
            None => None,
            Some(key) => {
                let entry = repo
                    .lookup(&r.id)
                    .await
                    .map_err(|e| Status::internal(format!("lookup soundfont: {e}")))?
                    .ok_or_else(|| Status::not_found("soundfont not found"))?;
                Some(crate::soundfont_model::decide(&entry.instrument, key)?)
            }
        };
        let updated = repo
            .update_meta(&r.id, &r.label, &r.license, attribution, model)
            .await
            .map_err(|e| Status::internal(format!("update soundfont: {e}")))?;
        if !updated {
            return Err(Status::not_found("soundfont not found"));
        }
        Ok(Response::new(UpdateSoundFontResponse {}))
    }

    /// Remove a font (music-scope moderator/admin only): delete the catalog row, then
    /// best-effort delete the stored object. The row is removed even if object deletion
    /// fails, so the font immediately stops being offered.
    async fn delete_sound_font(
        &self,
        req: Request<DeleteSoundFontRequest>,
    ) -> Result<Response<DeleteSoundFontResponse>, Status> {
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &identity(&req)?,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let repo = self.soundfont_repo()?;
        let font_id = req.into_inner().id;
        let entry = repo
            .lookup(&font_id)
            .await
            .map_err(|e| Status::internal(format!("lookup soundfont: {e}")))?;
        let Some(entry) = entry else {
            return Err(Status::not_found("soundfont not found"));
        };
        repo.delete(&font_id)
            .await
            .map_err(|e| Status::internal(format!("delete soundfont: {e}")))?;
        if let Some(store) = &self.soundfont_store
            && let Err(e) = store.delete(&entry.object_key).await
        {
            tracing::warn!("soundfont object {} not deleted: {e}", entry.object_key);
        }
        Ok(Response::new(DeleteSoundFontResponse {}))
    }

    /// Set a font's moderation status (change: add-soundfont-moderation). Music-scope
    /// moderator/admin only; the reviewer is the authenticated caller (never the body)
    /// and is stamped as `reviewed_by` alongside the status.
    async fn set_sound_font_moderation_status(
        &self,
        req: Request<SetSoundFontModerationStatusRequest>,
    ) -> Result<Response<SetSoundFontModerationStatusResponse>, Status> {
        let id = identity(&req)?;
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &id,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let r = req.into_inner();
        if !matches!(r.status.as_str(), "pending" | "accepted" | "rejected") {
            return Err(Status::invalid_argument(
                "status must be pending, accepted, or rejected",
            ));
        }
        let repo = self.soundfont_repo()?;
        // Accepting a font publishes it as publicly auditionable, so a preview clip is
        // MANDATORY (change: add-soundfont-entitlement-previews): the moderator generates
        // it ("Generate sample"), auditions it, then accepts. Refuse acceptance until the
        // preview object exists. Only the `accepted` transition is gated (pending/rejected
        // need none); an unknown id still resolves to NotFound via `set_moderation_status`.
        if r.status == "accepted"
            && repo
                .lookup(&r.id)
                .await
                .map_err(|e| Status::internal(format!("lookup soundfont: {e}")))?
                .is_some()
        {
            let key = crate::soundfont_preview::preview_object_key(&r.id);
            let has_preview = match &self.soundfont_store {
                Some(store) => store.size(&key).await.is_ok(),
                None => false,
            };
            if !has_preview {
                return Err(Status::failed_precondition(
                    "a preview sample must be generated before accepting this soundfont",
                ));
            }
        }
        // The reason is the rejection motive (change: add-soundfont-uploader-
        // attribution): keep it only on `rejected`, so accepting or re-queuing clears
        // any stale reason (mirrors the score path).
        let reason = r
            .reason
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty() && r.status == "rejected");
        let matched = repo
            .set_moderation_status(&r.id, &r.status, &id.user_id, reason)
            .await
            .map_err(|e| Status::internal(format!("set soundfont moderation status: {e}")))?;
        if !matched {
            return Err(Status::not_found("soundfont not found"));
        }
        Ok(Response::new(SetSoundFontModerationStatusResponse {}))
    }

    /// Set a font's reward price (change: add-soundfont-reward-pricing). Music-scope
    /// **admin** only — see [`crate::soundfont_pricing::decide`] for why this is a
    /// stronger gate than the moderator-or-admin one on metadata/moderation. Writes only
    /// `point_cost`/`redeemable`; an unknown id is `NotFound` and nothing is written.
    async fn set_sound_font_pricing(
        &self,
        req: Request<SetSoundFontPricingRequest>,
    ) -> Result<Response<SetSoundFontPricingResponse>, Status> {
        let id = identity(&req)?;
        let r = req.into_inner();
        let point_cost = crate::soundfont_pricing::decide(&id, r.point_cost)?;
        let repo = self.soundfont_repo()?;
        let matched = repo
            .set_pricing(&r.id, point_cost, r.redeemable)
            .await
            .map_err(|e| Status::internal(format!("set soundfont pricing: {e}")))?;
        if !matched {
            return Err(Status::not_found("soundfont not found"));
        }
        Ok(Response::new(SetSoundFontPricingResponse {}))
    }

    async fn set_score_favorite(
        &self,
        req: Request<SetScoreFavoriteRequest>,
    ) -> Result<Response<SetScoreFavoriteResponse>, Status> {
        let owner_id = owner(&req)?;
        let r = req.into_inner();
        self.module
            .set_favorite(&owner_id, &r.id, r.favorite)
            .await?;
        Ok(Response::new(SetScoreFavoriteResponse {}))
    }

    async fn get_upload_allowance(
        &self,
        req: Request<GetUploadAllowanceRequest>,
    ) -> Result<Response<GetUploadAllowanceResponse>, Status> {
        let owner_id = owner(&req)?;
        let (remaining, max, window_days, upgrade_raises_limit) =
            self.module.upload_allowance(&owner_id).await?;
        Ok(Response::new(GetUploadAllowanceResponse {
            remaining: remaining as i32,
            max: max as i32,
            window_days: window_days as i32,
            upgrade_raises_limit,
        }))
    }

    // --- private-library collections (change: add-private-score-catalog) -----
    // Owner-scoped throughout: the owner comes from the token via `owner()`, never
    // from the request, so there is no cross-owner path to express.

    async fn create_score_collection(
        &self,
        req: Request<CreateScoreCollectionRequest>,
    ) -> Result<Response<CreateScoreCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        let c = self
            .module
            .create_collection(&owner_id, &req.into_inner().name)
            .await?;
        Ok(Response::new(CreateScoreCollectionResponse {
            collection: Some(to_collection(c)),
        }))
    }

    async fn rename_score_collection(
        &self,
        req: Request<RenameScoreCollectionRequest>,
    ) -> Result<Response<RenameScoreCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        let r = req.into_inner();
        self.module
            .rename_collection(&owner_id, &r.id, &r.name)
            .await?;
        Ok(Response::new(RenameScoreCollectionResponse {}))
    }

    async fn delete_score_collection(
        &self,
        req: Request<DeleteScoreCollectionRequest>,
    ) -> Result<Response<DeleteScoreCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        self.module
            .delete_collection(&owner_id, &req.into_inner().id)
            .await?;
        Ok(Response::new(DeleteScoreCollectionResponse {}))
    }

    async fn list_score_collections(
        &self,
        req: Request<ListScoreCollectionsRequest>,
    ) -> Result<Response<ListScoreCollectionsResponse>, Status> {
        let owner_id = owner(&req)?;
        let cols = self.module.list_collections(&owner_id).await?;
        Ok(Response::new(ListScoreCollectionsResponse {
            collections: cols.into_iter().map(to_collection).collect(),
        }))
    }

    async fn add_score_to_collection(
        &self,
        req: Request<AddScoreToCollectionRequest>,
    ) -> Result<Response<AddScoreToCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        let r = req.into_inner();
        self.module
            .add_to_collection(&owner_id, &r.collection_id, &r.score_id)
            .await?;
        Ok(Response::new(AddScoreToCollectionResponse {}))
    }

    async fn remove_score_from_collection(
        &self,
        req: Request<RemoveScoreFromCollectionRequest>,
    ) -> Result<Response<RemoveScoreFromCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        let r = req.into_inner();
        self.module
            .remove_from_collection(&owner_id, &r.collection_id, &r.score_id)
            .await?;
        Ok(Response::new(RemoveScoreFromCollectionResponse {}))
    }

    async fn add_catalog_score_to_collection(
        &self,
        req: Request<AddCatalogScoreToCollectionRequest>,
    ) -> Result<Response<AddCatalogScoreToCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        let eligible = self.drums_eligible(&identity(&req)?).await;
        let r = req.into_inner();
        self.module
            .file_catalog_score(&owner_id, &r.collection_id, &r.catalog_id, eligible)
            .await?;
        Ok(Response::new(AddCatalogScoreToCollectionResponse {}))
    }

    async fn remove_catalog_score_from_collection(
        &self,
        req: Request<RemoveCatalogScoreFromCollectionRequest>,
    ) -> Result<Response<RemoveCatalogScoreFromCollectionResponse>, Status> {
        let owner_id = owner(&req)?;
        let r = req.into_inner();
        self.module
            .unfile_catalog_score(&owner_id, &r.collection_id, &r.catalog_id)
            .await?;
        Ok(Response::new(RemoveCatalogScoreFromCollectionResponse {}))
    }

    async fn list_filed_catalog_scores(
        &self,
        req: Request<ListFiledCatalogScoresRequest>,
    ) -> Result<Response<ListFiledCatalogScoresResponse>, Status> {
        let owner_id = owner(&req)?;
        let eligible = self.drums_eligible(&identity(&req)?).await;
        let (mut hits, mut filed) = self
            .module
            .list_filed_catalog_scores(&owner_id, eligible)
            .await?;
        // Public read: sanitise privileged proposer fields, add any opt-in credit.
        self.module
            .attach_public_credit(&mut hits, today_utc())
            .await;
        Ok(Response::new(ListFiledCatalogScoresResponse {
            scores: hits
                .into_iter()
                .map(|h| FiledCatalogScore {
                    collection_ids: filed.remove(&h.id).unwrap_or_default(),
                    hit: Some(to_hit(h)),
                })
                .collect(),
        }))
    }

    // --- private-score takedown (change: add-private-score-catalog) ----------
    // Music-scope admin only, on BOTH handlers. Never serves bytes.

    async fn admin_search_user_scores(
        &self,
        req: Request<AdminSearchUserScoresRequest>,
    ) -> Result<Response<AdminSearchUserScoresResponse>, Status> {
        let id = identity(&req)?;
        cymbra_platform::guard::require_admin_in_scope(&id, "music")?;
        let r = req.into_inner();
        let hits = self
            .module
            .admin_search_user_scores(
                r.owner_id.as_deref(),
                r.title.as_deref(),
                i64::from(r.limit),
                i64::from(r.offset),
            )
            .await?;
        Ok(Response::new(AdminSearchUserScoresResponse {
            scores: hits.into_iter().map(to_admin_user_score).collect(),
        }))
    }

    async fn admin_remove_user_score(
        &self,
        req: Request<AdminRemoveUserScoreRequest>,
    ) -> Result<Response<AdminRemoveUserScoreResponse>, Status> {
        let id = identity(&req)?;
        cymbra_platform::guard::require_admin_in_scope(&id, "music")?;
        let r = req.into_inner();
        // The acting admin is the authenticated caller, never the body.
        self.module
            .admin_remove_user_score(&id.user_id, &r.id, &r.reason)
            .await?;
        Ok(Response::new(AdminRemoveUserScoreResponse {}))
    }

    // --- Score Hub (change: score-hub-search) -------------------------------
    // Every handler asserts an authenticated identity via `owner()` (the strict
    // interceptor already rejects unauthenticated calls; this is defense-in-depth
    // and the identity source for the owner-scoped ops). Search + bytes are
    // catalog-wide, so they require identity but do not scope by owner.

    async fn suggest_composers(
        &self,
        req: Request<SuggestComposersRequest>,
    ) -> Result<Response<SuggestComposersResponse>, Status> {
        let id = identity(&req)?;
        self.guard_enumeration(&id).await?;
        let eligible_for_percussion = self.drums_eligible(&id).await;
        let r = req.into_inner();
        let composers = self
            .module
            .suggest_composers(
                &r.text,
                r.instrument.as_deref().map(crate::repo::Instrument::parse),
                eligible_for_percussion,
            )
            .await?
            .into_iter()
            .map(|c| ComposerSuggestion {
                name: c.name,
                author: c.author,
            })
            .collect();
        Ok(Response::new(SuggestComposersResponse { composers }))
    }

    async fn search_catalog(
        &self,
        req: Request<SearchCatalogRequest>,
    ) -> Result<Response<SearchCatalogResponse>, Status> {
        let id = identity(&req)?; // authenticated-only (catalog is public, not owner-scoped)
        self.guard_enumeration(&id).await?; // per-user browse cap (scrape guard)
        // The moderation-status filter and any moderation-oriented sort key are
        // privileged and back-office-only: when the caller uses either, they MUST be
        // authorised — reject with PERMISSION_DENIED and run no query otherwise.
        // #1 restricted this to `admin`; this change (add-moderation-back-office)
        // widens it to admin-or-(music) moderator.
        let uses_moderation = req.get_ref().moderation_status.is_some()
            || req.get_ref().review_queue.unwrap_or(false)
            || req.get_ref().all_statuses.unwrap_or(false)
            || req.get_ref().has_preview.is_some()
            || req
                .get_ref()
                .sort
                .iter()
                .any(|k| is_moderation_sort_field(&k.field));
        if uses_moderation {
            cymbra_platform::guard::require_moderator_or_admin_in_scope(
                &id,
                cymbra_platform::MUSIC_SCOPE,
            )?;
        }
        let eligible_for_percussion = self.drums_eligible(&id).await;
        let r = req.into_inner();
        let offset = r.offset;
        let query = CatalogQuery {
            query: r.query,
            author: r.author,
            level: r.level,
            eligible_for_percussion,
            facets: crate::catalog_search::FacetFilters {
                instrument: r.instrument.as_deref().map(crate::repo::Instrument::parse),
                max_note_value: r.max_note_value.map(|v| v.clamp(0, i16::MAX as i32) as i16),
                has_chords: r.has_chords,
                has_tuplets: r.has_tuplets,
                has_dotted: r.has_dotted,
                max_ambitus_semitones: r
                    .max_ambitus_semitones
                    .map(|v| v.clamp(0, i16::MAX as i32) as i16),
                staff_count: r.staff_count.map(|v| v.clamp(0, i16::MAX as i32) as i16),
                min_bpm: r.min_bpm,
                max_bpm: r.max_bpm,
                min_kit_pieces: r.min_kit_pieces.map(|v| v.clamp(0, i16::MAX as i32) as i16),
                max_kit_pieces: r.max_kit_pieces.map(|v| v.clamp(0, i16::MAX as i32) as i16),
                has_open_hi_hat: r.has_open_hi_hat,
            },
            moderation_status: r.moderation_status,
            review_queue: r.review_queue.unwrap_or(false),
            all_statuses: r.all_statuses.unwrap_or(false),
            source: r.source,
            has_preview: r.has_preview,
            sort: r
                .sort
                .into_iter()
                .map(|k| SortKey {
                    field: k.field,
                    descending: k.descending,
                })
                .collect(),
            limit: r.limit as i64,
            offset: r.offset as i64,
        };
        let privileged = uses_moderation || query.moderation_status.is_some() || query.review_queue;
        let (mut hits, total) = self.module.search_catalog(query).await?;
        // Proposer attribution (change: add-score-catalog-proposal): a privileged read
        // resolves the proposer pseudo for the review queue; a normal read is sanitised
        // (privileged fields stripped) and gets only the opt-in public credit.
        if privileged {
            self.module.attach_review_attribution(&mut hits).await;
        } else {
            self.module
                .attach_public_credit(&mut hits, today_utc())
                .await;
        }
        let next_offset = offset.max(0) + hits.len() as i32;
        Ok(Response::new(SearchCatalogResponse {
            hits: hits.into_iter().map(to_hit).collect(),
            next_offset,
            total: total.clamp(0, i32::MAX as i64) as i32,
        }))
    }

    async fn save_catalog_score(
        &self,
        req: Request<SaveCatalogScoreRequest>,
    ) -> Result<Response<SaveCatalogScoreResponse>, Status> {
        let owner_id = owner(&req)?;
        let eligible = self.drums_eligible(&identity(&req)?).await;
        let catalog_id = req.into_inner().catalog_id;
        self.module
            .save_catalog_score(&owner_id, &catalog_id, eligible)
            .await?;
        Ok(Response::new(SaveCatalogScoreResponse {}))
    }

    async fn remove_saved_catalog_score(
        &self,
        req: Request<RemoveSavedCatalogScoreRequest>,
    ) -> Result<Response<RemoveSavedCatalogScoreResponse>, Status> {
        let owner_id = owner(&req)?;
        let catalog_id = req.into_inner().catalog_id;
        self.module
            .remove_saved_catalog_score(&owner_id, &catalog_id)
            .await?;
        Ok(Response::new(RemoveSavedCatalogScoreResponse {}))
    }

    async fn list_saved_catalog_scores(
        &self,
        req: Request<ListSavedCatalogScoresRequest>,
    ) -> Result<Response<ListSavedCatalogScoresResponse>, Status> {
        let owner_id = owner(&req)?;
        let eligible = self.drums_eligible(&identity(&req)?).await;
        let mut hits = self
            .module
            .list_saved_catalog_scores(&owner_id, eligible)
            .await?;
        // Public read: sanitise privileged proposer fields, add any opt-in credit.
        self.module
            .attach_public_credit(&mut hits, today_utc())
            .await;
        Ok(Response::new(ListSavedCatalogScoresResponse {
            hits: hits.into_iter().map(to_hit).collect(),
        }))
    }

    async fn get_catalog_score_bytes(
        &self,
        req: Request<GetCatalogScoreBytesRequest>,
    ) -> Result<Response<GetCatalogScoreBytesResponse>, Status> {
        // Authenticated-only. A moderator/admin may open a score in any moderation
        // status (to review it); a normal caller is served only `accepted` bytes and
        // gets not-found otherwise (change: add-score-moderation-gating, widened to
        // moderator by add-moderation-back-office).
        let id = identity(&req)?;
        self.guard_download(&id).await?; // per-user download guardrail (scrape guard) — abuse cap FIRST
        let mut caller = player_caller(&id);
        caller.eligible_for_percussion = self.drums_eligible(&id).await;
        let r = req.into_inner();
        // Opening a score in the player runs the freemium daily-access gate (change:
        // add-score-daily-access-rewards): a locked piece answers with empty data and
        // `access.locked` — a state, never an error, never `unchanged`. A served open
        // records the coverage engagement signal (change: add-post-play-rating-
        // prompt) and honours the offline cache's conditional fetch (change:
        // add-offline-score-cache) so an unchanged copy skips the re-download.
        let PlayerOpen { bytes, access } = self
            .module
            .catalog_bytes_for_player(&caller, &r.catalog_id, r.if_none_match.as_deref())
            .await?;
        Ok(Response::new(GetCatalogScoreBytesResponse {
            data: bytes.data,
            etag: bytes.etag,
            unchanged: bytes.unchanged,
            access: access.map(to_proto_access),
        }))
    }

    async fn get_catalog_daily_access(
        &self,
        req: Request<GetCatalogDailyAccessRequest>,
    ) -> Result<Response<GetCatalogDailyAccessResponse>, Status> {
        // The caller's own daily-access state (change: add-score-daily-access-
        // rewards, design D3): one read for the hub/library chip + opened-today
        // marks. Counts as a browse for the enumeration guard.
        let id = identity(&req)?;
        self.guard_enumeration(&id).await?;
        let caller = player_caller(&id);
        let state = self.module.catalog_daily_access(&caller).await?;
        Ok(Response::new(GetCatalogDailyAccessResponse {
            state: state.map(to_proto_access),
        }))
    }

    async fn unlock_catalog_score_for_today(
        &self,
        req: Request<UnlockCatalogScoreForTodayRequest>,
    ) -> Result<Response<UnlockCatalogScoreForTodayResponse>, Status> {
        // The confirmed points day-slot (change: add-score-daily-access-rewards,
        // design D4): not-found for a piece the caller may not see, a typed
        // precondition failure (nothing written) when the balance is short.
        let id = identity(&req)?;
        let mut caller = player_caller(&id);
        caller.eligible_for_percussion = self.drums_eligible(&id).await;
        let catalog_id = req.into_inner().catalog_id;
        let state = self
            .module
            .unlock_catalog_for_today(&caller, &catalog_id)
            .await?;
        Ok(Response::new(UnlockCatalogScoreForTodayResponse {
            state: state.map(to_proto_access),
        }))
    }

    async fn get_rating_preview_bytes(
        &self,
        req: Request<GetRatingPreviewBytesRequest>,
    ) -> Result<Response<GetRatingPreviewBytesResponse>, Status> {
        // Authenticated-only (any signed-in rater). Serves a `pending` or `accepted`
        // score's bytes for the deck's read-only preview; a `rejected`/unknown id is
        // not-found. The player-open bytes path and library save stay accepted-only
        // (change: rate-pending-scores).
        let id = identity(&req)?;
        self.guard_download(&id).await?; // shares the per-user download guardrail
        let eligible = self.drums_eligible(&id).await;
        let catalog_id = req.into_inner().catalog_id;
        let data = self
            .module
            .rating_preview_bytes(&id.user_id, &catalog_id, eligible)
            .await?;
        Ok(Response::new(GetRatingPreviewBytesResponse { data }))
    }

    async fn get_curator_rewards(
        &self,
        req: Request<GetCuratorRewardsRequest>,
    ) -> Result<Response<ProtoRewards>, Status> {
        // The signed-in curator's own standing (change: add-curation-rewards).
        let id = identity(&req)?;
        let rewards = self.rewards()?.get_rewards(&id.user_id).await?;
        // Name the pieces of the history as they are called today, under the visibility
        // rules of the catalogue read (change: extend-music-list-details). A title is a
        // decoration: failing to read it never costs the caller their points screen.
        let pieces: Vec<String> = rewards
            .recent
            .iter()
            .filter_map(|e| e.piece().map(str::to_string))
            .collect();
        let eligible = self.drums_eligible(&id).await;
        let staff = player_caller(&id).allow_unvalidated;
        let names = crate::seam::optional(
            "points history titles",
            self.module
                .piece_names(&id.user_id, &pieces, staff, eligible)
                .await,
        )
        .unwrap_or_default();
        Ok(Response::new(to_proto_rewards(rewards, &names)))
    }

    async fn get_achievements(
        &self,
        req: Request<GetAchievementsRequest>,
    ) -> Result<Response<GetAchievementsResponse>, Status> {
        // The caller's own grid across every family (change: add-achievement-
        // badges). Same auth handling as GetCuratorRewards: the identity comes
        // from the interceptor, and a request without one is UNAUTHENTICATED
        // before any read. Grant-on-read happens inside the module (design D2).
        let user_id = owner(&req)?;
        let standings = self.badges()?.achievements(&user_id).await?;
        Ok(Response::new(GetAchievementsResponse {
            badges: standings.into_iter().map(to_proto_badge).collect(),
        }))
    }

    async fn list_reward_shop(
        &self,
        req: Request<ListRewardShopRequest>,
    ) -> Result<Response<ListRewardShopResponse>, Status> {
        let user_id = owner(&req)?;
        let items = self.rewards()?.list_shop(&user_id).await?;
        Ok(Response::new(ListRewardShopResponse {
            items: items.into_iter().map(to_proto_shop_item).collect(),
        }))
    }

    async fn redeem_reward(
        &self,
        req: Request<RedeemRewardRequest>,
    ) -> Result<Response<RedeemRewardResponse>, Status> {
        let user_id = owner(&req)?;
        let key = req.into_inner().reward_key;
        let res = self.rewards()?.redeem(&user_id, &key).await?;
        Ok(Response::new(RedeemRewardResponse {
            owned: res.owned,
            new_balance: res.new_balance,
        }))
    }

    async fn get_curator_reliability(
        &self,
        req: Request<GetCuratorReliabilityRequest>,
    ) -> Result<Response<CuratorReliability>, Status> {
        // Read-only per-user reliability indicator (design D7): MODERATOR/ADMIN only,
        // informs manual promotion — never auto-promotes. A non-moderator/admin caller
        // is refused before any read.
        let id = identity(&req)?;
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &id,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let user_id = req.into_inner().user_id;
        let m = self.rewards()?.metrics(&user_id).await?;
        Ok(Response::new(to_proto_reliability(m)))
    }

    async fn get_catalog_score(
        &self,
        req: Request<GetCatalogScoreRequest>,
    ) -> Result<Response<ProtoCatalogHit>, Status> {
        // Same gate as fetch-bytes: a moderator/admin resolves any status; a normal
        // caller only `accepted` (non-`accepted` id → not-found). Lets a detail view
        // load by id without depending on a prior list.
        let id = identity(&req)?;
        self.guard_enumeration(&id).await?; // per-user browse cap (scrape guard)
        // Scope-matched: a moderator of another product must not resolve a music
        // score in a non-`accepted` status (change: harden-module-boundaries, group 3).
        let privileged = cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &id,
            cymbra_platform::MUSIC_SCOPE,
        )
        .is_ok();
        let eligible = self.drums_eligible(&id).await;
        let catalog_id = req.into_inner().catalog_id;
        let hit = self
            .module
            .get_catalog_hit(&catalog_id, privileged, eligible)
            .await?;
        let mut hits = vec![hit];
        if privileged {
            self.module.attach_review_attribution(&mut hits).await;
        } else {
            self.module
                .attach_public_credit(&mut hits, today_utc())
                .await;
        }
        Ok(Response::new(to_hit(hits.pop().expect("one hit"))))
    }

    async fn set_moderation_status(
        &self,
        req: Request<SetModerationStatusRequest>,
    ) -> Result<Response<SetModerationStatusResponse>, Status> {
        // Evaluate action (change: add-moderation-back-office): moderator/admin only.
        // The reviewer id is the authenticated caller — never the body — and is
        // stamped as `reviewed_by` alongside the status.
        let id = identity(&req)?;
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &id,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let r = req.into_inner();
        self.module
            .set_moderation_status(&id.user_id, &r.score_id, &r.status, r.reason.as_deref())
            .await?;
        Ok(Response::new(SetModerationStatusResponse {}))
    }

    async fn update_catalog_score(
        &self,
        req: Request<UpdateCatalogScoreRequest>,
    ) -> Result<Response<UpdateCatalogScoreResponse>, Status> {
        // Curatorial metadata edit (change: add-catalog-metadata-editing): moderator/
        // admin only. The editor is the authenticated caller, never the body; only the
        // descriptive fields are editable (the request shape can't carry derived facts).
        let id = identity(&req)?;
        cymbra_platform::guard::require_moderator_or_admin_in_scope(
            &id,
            cymbra_platform::MUSIC_SCOPE,
        )?;
        let r = req.into_inner();
        let changes = MetadataChanges {
            title: r.title,
            composer: r.composer,
            arranger: r.arranger,
            level: r.level,
            names: r
                .localized_names
                .into_iter()
                .map(|n| LocalizedName {
                    lang: n.lang,
                    title: n.title,
                    composer: n.composer,
                })
                .collect(),
        };
        self.module
            .update_catalog_score(&id.user_id, &r.score_id, changes)
            .await?;
        Ok(Response::new(UpdateCatalogScoreResponse {}))
    }

    async fn set_catalog_score_included(
        &self,
        req: Request<SetCatalogScoreIncludedRequest>,
    ) -> Result<Response<SetCatalogScoreIncludedResponse>, Status> {
        // Admin only (change: include-catalogue-scores-in-music): a moderator can reject
        // a score, not lift the protection that forbids it.
        let id = identity(&req)?;
        cymbra_platform::guard::require_admin_in_scope(&id, cymbra_platform::MUSIC_SCOPE)?;
        let r = req.into_inner();
        self.module
            .set_included(&id.user_id, &r.score_id, r.included, r.reason.as_deref())
            .await?;
        Ok(Response::new(SetCatalogScoreIncludedResponse {}))
    }

    async fn report_content(
        &self,
        req: Request<ReportContentRequest>,
    ) -> Result<Response<ReportContentResponse>, Status> {
        // Any signed-in user may report (change: add-content-reporting) — Google
        // Play's UGC policy wants the mechanism reachable, not gated. The reporter
        // is the authenticated caller, never the body; the module validates the
        // vocabulary and de-duplicates an open report.
        let user_id = owner(&req)?;
        let r = req.into_inner();
        let (report_id, created) = self
            .module
            .report_content(
                &user_id,
                &r.target_kind,
                &r.target_id,
                &r.reason,
                r.note.as_deref(),
            )
            .await?;
        Ok(Response::new(ReportContentResponse { report_id, created }))
    }

    async fn submit_score_rating(
        &self,
        req: Request<SubmitScoreRatingRequest>,
    ) -> Result<Response<SubmitScoreRatingResponse>, Status> {
        // Any signed-in user may rate (change: add-app-score-rating). The rater is
        // the authenticated caller — never the body. The module validates the
        // verdict/stars and rejects a non-`accepted`/unknown target.
        let user_id = owner(&req)?;
        let eligible = self.drums_eligible(&identity(&req)?).await;
        let r = req.into_inner();
        let (agg, points) = self
            .module
            .submit_rating(&user_id, &r.catalog_id, &r.verdict, r.stars, eligible)
            .await?;
        Ok(Response::new(SubmitScoreRatingResponse {
            rating_avg: agg.avg_effective,
            rating_count: agg.count.clamp(0, i32::MAX as i64) as i32,
            dislike_count: agg.dislike.clamp(0, i32::MAX as i64) as i32,
            like_count: agg.like.clamp(0, i32::MAX as i64) as i32,
            love_count: agg.love.clamp(0, i32::MAX as i64) as i32,
            points_awarded: points.clamp(0, i32::MAX as i64) as i32,
        }))
    }

    async fn get_my_score_rating(
        &self,
        req: Request<GetMyScoreRatingRequest>,
    ) -> Result<Response<GetMyScoreRatingResponse>, Status> {
        // The caller's OWN rating (change: add-post-play-rating-prompt) — the
        // identity comes from the interceptor, never the body, so this can only ever
        // read the caller's row. The module answers `None` for an unknown/`rejected`
        // id, which serialises identically to "not rated" (no existence oracle).
        let user_id = owner(&req)?;
        let r = req.into_inner();
        let found = self.module.my_score_rating(&user_id, &r.catalog_id).await?;
        Ok(Response::new(GetMyScoreRatingResponse {
            rated: found.is_some(),
            verdict: found.map(|f| f.verdict.as_str().to_string()),
            stars: found.and_then(|f| f.stars).map(i32::from),
        }))
    }

    async fn list_rating_deck(
        &self,
        req: Request<ListRatingDeckRequest>,
    ) -> Result<Response<ListRatingDeckResponse>, Status> {
        // Authenticated-only; the un-rated exclusion is per caller (change:
        // improve-rating-deck-sourcing).
        let id = identity(&req)?;
        self.guard_enumeration(&id).await?; // per-user browse cap (scrape guard)
        let eligible = self.drums_eligible(&id).await;
        let user_id = id.user_id;
        let r = req.into_inner();
        let offset = r.offset;
        // The rater's chosen family narrows the deal; eligibility still bounds
        // it, so asking for percussion without the feature deals nothing rather
        // than answering differently (change: add-drums-access).
        let want = r.instrument.as_deref().map(crate::repo::Instrument::parse);
        let mut hits = self
            .module
            .list_rating_deck(&user_id, r.limit as i64, r.offset as i64, eligible, want)
            .await?;
        // Deck is a normal-caller read: sanitise privileged proposer fields.
        self.module
            .attach_public_credit(&mut hits, today_utc())
            .await;
        let next_offset = offset.max(0) + hits.len() as i32;
        Ok(Response::new(ListRatingDeckResponse {
            hits: hits.into_iter().map(to_hit).collect(),
            next_offset,
        }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use cymbra_storage::{FakeStore, ObjectStorage};

    use crate::catalog_search::{FakeCatalogRow, FakeCatalogSearchRepo};
    use crate::score_rating::FakeScoreRatingRepo;
    use crate::user_library::FakeUserLibraryRepo;
    use crate::user_scores::FakeUserScoreRepo;

    const DEBUSSY: &str = "11111111-1111-7111-8111-111111111111";
    const SATIE: &str = "22222222-2222-7222-8222-222222222222";
    const PENDING: &str = "44444444-4444-7444-8444-444444444444";
    const REJECTED: &str = "55555555-5555-7555-8555-555555555555";

    /// A `ScoreGrpc` over a seeded catalog + an object store holding the catalog
    /// scores' bytes, so byte fetches resolve. The catalog carries two `accepted`
    /// scores, one `pending` score, and one `rejected` score (change:
    /// add-score-moderation-gating / rate-pending-scores), so the moderation gate and
    /// the rating/preview paths can be exercised at the handler layer.
    async fn grpc() -> ScoreGrpc {
        ScoreGrpc::new(Arc::new(catalogue_module().await))
    }

    async fn catalogue_module() -> ScoreModule {
        let store = Arc::new(FakeStore::default());
        for id in [DEBUSSY, SATIE, PENDING, REJECTED] {
            store
                .put(&format!("safe/pdmx/{id}.mxl"), b"<score/>".to_vec())
                .await
                .unwrap();
        }
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY, "Clair de Lune", "Claude Debussy", Some("advanced"))
                .piano(),
            FakeCatalogRow::new(SATIE, "Gymnopédie", "Erik Satie", Some("beginner")).piano(),
            FakeCatalogRow::new(PENDING, "Pending Piece", "Anon", Some("beginner"))
                .with_source("mutopia")
                .with_moderation_status("pending"),
            FakeCatalogRow::new(REJECTED, "Rejected Piece", "Anon", Some("beginner"))
                .with_moderation_status("rejected"),
        ]));
        ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store,
            5,
            7,
            8 * 1024 * 1024,
        )
    }

    /// Like [`grpc`] but with the per-user access limiter enabled at tiny thresholds
    /// (download floor 2, burst 3, enum 2) so the guardrail trips quickly in tests
    /// (change: add-catalog-access-limits).
    async fn grpc_limited() -> ScoreGrpc {
        use crate::catalog_limits::CatalogAccessLimiter;
        use cymbra_platform::cache::FakeCache;
        use cymbra_platform::config::CatalogLimitsConfig;
        let cfg = CatalogLimitsConfig {
            enabled: true,
            download_burst_max: 3,
            download_burst_window: std::time::Duration::from_secs(60),
            volume_window: std::time::Duration::from_secs(24 * 3600),
            volume_base_floor: 2,
            volume_per_engagement: 2,
            volume_hard_ceiling: 20,
            enum_max: 2,
            enum_window: std::time::Duration::from_secs(60),
        };
        let limiter = Arc::new(CatalogAccessLimiter::new(
            Arc::new(FakeCache::default()),
            Arc::new(crate::play::FakePlayRepo::default()),
            Arc::new(crate::score_rating::FakeScoreRatingRepo::default()),
            cfg,
        ));
        grpc().await.with_limiter(limiter)
    }

    /// A test SoundFont catalog entry (accepted / publicly visible by default).
    fn font(id: &str, attr: Option<&str>) -> crate::soundfont::FontEntry {
        font_status(id, attr, "accepted")
    }

    /// A test SoundFont catalog entry with an explicit moderation status.
    fn font_status(id: &str, attr: Option<&str>, status: &str) -> crate::soundfont::FontEntry {
        crate::soundfont::FontEntry {
            id: id.into(),
            label: format!("{id} label"),
            object_key: format!("{id}.sf2"),
            instrument: "piano".into(),
            license: "CC0-1.0".into(),
            attribution: attr.map(Into::into),
            size_bytes: None,
            moderation_status: status.into(),
            reviewed_by: None,
            reviewed_at: None,
            uploaded_by: None,
            content_sha256: Some(crate::soundfont::sha256_hex(id.as_bytes())),
            point_cost: 0,
            redeemable: true,
            review_reason: None,
            resubmission_note: None,
            model: None,
        }
    }

    #[tokio::test]
    async fn list_soundfonts_returns_the_catalog_for_an_authed_caller() {
        use crate::soundfont::FakeSoundFontRepo;
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::with(vec![
                font("upright-piano-kw", None),
                font("ydp-grand", Some("Roberto / Zenph Studios")),
            ])));
        let resp = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.soundfonts.len(), 2);
        let ydp = resp
            .soundfonts
            .iter()
            .find(|f| f.id == "ydp-grand")
            .unwrap();
        assert_eq!(ydp.attribution, "Roberto / Zenph Studios");
        assert_eq!(ydp.instrument, "piano");
        // A missing attribution maps to an empty string on the wire.
        let up = resp
            .soundfonts
            .iter()
            .find(|f| f.id == "upright-piano-kw")
            .unwrap();
        assert_eq!(up.attribution, "");
        assert_eq!(up.instrument, "piano");
    }

    #[tokio::test]
    async fn list_soundfonts_requires_auth() {
        use crate::soundfont::FakeSoundFontRepo;
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::default()));
        let err = svc
            .list_sound_fonts(Request::new(ListSoundFontsRequest {}))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
    }

    #[tokio::test]
    async fn list_soundfonts_unavailable_without_a_repo() {
        let svc = grpc().await; // no catalog wired
        let err = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unavailable);
    }

    /// A ScoreGrpc with the SoundFont catalog + a store seeded with the font object.
    async fn grpc_soundfont_admin() -> (
        ScoreGrpc,
        std::sync::Arc<crate::soundfont::FakeSoundFontRepo>,
        std::sync::Arc<FakeStore>,
    ) {
        use crate::soundfont::FakeSoundFontRepo;
        let repo = Arc::new(FakeSoundFontRepo::with(vec![font(
            "ydp-grand",
            Some("Roberto"),
        )]));
        let store = Arc::new(FakeStore::default());
        store.put("ydp-grand.sf2", b"SF2".to_vec()).await.unwrap();
        let svc = grpc()
            .await
            .with_soundfonts(repo.clone())
            .with_soundfont_store(store.clone());
        (svc, repo, store)
    }

    #[tokio::test]
    async fn admin_soundfont_ops_require_moderator_or_admin() {
        let (svc, _repo, _store) = grpc_soundfont_admin().await;
        // A plain user (no moderator/admin) is refused on every admin op.
        let list = svc
            .admin_list_sound_fonts(authed(AdminListSoundFontsRequest::default(), "u"))
            .await
            .unwrap_err();
        assert_eq!(list.code(), tonic::Code::PermissionDenied);
        let upd = svc
            .update_sound_font(authed(
                UpdateSoundFontRequest {
                    id: "ydp-grand".into(),
                    label: "x".into(),
                    license: "x".into(),
                    attribution: String::new(),
                    model: None,
                },
                "u",
            ))
            .await
            .unwrap_err();
        assert_eq!(upd.code(), tonic::Code::PermissionDenied);
        let del = svc
            .delete_sound_font(authed(
                DeleteSoundFontRequest {
                    id: "ydp-grand".into(),
                },
                "u",
            ))
            .await
            .unwrap_err();
        assert_eq!(del.code(), tonic::Code::PermissionDenied);
    }

    #[tokio::test]
    async fn admin_list_reports_has_object_and_has_preview() {
        let (svc, _repo, store) = grpc_soundfont_admin().await;
        let req = || {
            authed_admin(
                AdminListSoundFontsRequest {
                    limit: 50,
                    offset: 0,
                    moderation_status: String::new(),
                },
                "admin-1",
            )
        };
        // The font object is present; no preview clip has been rendered yet.
        let listed = svc
            .admin_list_sound_fonts(req())
            .await
            .unwrap()
            .into_inner();
        let row = listed
            .soundfonts
            .iter()
            .find(|f| f.id == "ydp-grand")
            .unwrap();
        assert!(row.has_object);
        assert!(!row.has_preview);
        // Pricing (change: add-soundfont-reward-pricing) rides the same privileged row,
        // so the back office renders the current price without a second call.
        assert_eq!(row.point_cost, 0);
        assert!(row.redeemable);

        // Once the preview object exists, has_preview flips true (drives the BO's
        // play / "Generate sample" control).
        store
            .put("ydp-grand.preview.wav", b"RIFF....WAVE".to_vec())
            .await
            .unwrap();
        let listed = svc
            .admin_list_sound_fonts(req())
            .await
            .unwrap()
            .into_inner();
        let row = listed
            .soundfonts
            .iter()
            .find(|f| f.id == "ydp-grand")
            .unwrap();
        assert!(row.has_preview);
    }

    #[tokio::test]
    async fn list_sound_fonts_reports_has_preview() {
        let (svc, _repo, store) = grpc_soundfont_admin().await;
        // No preview clip yet.
        let listed = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        let row = listed
            .soundfonts
            .iter()
            .find(|f| f.id == "ydp-grand")
            .unwrap();
        assert!(!row.has_preview);

        // Once the preview object exists, the public listing reports it (drives the
        // app's up-front greying of a locked font's play control).
        store
            .put("ydp-grand.preview.wav", b"RIFF....WAVE".to_vec())
            .await
            .unwrap();
        let listed = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        let row = listed
            .soundfonts
            .iter()
            .find(|f| f.id == "ydp-grand")
            .unwrap();
        assert!(row.has_preview);
    }

    /// What a sound is reaches both listings, belongs to its instrument, and survives an
    /// edit from a back office that does not know the field.
    #[tokio::test]
    async fn admin_chooses_what_a_sound_is() {
        let (svc, repo, _store) = grpc_soundfont_admin().await;
        let edit = |model: Option<&str>| {
            svc.update_sound_font(authed_admin(
                UpdateSoundFontRequest {
                    id: "ydp-grand".into(),
                    label: "YDP Grand".into(),
                    license: "CC-BY 3.0".into(),
                    attribution: String::new(),
                    model: model.map(str::to_string),
                },
                "admin-1",
            ))
        };
        edit(Some("grand")).await.unwrap();
        edit(None).await.unwrap();
        let listed = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(listed.soundfonts[0].model, "grand");
        let admin = svc
            .admin_list_sound_fonts(authed_admin(
                AdminListSoundFontsRequest::default(),
                "admin-1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(admin.soundfonts[0].model, "grand");

        // A kit is not a piano: refused, and nothing is written.
        let err = edit(Some("jazz")).await.unwrap_err();
        assert_eq!(err.code(), tonic::Code::InvalidArgument);
        let kept = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(kept.model.as_deref(), Some("grand"));

        edit(Some("")).await.unwrap();
        let cleared = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(cleared.model, None);
    }

    #[tokio::test]
    async fn admin_updates_metadata() {
        let (svc, repo, _store) = grpc_soundfont_admin().await;
        svc.update_sound_font(authed_admin(
            UpdateSoundFontRequest {
                id: "ydp-grand".into(),
                label: "YDP Grand (edited)".into(),
                license: "CC-BY 3.0".into(),
                attribution: "Roberto / Zenph".into(),
                model: None,
            },
            "admin-1",
        ))
        .await
        .unwrap();
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.label, "YDP Grand (edited)");
        assert_eq!(e.attribution.as_deref(), Some("Roberto / Zenph"));
        // Instrument is immutable across a metadata edit.
        assert_eq!(e.instrument, "piano");

        // An unknown id is not-found.
        let err = svc
            .update_sound_font(authed_admin(
                UpdateSoundFontRequest {
                    id: "nope".into(),
                    label: "x".into(),
                    license: "x".into(),
                    attribution: String::new(),
                    model: None,
                },
                "admin-1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
    }

    /// Pricing (change: add-soundfont-reward-pricing) writes the two economy fields and
    /// nothing else, and reverts a costed font to free.
    #[tokio::test]
    async fn admin_prices_a_font_and_reverts_it_to_free() {
        let (svc, repo, _store) = grpc_soundfont_admin().await;
        let before = repo.lookup("ydp-grand").await.unwrap().unwrap();

        svc.set_sound_font_pricing(authed_admin(
            SetSoundFontPricingRequest {
                id: "ydp-grand".into(),
                point_cost: 250,
                redeemable: true,
            },
            "admin-1",
        ))
        .await
        .unwrap();
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.point_cost, 250);
        assert!(e.redeemable);
        // The metadata, moderation state and content digest are untouched.
        assert_eq!(
            crate::soundfont::FontEntry {
                point_cost: before.point_cost,
                redeemable: before.redeemable,
                ..e
            },
            before
        );

        // "Coming later": listed in the shop but not redeemable, still costed.
        svc.set_sound_font_pricing(authed_admin(
            SetSoundFontPricingRequest {
                id: "ydp-grand".into(),
                point_cost: 250,
                redeemable: false,
            },
            "admin-1",
        ))
        .await
        .unwrap();
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.point_cost, 250);
        assert!(!e.redeemable);

        // Back to free.
        svc.set_sound_font_pricing(authed_admin(
            SetSoundFontPricingRequest {
                id: "ydp-grand".into(),
                point_cost: 0,
                redeemable: true,
            },
            "admin-1",
        ))
        .await
        .unwrap();
        assert_eq!(repo.lookup("ydp-grand").await.unwrap().unwrap(), before);
    }

    /// Pricing is admin-only — strictly stronger than the moderator-or-admin gate the
    /// metadata edit uses — and a refused call never writes.
    #[tokio::test]
    async fn pricing_is_refused_for_a_moderator_a_negative_cost_and_an_unknown_font() {
        let (svc, repo, _store) = grpc_soundfont_admin().await;
        let priced = |id: &str, cost: i32| SetSoundFontPricingRequest {
            id: id.into(),
            point_cost: cost,
            redeemable: true,
        };

        // A moderator may edit this font's metadata but may not price it.
        let err = svc
            .set_sound_font_pricing(authed_moderator(priced("ydp-grand", 250), "mod-1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        let err = svc
            .set_sound_font_pricing(authed(priced("ydp-grand", 250), "u"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);

        // A negative cost is invalid.
        let err = svc
            .set_sound_font_pricing(authed_admin(priced("ydp-grand", -1), "admin-1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::InvalidArgument);

        // An unknown id is not-found.
        let err = svc
            .set_sound_font_pricing(authed_admin(priced("nope", 250), "admin-1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);

        // None of the refusals wrote a price.
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.point_cost, 0);
        assert!(e.redeemable);
    }

    #[tokio::test]
    async fn admin_delete_removes_row_and_object() {
        let (svc, repo, store) = grpc_soundfont_admin().await;
        svc.delete_sound_font(authed_admin(
            DeleteSoundFontRequest {
                id: "ydp-grand".into(),
            },
            "admin-1",
        ))
        .await
        .unwrap();
        assert!(repo.list().await.unwrap().is_empty());
        // The stored object is gone too.
        assert!(store.size("ydp-grand.sf2").await.is_err());

        // Deleting an unknown id is not-found.
        let err = svc
            .delete_sound_font(authed_admin(
                DeleteSoundFontRequest {
                    id: "ydp-grand".into(),
                },
                "admin-1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
    }

    #[tokio::test]
    async fn admin_list_paginates_and_filters_by_status() {
        use crate::soundfont::FakeSoundFontRepo;
        // 3 accepted + 2 pending; label order a..e for deterministic paging.
        let repo = Arc::new(FakeSoundFontRepo::with(vec![
            font_status("a", None, "accepted"),
            font_status("b", None, "pending"),
            font_status("c", None, "accepted"),
            font_status("d", None, "pending"),
            font_status("e", None, "accepted"),
        ]));
        let svc = grpc().await.with_soundfonts(repo);

        // Page 1 of all: limit 2, offset 0 → 2 rows, total 5, next_offset 2.
        let p1 = svc
            .admin_list_sound_fonts(authed_admin(
                AdminListSoundFontsRequest {
                    limit: 2,
                    offset: 0,
                    moderation_status: String::new(),
                },
                "admin-1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(p1.total, 5);
        assert_eq!(p1.next_offset, 2);
        assert_eq!(
            p1.soundfonts
                .iter()
                .map(|f| f.id.clone())
                .collect::<Vec<_>>(),
            ["a", "b"]
        );
        // KPI counts are catalog-wide, independent of the filter/page.
        assert_eq!(p1.total_count, 5);
        assert_eq!(p1.accepted_count, 3);
        assert_eq!(p1.pending_count, 2);
        assert_eq!(p1.rejected_count, 0);

        // Filter to pending: total 2 regardless of paging.
        let pending = svc
            .admin_list_sound_fonts(authed_admin(
                AdminListSoundFontsRequest {
                    limit: 50,
                    offset: 0,
                    moderation_status: "pending".into(),
                },
                "admin-1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(pending.total, 2);
        assert_eq!(
            pending
                .soundfonts
                .iter()
                .map(|f| f.id.clone())
                .collect::<Vec<_>>(),
            ["b", "d"]
        );
    }

    #[tokio::test]
    async fn list_soundfonts_hides_unvalidated() {
        use crate::soundfont::FakeSoundFontRepo;
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::with(vec![
                font_status("accepted-one", None, "accepted"),
                font_status("pending-one", None, "pending"),
                font_status("rejected-one", None, "rejected"),
            ])));
        let resp = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        // Only the accepted font is offered publicly.
        assert_eq!(resp.soundfonts.len(), 1);
        assert_eq!(resp.soundfonts[0].id, "accepted-one");
    }

    #[tokio::test]
    async fn set_soundfont_moderation_status_gates_and_transitions() {
        use crate::soundfont::FakeSoundFontRepo;
        let repo = Arc::new(FakeSoundFontRepo::with(vec![font_status(
            "ydp-grand",
            None,
            "pending",
        )]));
        // Accepting requires the font's preview object to exist (change:
        // add-soundfont-entitlement-previews) — seed it so the accept transition passes.
        let store = Arc::new(FakeStore::default());
        store
            .put("ydp-grand.preview.wav", b"RIFF....WAVE".to_vec())
            .await
            .unwrap();
        let svc = grpc()
            .await
            .with_soundfonts(repo.clone())
            .with_soundfont_store(store.clone());

        // A plain user is refused.
        let denied = svc
            .set_sound_font_moderation_status(authed(
                SetSoundFontModerationStatusRequest {
                    id: "ydp-grand".into(),
                    status: "accepted".into(),
                    reason: None,
                },
                "u",
            ))
            .await
            .unwrap_err();
        assert_eq!(denied.code(), tonic::Code::PermissionDenied);

        // An invalid status value is rejected.
        let bad = svc
            .set_sound_font_moderation_status(authed_moderator(
                SetSoundFontModerationStatusRequest {
                    id: "ydp-grand".into(),
                    status: "banana".into(),
                    reason: None,
                },
                "mod-1",
            ))
            .await
            .unwrap_err();
        assert_eq!(bad.code(), tonic::Code::InvalidArgument);

        // A moderator accepts it → it becomes publicly visible, stamped with the reviewer.
        // The reviewer id is a UUID (as the real AuthIdentity.user_id is).
        let mod_uuid = "11111111-1111-1111-1111-111111111111";
        svc.set_sound_font_moderation_status(authed_moderator(
            SetSoundFontModerationStatusRequest {
                id: "ydp-grand".into(),
                status: "accepted".into(),
                reason: None,
            },
            mod_uuid,
        ))
        .await
        .unwrap();
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.moderation_status, "accepted");
        assert_eq!(e.reviewed_by.as_deref(), Some(mod_uuid));
        assert_eq!(repo.list_accepted().await.unwrap().len(), 1);

        // An unknown id is not-found.
        let missing = svc
            .set_sound_font_moderation_status(authed_moderator(
                SetSoundFontModerationStatusRequest {
                    id: "nope".into(),
                    status: "accepted".into(),
                    reason: None,
                },
                mod_uuid,
            ))
            .await
            .unwrap_err();
        assert_eq!(missing.code(), tonic::Code::NotFound);
    }

    #[tokio::test]
    async fn accepting_a_soundfont_requires_a_preview_sample() {
        use crate::soundfont::FakeSoundFontRepo;
        let repo = Arc::new(FakeSoundFontRepo::with(vec![font_status(
            "no-preview",
            None,
            "pending",
        )]));
        // A store WITHOUT the font's preview object.
        let store = Arc::new(FakeStore::default());
        let svc = grpc()
            .await
            .with_soundfonts(repo.clone())
            .with_soundfont_store(store.clone());
        let mod_uuid = "11111111-1111-1111-1111-111111111111";

        // Accepting is refused while no preview exists — and the status is unchanged.
        let refused = svc
            .set_sound_font_moderation_status(authed_moderator(
                SetSoundFontModerationStatusRequest {
                    id: "no-preview".into(),
                    status: "accepted".into(),
                    reason: None,
                },
                mod_uuid,
            ))
            .await
            .unwrap_err();
        assert_eq!(refused.code(), tonic::Code::FailedPrecondition);
        assert_eq!(
            repo.lookup("no-preview")
                .await
                .unwrap()
                .unwrap()
                .moderation_status,
            "pending"
        );

        // Rejecting needs no preview — it still works.
        svc.set_sound_font_moderation_status(authed_moderator(
            SetSoundFontModerationStatusRequest {
                id: "no-preview".into(),
                status: "rejected".into(),
                reason: None,
            },
            mod_uuid,
        ))
        .await
        .unwrap();
        assert_eq!(
            repo.lookup("no-preview")
                .await
                .unwrap()
                .unwrap()
                .moderation_status,
            "rejected"
        );

        // Once the preview exists, acceptance goes through.
        store
            .put("no-preview.preview.wav", b"RIFF....WAVE".to_vec())
            .await
            .unwrap();
        svc.set_sound_font_moderation_status(authed_moderator(
            SetSoundFontModerationStatusRequest {
                id: "no-preview".into(),
                status: "accepted".into(),
                reason: None,
            },
            mod_uuid,
        ))
        .await
        .unwrap();
        assert_eq!(
            repo.lookup("no-preview")
                .await
                .unwrap()
                .unwrap()
                .moderation_status,
            "accepted"
        );
    }

    // --- Uploader attribution (change: add-soundfont-uploader-attribution) ---

    /// The uploader id used by the attribution tests (a UUID, as real ids are).
    const UPLOADER: &str = "33333333-3333-7333-8333-333333333333";

    #[tokio::test]
    async fn admin_list_resolves_uploader_pseudo_and_resubmission_note() {
        use crate::soundfont::FakeSoundFontRepo;
        use cymbra_user_port::{Account, MockUserPort};
        // A user-contributed (reopened) font and a seeded font with no uploader.
        let mut proposed = font_status("proposed-font", None, "pending");
        proposed.uploaded_by = Some(UPLOADER.into());
        proposed.resubmission_note = Some("fixed the licence".into());
        let mut user = MockUserPort::new();
        user.expect_get_account().returning(|uid| {
            Ok(Account {
                user_id: uid.to_string(),
                display_name: Some("Alice".into()),
                preferences: "{}".into(),
                version: 1,
                updated_at: 0,
                handle: Some("alice".into()),
                locale: None,
            })
        });
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::with(vec![
                proposed,
                font("upright-piano-kw", None),
            ])))
            .with_user_port(Arc::new(user));
        let resp = svc
            .admin_list_sound_fonts(authed_moderator(
                AdminListSoundFontsRequest::default(),
                "mod-1",
            ))
            .await
            .unwrap()
            .into_inner();
        let p = resp
            .soundfonts
            .iter()
            .find(|f| f.id == "proposed-font")
            .unwrap();
        // The pseudo is resolved unconditionally (privileged audit surface) and the
        // resubmission justification rides along for re-review.
        assert_eq!(p.uploader_display_name, "alice");
        assert_eq!(p.resubmission_note, "fixed the licence");
        // A seeded font carries neither an uploader id nor a pseudo.
        let s = resp
            .soundfonts
            .iter()
            .find(|f| f.id == "upright-piano-kw")
            .unwrap();
        assert_eq!(s.uploaded_by, "");
        assert_eq!(s.uploader_display_name, "");
        assert_eq!(s.resubmission_note, "");
    }

    #[tokio::test]
    async fn public_listing_credits_only_a_public_uploader() {
        use crate::soundfont::FakeSoundFontRepo;
        use cymbra_user_port::{MockUserPort, PlayerProfile, Visibility};
        const PRIVATE_UPLOADER: &str = "66666666-6666-7666-8666-666666666666";
        let mut credited = font("credited", Some("Sample Author"));
        credited.uploaded_by = Some(UPLOADER.into());
        let mut uncredited = font("uncredited", None);
        uncredited.uploaded_by = Some(PRIVATE_UPLOADER.into());
        // The directory returns ONLY the public, age-eligible uploader (fail-closed):
        // the private one is simply absent from the batch result.
        let mut user = MockUserPort::new();
        user.expect_listable_profiles().returning(|ids, _| {
            assert!(ids.contains(&UPLOADER.to_string()));
            Ok(vec![PlayerProfile {
                user_id: UPLOADER.to_string(),
                handle: Some("alice".into()),
                display_name: Some("Alice".into()),
                visibility: Visibility::Public,
            }])
        });
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::with(vec![
                credited,
                uncredited,
                font("upright-piano-kw", Some("K. W.")),
            ])))
            .with_user_port(Arc::new(user));
        let resp = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        let by_id = |id: &str| resp.soundfonts.iter().find(|f| f.id == id).unwrap();
        // Public uploader → credit, alongside (not replacing) the licence attribution.
        assert_eq!(by_id("credited").contributor_credit, "alice");
        assert_eq!(by_id("credited").attribution, "Sample Author");
        // Private/absent uploader and seeded font → no credit; licence attribution stays.
        assert_eq!(by_id("uncredited").contributor_credit, "");
        assert_eq!(by_id("upright-piano-kw").contributor_credit, "");
        assert_eq!(by_id("upright-piano-kw").attribution, "K. W.");
    }

    #[tokio::test]
    async fn public_credit_degrades_to_absent_when_the_directory_fails() {
        use crate::soundfont::FakeSoundFontRepo;
        use cymbra_user_port::MockUserPort;
        let mut credited = font("credited", None);
        credited.uploaded_by = Some(UPLOADER.into());
        let mut user = MockUserPort::new();
        user.expect_listable_profiles()
            .returning(|_, _| Err(cymbra_platform::AppError::Internal(anyhow::anyhow!("down"))));
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::with(vec![credited])))
            .with_user_port(Arc::new(user));
        let resp = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        // The listing still serves; the credit is simply omitted (fail-closed).
        assert_eq!(resp.soundfonts.len(), 1);
        assert_eq!(resp.soundfonts[0].contributor_credit, "");
    }

    /// The other half of the pair: a private profile produces the SAME omission, and
    /// must stay silent. Two causes, one visible answer — which is exactly why the
    /// seam used to discard both with `.ok()` and nothing recorded the difference
    /// (change: harden-module-boundaries, group 10). `crate::seam` classifies them;
    /// this asserts the classification did not change what the caller sees.
    #[tokio::test]
    async fn public_credit_is_absent_for_a_private_profile_too() {
        use crate::soundfont::FakeSoundFontRepo;
        use cymbra_user_port::MockUserPort;
        let mut credited = font("credited", None);
        credited.uploaded_by = Some(UPLOADER.into());
        let mut user = MockUserPort::new();
        user.expect_listable_profiles()
            .returning(|_, _| Err(cymbra_platform::AppError::NotFound("profile".into())));
        let svc = grpc()
            .await
            .with_soundfonts(Arc::new(FakeSoundFontRepo::with(vec![credited])))
            .with_user_port(Arc::new(user));
        let resp = svc
            .list_sound_fonts(authed(ListSoundFontsRequest {}, "u"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.soundfonts.len(), 1);
        assert_eq!(resp.soundfonts[0].contributor_credit, "");
        // …and the classifier says this one is not worth reporting.
        assert!(crate::seam::is_domain_outcome(
            &cymbra_platform::AppError::NotFound("profile".into())
        ));
    }

    #[tokio::test]
    async fn rejecting_with_a_reason_stores_it_and_other_decisions_clear_it() {
        use crate::soundfont::FakeSoundFontRepo;
        let repo = Arc::new(FakeSoundFontRepo::with(vec![font_status(
            "ydp-grand",
            None,
            "pending",
        )]));
        let store = Arc::new(FakeStore::default());
        store
            .put("ydp-grand.preview.wav", b"RIFF....WAVE".to_vec())
            .await
            .unwrap();
        let svc = grpc()
            .await
            .with_soundfonts(repo.clone())
            .with_soundfont_store(store);
        let mod_uuid = "11111111-1111-1111-1111-111111111111";
        // Rejecting with a reason stores the trimmed motive.
        svc.set_sound_font_moderation_status(authed_moderator(
            SetSoundFontModerationStatusRequest {
                id: "ydp-grand".into(),
                status: "rejected".into(),
                reason: Some("  too noisy  ".into()),
            },
            mod_uuid,
        ))
        .await
        .unwrap();
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.review_reason.as_deref(), Some("too noisy"));
        // A non-`rejected` decision ignores any carried reason and clears the stale one.
        svc.set_sound_font_moderation_status(authed_moderator(
            SetSoundFontModerationStatusRequest {
                id: "ydp-grand".into(),
                status: "accepted".into(),
                reason: Some("ignored".into()),
            },
            mod_uuid,
        ))
        .await
        .unwrap();
        let e = repo.lookup("ydp-grand").await.unwrap().unwrap();
        assert_eq!(e.moderation_status, "accepted");
        assert!(e.review_reason.is_none());
    }

    #[tokio::test]
    async fn report_content_credits_the_caller_not_the_body() {
        // change: add-content-reporting — Play's UGC policy wants the mechanism
        // reachable by any signed-in user. The security property under test is
        // that the reporter is the authenticated identity, never a body field.
        let reports = Arc::new(crate::FakeContentReportRepo::default());
        let module = Arc::new(
            ScoreModule::new(
                Arc::new(FakeUserScoreRepo::default()),
                Arc::new(FakeCatalogSearchRepo::with(vec![])),
                Arc::new(FakeUserLibraryRepo::default()),
                Arc::new(FakeScoreRatingRepo::default()),
                Arc::new(FakeStore::default()),
                5,
                7,
                1024,
            )
            .with_reports(reports.clone()),
        );
        let svc = ScoreGrpc::new(module);

        let resp = svc
            .report_content(authed(
                ReportContentRequest {
                    target_kind: "catalog_score".into(),
                    target_id: DEBUSSY.into(),
                    reason: "copyright".into(),
                    note: Some("this is my arrangement".into()),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(resp.created);
        assert!(!resp.report_id.is_empty());
        let rows = reports.all();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].reporter_id.as_deref(), Some("u1"));

        // A second tap is acknowledged, not refused, and creates nothing.
        let again = svc
            .report_content(authed(
                ReportContentRequest {
                    target_kind: "catalog_score".into(),
                    target_id: DEBUSSY.into(),
                    reason: "copyright".into(),
                    note: None,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(again.report_id, resp.report_id);
        assert!(!again.created);
        assert_eq!(reports.all().len(), 1);
    }

    #[tokio::test]
    async fn report_content_needs_an_authenticated_caller() {
        let reports = Arc::new(crate::FakeContentReportRepo::default());
        let module = Arc::new(
            ScoreModule::new(
                Arc::new(FakeUserScoreRepo::default()),
                Arc::new(FakeCatalogSearchRepo::with(vec![])),
                Arc::new(FakeUserLibraryRepo::default()),
                Arc::new(FakeScoreRatingRepo::default()),
                Arc::new(FakeStore::default()),
                5,
                7,
                1024,
            )
            .with_reports(reports.clone()),
        );
        let err = ScoreGrpc::new(module)
            .report_content(Request::new(ReportContentRequest {
                target_kind: "catalog_score".into(),
                target_id: DEBUSSY.into(),
                reason: "other".into(),
                note: None,
            }))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        assert!(reports.all().is_empty());
    }

    /// Attach an authenticated identity to a request (as the interceptor would).
    fn authed<T>(msg: T, user_id: &str) -> Request<T> {
        authed_with(msg, user_id, &["user"])
    }

    /// Attach an authenticated identity carrying the `admin` role.
    fn authed_admin<T>(msg: T, user_id: &str) -> Request<T> {
        authed_with(msg, user_id, &["user", "admin"])
    }

    /// Attach an authenticated identity carrying the `moderator` role.
    fn authed_moderator<T>(msg: T, user_id: &str) -> Request<T> {
        authed_with(msg, user_id, &["user", "moderator"])
    }

    /// A music-audience token holding `roles` **in the music scope** — the shape
    /// `token::new_claims_scoped` actually issues, where the flat `roles` field is the
    /// union derived from `roles_by_scope`. It used to fill only the flat field, which
    /// made every gate in this file testable without ever exercising a scope.
    fn authed_with<T>(msg: T, user_id: &str, roles: &[&str]) -> Request<T> {
        let mut req = Request::new(msg);
        let scoped: Vec<String> = roles.iter().map(|r| (*r).to_string()).collect();
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: cymbra_platform::MUSIC_SCOPE.into(),
            roles: scoped.clone(),
            roles_by_scope: [(cymbra_platform::MUSIC_SCOPE.to_string(), scoped)]
                .into_iter()
                .collect(),
        });
        req
    }

    // --- achievements (change: add-achievement-badges) ---------------------

    /// A `ScoreGrpc` with the badge service wired over a `MockBadgeRepo` seeded
    /// with `counters` and no grants, so the handler is exercised end to end
    /// without a database.
    async fn grpc_with_badges(counters: crate::badges::RawBadgeCounters) -> ScoreGrpc {
        use crate::badges::MockBadgeRepo;
        use std::collections::HashMap;
        use std::sync::Mutex;

        let grants: Arc<Mutex<HashMap<String, i64>>> = Arc::new(Mutex::new(HashMap::new()));
        let mut repo = MockBadgeRepo::new();
        repo.expect_counters()
            .returning(move |_| Ok(counters.clone()));
        let read = grants.clone();
        repo.expect_granted_badges()
            .returning(move |_| Ok(read.lock().unwrap().clone()));
        let write = grants.clone();
        repo.expect_insert_grant().returning(move |_, key| {
            let mut g = write.lock().unwrap();
            if g.contains_key(key) {
                return Ok(false);
            }
            g.insert(key.to_string(), 1_700_000_000_000);
            Ok(true)
        });
        grpc()
            .await
            .with_badges(Arc::new(BadgesModule::new(Arc::new(repo))))
    }

    #[tokio::test]
    async fn get_achievements_projects_the_registry_with_localized_identity() {
        let g = grpc_with_badges(crate::badges::RawBadgeCounters {
            session_count: 12,
            courses_completed: 1,
            ..Default::default()
        })
        .await;
        let resp = g
            .get_achievements(authed(GetAchievementsRequest {}, DEBUSSY))
            .await
            .unwrap()
            .into_inner();
        // Every registry entry is on the wire, earned or not — the grid needs the
        // locked ones to render progress.
        assert_eq!(resp.badges.len(), crate::badges_core::REGISTRY.len());

        // A locked badge carries the raw standing, for a "12/25" indicator.
        let performer = resp.badges.iter().find(|b| b.key == "performer_1").unwrap();
        assert!(!performer.earned);
        assert_eq!(performer.value, 12);
        assert_eq!(performer.threshold, 25);
        assert!(performer.granted_at.is_none());
        assert_eq!(performer.family, "play");
        assert_eq!(performer.track, "performer");
        assert_eq!(performer.tier, 1);

        // An earned one was granted during the read and reports its moment.
        let student = resp.badges.iter().find(|b| b.key == "student_1").unwrap();
        assert!(student.earned);
        assert_eq!(student.granted_at, Some(1_700_000_000_000));
        assert_eq!(student.value, student.threshold);

        // Identity is server-provided, in every language, so no app release is
        // needed to add a badge.
        assert!(student.label_json.contains("\"fr\":\"Élève I\""));
        assert!(student.description_json.contains("\"en\":"));
        assert!(student.description_json.contains("\"it\":"));

        // A standalone badge reports no track and tier 0.
        let donor = resp.badges.iter().find(|b| b.key == "sound_donor").unwrap();
        assert!(donor.track.is_empty());
        assert_eq!(donor.tier, 0);
    }

    #[tokio::test]
    async fn get_achievements_requires_authentication() {
        let g = grpc_with_badges(crate::badges::RawBadgeCounters::default()).await;
        // No AuthIdentity in the extensions → refused before any read.
        let err = g
            .get_achievements(Request::new(GetAchievementsRequest {}))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
    }

    #[tokio::test]
    async fn get_achievements_is_unavailable_when_the_service_is_not_wired() {
        let g = grpc().await; // no .with_badges(...)
        let err = g
            .get_achievements(authed(GetAchievementsRequest {}, DEBUSSY))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unavailable);
    }

    fn search(query: &str, author: Option<&str>, level: Option<&str>) -> SearchCatalogRequest {
        SearchCatalogRequest {
            query: query.into(),
            author: author.map(Into::into),
            level: level.map(Into::into),
            limit: 50,
            offset: 0,
            ..Default::default()
        }
    }

    #[tokio::test]
    async fn unauthenticated_requests_are_rejected() {
        let g = grpc().await;
        // No AuthIdentity in the extensions → unauthenticated on every hub RPC.
        let err = g
            .search_catalog(Request::new(search("", None, None)))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        let err = g
            .save_catalog_score(Request::new(SaveCatalogScoreRequest {
                catalog_id: DEBUSSY.into(),
            }))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        let err = g
            .list_saved_catalog_scores(Request::new(ListSavedCatalogScoresRequest {}))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        let err = g
            .get_my_score_rating(Request::new(GetMyScoreRatingRequest {
                catalog_id: DEBUSSY.into(),
            }))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        // The offline-cache key op is authenticated too.
        let err = g
            .get_offline_cache_key(Request::new(GetOfflineCacheKeyRequest {}))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
    }

    #[tokio::test]
    async fn get_my_score_rating_reports_the_callers_own_rating() {
        // change: add-post-play-rating-prompt — the wire shape the player reads.
        let g = grpc().await;
        // Un-rated → `rated: false` with no verdict/stars.
        let resp = g
            .get_my_score_rating(authed(
                GetMyScoreRatingRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(!resp.rated);
        assert_eq!(resp.verdict, None);
        assert_eq!(resp.stars, None);
        // After rating, the caller reads their verdict + stars back…
        g.submit_score_rating(authed(
            SubmitScoreRatingRequest {
                catalog_id: DEBUSSY.into(),
                verdict: "love".into(),
                stars: Some(5),
            },
            "u1",
        ))
        .await
        .unwrap();
        let resp = g
            .get_my_score_rating(authed(
                GetMyScoreRatingRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(resp.rated);
        assert_eq!(resp.verdict.as_deref(), Some("love"));
        assert_eq!(resp.stars, Some(5));
        // …while another caller still reads "not rated" for the same score.
        let resp = g
            .get_my_score_rating(authed(
                GetMyScoreRatingRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u2",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(!resp.rated);
        // An unknown id is reported as un-rated, not as an error (no existence oracle).
        let resp = g
            .get_my_score_rating(authed(
                GetMyScoreRatingRequest {
                    catalog_id: "99999999-9999-7999-8999-999999999999".into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(!resp.rated);
    }

    #[tokio::test]
    async fn get_offline_cache_key_is_owner_scoped_and_stable() {
        let g = grpc().await;
        // First authenticated request mints a >= 32-byte secret…
        let a1 = g
            .get_offline_cache_key(authed(GetOfflineCacheKeyRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner()
            .secret;
        assert!(a1.len() >= 32);
        // …and repeats return exactly the same value (cross-device consistency).
        let a2 = g
            .get_offline_cache_key(authed(GetOfflineCacheKeyRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner()
            .secret;
        assert_eq!(a1, a2);
        // A different caller only ever receives their own (different) secret.
        let b = g
            .get_offline_cache_key(authed(GetOfflineCacheKeyRequest {}, "u2"))
            .await
            .unwrap()
            .into_inner()
            .secret;
        assert_ne!(a1, b);
    }

    #[tokio::test]
    async fn catalog_bytes_expose_etag_and_honour_conditional_fetch() {
        let g = grpc().await;
        let full = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: DEBUSSY.into(),
                    if_none_match: None,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(!full.unchanged);
        assert_eq!(full.data, b"<score/>");
        assert_eq!(full.etag, format!("etag-{DEBUSSY}"));
        // Echoing the ETag back → "unchanged", no bytes re-sent.
        let cond = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: DEBUSSY.into(),
                    if_none_match: Some(full.etag.clone()),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(cond.unchanged);
        assert!(cond.data.is_empty());
        assert_eq!(cond.etag, full.etag);
    }

    #[tokio::test]
    async fn access_limits_reject_download_and_enumeration_floods() {
        let g = grpc_limited().await;
        // Download floor is 2 (no plays) → the 3rd catalog-bytes fetch is rejected
        // with RESOURCE_EXHAUSTED (before any storage read).
        for _ in 0..2 {
            g.get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: DEBUSSY.into(),
                    if_none_match: None,
                },
                "u1",
            ))
            .await
            .expect("within download floor");
        }
        let err = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: DEBUSSY.into(),
                    if_none_match: None,
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::ResourceExhausted);

        // Rating-preview bytes share the same per-user download counter, so u1 is
        // already over budget on that path too.
        let err = g
            .get_rating_preview_bytes(authed(
                GetRatingPreviewBytesRequest {
                    catalog_id: PENDING.into(),
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::ResourceExhausted);

        // Enumeration cap is 2 → the 3rd search by a fresh user is throttled while
        // the page-size clamp is unaffected.
        for _ in 0..2 {
            g.search_catalog(authed(search("", None, None), "u2"))
                .await
                .expect("within enum cap");
        }
        let err = g
            .search_catalog(authed(search("", None, None), "u2"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::ResourceExhausted);
    }

    #[tokio::test]
    async fn search_composes_query_author_and_level() {
        let g = grpc().await;
        // Author + level filter narrows to the one advanced Debussy work.
        let resp = g
            .search_catalog(authed(search("", Some("Debussy"), Some("advanced")), "u1"))
            .await
            .unwrap()
            .into_inner();
        let ids: Vec<&str> = resp.hits.iter().map(|h| h.id.as_str()).collect();
        assert_eq!(ids, [DEBUSSY]);
        assert_eq!(resp.next_offset, 1);
        assert_eq!(resp.total, 1); // full match count for the filter, on the response
        assert_eq!(resp.hits[0].license, "CC-BY-4.0");
    }

    #[tokio::test]
    async fn save_list_remove_round_trip_reflects_across_calls() {
        let g = grpc().await;
        // Save two, list returns them newest-first for the SAME owner (the sync
        // source of truth — a later list reflects earlier writes).
        g.save_catalog_score(authed(
            SaveCatalogScoreRequest {
                catalog_id: SATIE.into(),
            },
            "u1",
        ))
        .await
        .unwrap();
        g.save_catalog_score(authed(
            SaveCatalogScoreRequest {
                catalog_id: DEBUSSY.into(),
            },
            "u1",
        ))
        .await
        .unwrap();
        let listed = g
            .list_saved_catalog_scores(authed(ListSavedCatalogScoresRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(
            listed
                .hits
                .iter()
                .map(|h| h.id.as_str())
                .collect::<Vec<_>>(),
            [DEBUSSY, SATIE]
        );
        // Another owner sees none of u1's saves (isolation).
        let other = g
            .list_saved_catalog_scores(authed(ListSavedCatalogScoresRequest {}, "u2"))
            .await
            .unwrap()
            .into_inner();
        assert!(other.hits.is_empty());
        // Remove one; a subsequent list reflects it.
        g.remove_saved_catalog_score(authed(
            RemoveSavedCatalogScoreRequest {
                catalog_id: SATIE.into(),
            },
            "u1",
        ))
        .await
        .unwrap();
        let listed = g
            .list_saved_catalog_scores(authed(ListSavedCatalogScoresRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(
            listed
                .hits
                .iter()
                .map(|h| h.id.as_str())
                .collect::<Vec<_>>(),
            [DEBUSSY]
        );
    }

    #[tokio::test]
    async fn bytes_for_known_and_unknown_id() {
        let g = grpc().await;
        let resp = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: DEBUSSY.into(),
                    if_none_match: None,
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.data, b"<score/>");
        // Unknown id → NotFound.
        let err = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: "99999999-9999-7999-8999-999999999999".into(),
                    if_none_match: None,
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
    }

    // --- moderation gating (change: add-score-moderation-gating) -------------

    fn search_status(status: &str) -> SearchCatalogRequest {
        SearchCatalogRequest {
            limit: 50,
            offset: 0,
            moderation_status: Some(status.into()),
            ..Default::default()
        }
    }

    #[tokio::test]
    async fn normal_search_hides_pending_scores() {
        let g = grpc().await;
        // A normal caller browsing (no status filter) sees only the accepted rows,
        // never the pending one.
        let resp = g
            .search_catalog(authed(search("", None, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        let ids: Vec<&str> = resp.hits.iter().map(|h| h.id.as_str()).collect();
        assert_eq!(ids, [DEBUSSY, SATIE]); // title_norm order; PENDING excluded
        assert!(!ids.contains(&PENDING));
    }

    #[tokio::test]
    async fn non_admin_supplying_status_filter_is_permission_denied() {
        let g = grpc().await;
        // A normal (non-admin) caller that sets the privileged filter is rejected,
        // and no query runs (the request never reaches the search path).
        let err = g
            .search_catalog(authed(search_status("pending"), "u1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
    }

    #[tokio::test]
    async fn admin_supplying_status_filter_is_honoured() {
        let g = grpc().await;
        // An admin caller's `pending` filter returns exactly the pending score.
        let resp = g
            .search_catalog(authed_admin(search_status("pending"), "admin1"))
            .await
            .unwrap()
            .into_inner();
        let ids: Vec<&str> = resp.hits.iter().map(|h| h.id.as_str()).collect();
        assert_eq!(ids, [PENDING]);
    }

    #[tokio::test]
    async fn bytes_of_pending_score_gated_by_role() {
        let g = grpc().await;
        // A normal caller cannot open the pending score's bytes (not found)…
        let err = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: PENDING.into(),
                    if_none_match: None,
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
        // …but an admin reviewer is served them.
        let resp = g
            .get_catalog_score_bytes(authed_admin(
                GetCatalogScoreBytesRequest {
                    catalog_id: PENDING.into(),
                    if_none_match: None,
                },
                "admin1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.data, b"<score/>");
    }

    // --- moderator role widening + evaluate + sort (add-moderation-back-office) --

    #[tokio::test]
    async fn moderator_may_use_status_filter_and_open_pending_bytes() {
        let g = grpc().await;
        // A moderator (not admin) can now use the privileged status filter…
        let resp = g
            .search_catalog(authed_moderator(search_status("pending"), "mod1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(
            resp.hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [PENDING]
        );
        // …and open a pending score's bytes to review it.
        let resp = g
            .get_catalog_score_bytes(authed_moderator(
                GetCatalogScoreBytesRequest {
                    catalog_id: PENDING.into(),
                    if_none_match: None,
                },
                "mod1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.data, b"<score/>");
    }

    #[tokio::test]
    async fn moderation_sort_key_is_privileged() {
        let g = grpc().await;
        let sorted = || SearchCatalogRequest {
            limit: 50,
            sort: vec![crate::proto::SortKey {
                field: "status_rank".into(),
                descending: true,
            }],
            ..Default::default()
        };
        // A normal caller sorting by a moderation-oriented key is denied…
        let err = g.search_catalog(authed(sorted(), "u1")).await.unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        // …while a moderator may (a substance-only sort stays open to anyone, so
        // this asserts the privileged path specifically).
        assert!(
            g.search_catalog(authed_moderator(sorted(), "mod1"))
                .await
                .is_ok()
        );
    }

    #[tokio::test]
    async fn substance_sort_key_is_open_to_normal_callers() {
        let g = grpc().await;
        let req = SearchCatalogRequest {
            limit: 50,
            sort: vec![crate::proto::SortKey {
                field: "note_count".into(),
                descending: true,
            }],
            ..Default::default()
        };
        // No moderation key → no privilege required.
        assert!(g.search_catalog(authed(req, "u1")).await.is_ok());
    }

    #[tokio::test]
    async fn set_moderation_status_requires_moderator_or_admin() {
        let g = grpc().await;
        let req = || SetModerationStatusRequest {
            score_id: PENDING.into(),
            status: "accepted".into(),
            reason: None,
        };
        // A normal caller is denied and nothing changes.
        let err = g
            .set_moderation_status(authed(req(), "u1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        // A moderator succeeds; the score is now visible to a normal search.
        g.set_moderation_status(authed_moderator(req(), "mod1"))
            .await
            .unwrap();
        let resp = g
            .search_catalog(authed(search("", None, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert!(resp.hits.iter().any(|h| h.id == PENDING));
    }

    #[tokio::test]
    async fn marking_a_score_as_included_is_for_an_admin_only() {
        let g = grpc().await;
        let set = |included, reason: Option<&str>| SetCatalogScoreIncludedRequest {
            score_id: DEBUSSY.into(),
            included,
            reason: reason.map(Into::into),
        };
        let reject = || SetModerationStatusRequest {
            score_id: DEBUSSY.into(),
            status: "rejected".into(),
            reason: None,
        };
        g.set_catalog_score_included(authed_admin(set(true, None), "a1"))
            .await
            .unwrap();
        let get = GetCatalogScoreRequest {
            catalog_id: DEBUSSY.into(),
        };
        let hit = g.get_catalog_score(authed(get, "u1")).await.unwrap();
        assert!(hit.into_inner().included);

        // Neither a user nor a moderator lifts it, and nobody rejects the score.
        for req in [
            authed(set(false, Some("why")), "u1"),
            authed_moderator(set(false, Some("why")), "m1"),
        ] {
            let err = g.set_catalog_score_included(req).await.unwrap_err();
            assert_eq!(err.code(), tonic::Code::PermissionDenied);
        }
        let err = g
            .set_moderation_status(authed_admin(reject(), "a1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::FailedPrecondition);
        assert!(err.message().contains("included_in_app"));

        g.set_catalog_score_included(authed_admin(set(false, Some("claim")), "a1"))
            .await
            .unwrap();
        g.set_moderation_status(authed_moderator(reject(), "m1"))
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn update_catalog_score_requires_moderator_or_admin() {
        let g = grpc().await;
        let req = || UpdateCatalogScoreRequest {
            score_id: PENDING.into(),
            title: Some("Corrected Title".into()),
            composer: None,
            arranger: None,
            level: None,
            localized_names: vec![CatalogLocalizedName {
                lang: "fr".into(),
                title: Some("Titre corrigé".into()),
                composer: None,
            }],
        };
        // A normal caller is denied and nothing changes.
        let err = g
            .update_catalog_score(authed(req(), "u1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        // A moderator succeeds.
        g.update_catalog_score(authed_moderator(
            req(),
            "77777777-7777-7777-8777-777777777777",
        ))
        .await
        .unwrap();
    }

    // --- score ratings (change: add-app-score-rating) ------------------------

    const RATER: &str = "66666666-6666-7666-8666-666666666666";

    fn rating(catalog_id: &str, verdict: &str, stars: Option<i32>) -> SubmitScoreRatingRequest {
        SubmitScoreRatingRequest {
            catalog_id: catalog_id.into(),
            verdict: verdict.into(),
            stars,
        }
    }

    #[tokio::test]
    async fn submit_rating_requires_authentication() {
        let g = grpc().await;
        // No identity in the extensions → unauthenticated.
        let err = g
            .submit_score_rating(Request::new(rating(DEBUSSY, "like", None)))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
    }

    #[tokio::test]
    async fn submit_rating_records_and_returns_the_aggregate() {
        let g = grpc().await;
        // A signed-in user rates an accepted score with explicit stars.
        let resp = g
            .submit_score_rating(authed(rating(DEBUSSY, "love", Some(5)), RATER))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.rating_count, 1);
        assert_eq!(resp.love_count, 1);
        assert!((resp.rating_avg - 5.0).abs() < 1e-9);
    }

    #[tokio::test]
    async fn submit_rating_on_a_pending_score_succeeds() {
        let g = grpc().await;
        // change: rate-pending-scores — a signed-in user CAN rate a pending candidate
        // (the community helps moderate); the rating is recorded.
        let resp = g
            .submit_score_rating(authed(rating(PENDING, "like", None), RATER))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(resp.rating_count, 1);
        assert_eq!(resp.like_count, 1);
    }

    #[tokio::test]
    async fn submit_rating_on_a_rejected_score_is_rejected() {
        let g = grpc().await;
        // A `rejected` score is never rateable.
        let err = g
            .submit_score_rating(authed(rating(REJECTED, "like", None), RATER))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
    }

    #[tokio::test]
    async fn rating_preview_bytes_serves_pending_and_accepted_refuses_rejected() {
        let g = grpc().await;
        // A signed-in rater previews both an accepted score and a pending candidate.
        for id in [DEBUSSY, PENDING] {
            let resp = g
                .get_rating_preview_bytes(authed(
                    GetRatingPreviewBytesRequest {
                        catalog_id: id.into(),
                    },
                    RATER,
                ))
                .await
                .unwrap()
                .into_inner();
            assert!(!resp.data.is_empty());
        }
        // A rejected score is never previewable.
        let err = g
            .get_rating_preview_bytes(authed(
                GetRatingPreviewBytesRequest {
                    catalog_id: REJECTED.into(),
                },
                RATER,
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
        // Unauthenticated → rejected.
        let err = g
            .get_rating_preview_bytes(Request::new(GetRatingPreviewBytesRequest {
                catalog_id: DEBUSSY.into(),
            }))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
    }

    #[tokio::test]
    async fn player_open_bytes_stays_accepted_only_for_a_normal_caller() {
        let g = grpc().await;
        // The player-open path is unchanged by rate-pending-scores: a normal caller
        // still cannot open a pending score there…
        let err = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: PENDING.into(),
                    if_none_match: None,
                },
                RATER,
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
        // …but the accepted score opens fine.
        let resp = g
            .get_catalog_score_bytes(authed(
                GetCatalogScoreBytesRequest {
                    catalog_id: DEBUSSY.into(),
                    if_none_match: None,
                },
                RATER,
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(!resp.data.is_empty());
    }

    #[tokio::test]
    async fn list_rating_deck_requires_auth() {
        let g = grpc().await;
        // Unauthenticated → rejected.
        let err = g
            .list_rating_deck(Request::new(ListRatingDeckRequest {
                limit: 50,
                offset: 0,
                instrument: None,
            }))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        // A signed-in caller gets the un-rated scores. The deck deals keyboard
        // AND unknown-instrument rows to every rater (the old piano proxy's
        // exclusion of unclassified rows was its bug, not intent — change:
        // add-drums-access); only percussion is withheld from the ineligible.
        let resp = g
            .list_rating_deck(authed(
                ListRatingDeckRequest {
                    limit: 50,
                    offset: 0,
                    instrument: None,
                },
                RATER,
            ))
            .await
            .unwrap()
            .into_inner();
        let ids: Vec<&str> = resp.hits.iter().map(|h| h.id.as_str()).collect();
        assert!(ids.contains(&DEBUSSY) && ids.contains(&SATIE));
        assert!(ids.contains(&PENDING));
    }

    // --- catalog daily access (change: add-score-daily-access-rewards) --------

    const CONTRIB: &str = "cccccccc-cccc-7ccc-8ccc-cccccccccccc";

    /// [`grpc`] plus the freemium gate wired over the in-memory day-access repo,
    /// ON with `free_quota` free opens and a `cost`-point day-slot; `SATIE` is a
    /// user-proposed piece contributed by `CONTRIB`.
    async fn grpc_gated(
        free_quota: u32,
        cost: i64,
    ) -> (
        ScoreGrpc,
        Arc<crate::catalog_daily_access::FakeCatalogDayAccessRepo>,
    ) {
        use crate::catalog_daily_access::{CatalogDailyAccess, FakeCatalogDayAccessRepo};
        use crate::catalog_daily_access_core::DailyAccessConfig;
        let store = Arc::new(FakeStore::default());
        for id in [DEBUSSY, SATIE, PENDING, REJECTED] {
            store
                .put(&format!("safe/pdmx/{id}.mxl"), b"<score/>".to_vec())
                .await
                .unwrap();
        }
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY, "Clair de Lune", "Claude Debussy", Some("advanced"))
                .piano(),
            FakeCatalogRow::new(SATIE, "Gymnopédie", "Erik Satie", Some("beginner"))
                .piano()
                .proposed_by(CONTRIB),
            FakeCatalogRow::new(PENDING, "Pending Piece", "Anon", Some("beginner"))
                .with_moderation_status("pending"),
            FakeCatalogRow::new(REJECTED, "Rejected Piece", "Anon", Some("beginner"))
                .with_moderation_status("rejected"),
        ]));
        let repo = Arc::new(FakeCatalogDayAccessRepo::default());
        let gate = CatalogDailyAccess::new(repo.clone()).with_config(DailyAccessConfig {
            enabled: true,
            free_quota,
            day_slot_cost: cost,
        });
        let module = Arc::new(
            ScoreModule::new(
                Arc::new(FakeUserScoreRepo::default()),
                catalog,
                Arc::new(FakeUserLibraryRepo::default()),
                Arc::new(FakeScoreRatingRepo::default()),
                store,
                5,
                7,
                8 * 1024 * 1024,
            )
            .with_daily_access(Arc::new(gate)),
        );
        (ScoreGrpc::new(module), repo)
    }

    fn bytes_req(id: &str, if_none_match: Option<&str>) -> GetCatalogScoreBytesRequest {
        GetCatalogScoreBytesRequest {
            catalog_id: id.into(),
            if_none_match: if_none_match.map(Into::into),
        }
    }

    /// A music-scope moderator token (`roles_by_scope`), as the auth module issues.
    fn authed_music_moderator<T>(msg: T, user_id: &str) -> Request<T> {
        let mut req = Request::new(msg);
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: "music".into(),
            roles: vec!["user".into(), "moderator".into()],
            roles_by_scope: [("music".to_string(), vec!["moderator".to_string()])]
                .into_iter()
                .collect(),
        });
        req
    }

    /// A music-scope ADMIN token (`roles_by_scope`), as the auth module issues.
    fn authed_music_admin<T>(msg: T, user_id: &str) -> Request<T> {
        let mut req = Request::new(msg);
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: "music".into(),
            roles: vec!["user".into(), "admin".into()],
            roles_by_scope: [("music".to_string(), vec!["admin".to_string()])]
                .into_iter()
                .collect(),
        });
        req
    }

    // --- private-library collections (change: add-private-score-catalog) -----

    /// A `ScoreGrpc` with collections + the admin takedown surface wired, both
    /// fakes returned so tests can assert the stored side.
    fn grpc_with_collections() -> (
        ScoreGrpc,
        Arc<crate::user_collections::FakeUserCollectionRepo>,
        Arc<crate::user_score_admin::FakeUserScoreAdminRepo>,
        Arc<FakeStore>,
    ) {
        let store = Arc::new(FakeStore::default());
        let cols = Arc::new(crate::user_collections::FakeUserCollectionRepo::default());
        let admin = Arc::new(crate::user_score_admin::FakeUserScoreAdminRepo::default());
        let module = Arc::new(
            ScoreModule::new(
                Arc::new(FakeUserScoreRepo::default()),
                Arc::new(FakeCatalogSearchRepo::default()),
                Arc::new(FakeUserLibraryRepo::default()),
                Arc::new(FakeScoreRatingRepo::default()),
                store.clone(),
                5,
                7,
                8 * 1024 * 1024,
            )
            .with_collections(cols.clone())
            .with_score_admin(admin.clone()),
        );
        (ScoreGrpc::new(module), cols, admin, store)
    }

    #[tokio::test]
    async fn collection_handlers_are_owner_scoped_end_to_end() {
        let (g, cols, _admin, _store) = grpc_with_collections();
        let created = g
            .create_score_collection(authed(
                CreateScoreCollectionRequest {
                    name: "Chopin".into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .collection
            .unwrap();
        assert_eq!(created.name, "Chopin");

        // u1 sees it; u2 does not.
        let mine = g
            .list_score_collections(authed(ListScoreCollectionsRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner()
            .collections;
        assert_eq!(mine.len(), 1);
        let theirs = g
            .list_score_collections(authed(ListScoreCollectionsRequest {}, "u2"))
            .await
            .unwrap()
            .into_inner()
            .collections;
        assert!(theirs.is_empty());

        // Membership, then the filtered listing.
        cols.own_score("u1", "score-1");
        g.add_score_to_collection(authed(
            AddScoreToCollectionRequest {
                collection_id: created.id.clone(),
                score_id: "score-1".into(),
            },
            "u1",
        ))
        .await
        .unwrap();
        assert_eq!(cols.items().len(), 1);

        // Another account cannot touch that collection.
        let err = g
            .add_score_to_collection(authed(
                AddScoreToCollectionRequest {
                    collection_id: created.id.clone(),
                    score_id: "score-1".into(),
                },
                "u2",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);

        // Deleting the collection is owner-scoped too.
        let err = g
            .delete_score_collection(authed(
                DeleteScoreCollectionRequest {
                    id: created.id.clone(),
                },
                "u2",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
        g.delete_score_collection(authed(
            DeleteScoreCollectionRequest { id: created.id },
            "u1",
        ))
        .await
        .unwrap();
    }

    /// The catalogue pieces of a collection (change: restyle-music-app), and that only
    /// their owner sees them.
    #[tokio::test]
    async fn filed_catalogue_pieces_round_trip_for_their_owner() {
        let collections = Arc::new(crate::user_collections::FakeUserCollectionRepo::default());
        let g = ScoreGrpc::new(Arc::new(
            catalogue_module().await.with_collections(collections),
        ));
        let mut ids = Vec::new();
        for name in ["A", "B"] {
            let request = CreateScoreCollectionRequest { name: name.into() };
            let created = g.create_score_collection(authed(request, "u1")).await;
            ids.push(created.unwrap().into_inner().collection.unwrap().id);
        }
        let add = |collection_id: &String, catalog_id: &str| AddCatalogScoreToCollectionRequest {
            collection_id: collection_id.clone(),
            catalog_id: catalog_id.into(),
        };
        for id in &ids {
            g.add_catalog_score_to_collection(authed(add(id, SATIE), "u1"))
                .await
                .unwrap();
        }
        // Not validated yet: unknown to a player.
        let refused = g
            .add_catalog_score_to_collection(authed(add(&ids[0], PENDING), "u1"))
            .await
            .unwrap_err();
        assert_eq!(refused.code(), tonic::Code::NotFound);

        g.remove_catalog_score_from_collection(authed(
            RemoveCatalogScoreFromCollectionRequest {
                collection_id: ids[0].clone(),
                catalog_id: SATIE.into(),
            },
            "u1",
        ))
        .await
        .unwrap();
        for (user, expected) in [("u1", vec![(SATIE, vec![ids[1].clone()])]), ("u2", vec![])] {
            let listed = g
                .list_filed_catalog_scores(authed(ListFiledCatalogScoresRequest {}, user))
                .await
                .unwrap()
                .into_inner()
                .scores;
            let seen: Vec<_> = listed
                .iter()
                .map(|s| {
                    let hit = s.hit.as_ref().unwrap();
                    (hit.id.as_str(), s.collection_ids.clone())
                })
                .collect();
            assert_eq!(seen, expected);
        }
    }

    #[tokio::test]
    async fn creating_a_colliding_collection_name_is_already_exists() {
        let (g, _cols, _admin, _store) = grpc_with_collections();
        let req = |n: &str| CreateScoreCollectionRequest { name: n.into() };
        g.create_score_collection(authed(req("Chopin"), "u1"))
            .await
            .unwrap();
        let err = g
            .create_score_collection(authed(req("chopin"), "u1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::AlreadyExists);
    }

    #[tokio::test]
    async fn renaming_a_collection_to_a_blank_name_is_invalid_argument() {
        let (g, _cols, _admin, _store) = grpc_with_collections();
        let created = g
            .create_score_collection(authed(
                CreateScoreCollectionRequest { name: "A".into() },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .collection
            .unwrap();
        let err = g
            .rename_score_collection(authed(
                RenameScoreCollectionRequest {
                    id: created.id,
                    name: "   ".into(),
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::InvalidArgument);
    }

    // --- private-score takedown (change: add-private-score-catalog) ----------

    #[tokio::test]
    async fn takedown_handlers_require_a_music_scope_admin() {
        let (g, _cols, admin, store) = grpc_with_collections();
        let meta = crate::repo::ScoreMeta {
            title: Some("Reported".into()),
            ..Default::default()
        };
        let seeded = UserScore {
            id: "s1".into(),
            owner_id: "u1".into(),
            level: "beginner".into(),
            rights_basis: "own_work".into(),
            rights_ack: true,
            sha256: "sha-s1".into(),
            size_bytes: 3,
            object_key: "user-scores/u1/s1.mxl".into(),
            created_at: 1,
            favorite: false,
            proposed_catalog_id: None,
            meta,
        };
        store.put(&seeded.object_key, vec![1]).await.unwrap();
        admin.seed(seeded);

        let search = || AdminSearchUserScoresRequest {
            owner_id: Some("u1".into()),
            title: None,
            limit: 20,
            offset: 0,
        };
        // A plain user is denied...
        let err = g
            .admin_search_user_scores(authed(search(), "u9"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        // ...and so is a music MODERATOR: takedown is an admin power.
        let err = g
            .admin_search_user_scores(authed_music_moderator(search(), "u9"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);

        // A music-scope admin gets the identifying metadata — and no bytes.
        let hits = g
            .admin_search_user_scores(authed_music_admin(search(), "admin-1"))
            .await
            .unwrap()
            .into_inner()
            .scores;
        assert_eq!(hits.len(), 1);
        assert_eq!(hits[0].id, "s1");
        assert_eq!(hits[0].title.as_deref(), Some("Reported"));
    }

    #[tokio::test]
    async fn takedown_removal_is_admin_only_needs_a_reason_and_audits_the_caller() {
        let (g, _cols, admin, store) = grpc_with_collections();
        let meta = crate::repo::ScoreMeta {
            title: Some("Reported".into()),
            ..Default::default()
        };
        let seeded = UserScore {
            id: "s1".into(),
            owner_id: "u1".into(),
            level: "beginner".into(),
            rights_basis: "own_work".into(),
            rights_ack: true,
            sha256: "sha-s1".into(),
            size_bytes: 3,
            object_key: "user-scores/u1/s1.mxl".into(),
            created_at: 1,
            favorite: false,
            proposed_catalog_id: None,
            meta,
        };
        store.put(&seeded.object_key, vec![1]).await.unwrap();
        admin.seed(seeded);

        let remove = |reason: &str| AdminRemoveUserScoreRequest {
            id: "s1".into(),
            reason: reason.into(),
        };
        // Not an admin.
        let err = g
            .admin_remove_user_score(authed(remove("notice"), "u9"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        // Admin, but no reason.
        let err = g
            .admin_remove_user_score(authed_music_admin(remove("  "), "admin-1"))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::InvalidArgument);
        assert_eq!(admin.scores().len(), 1, "nothing removed by a refused call");

        // Admin with a reason: removed, audited against the AUTHENTICATED admin.
        g.admin_remove_user_score(authed_music_admin(remove("DMCA #42"), "admin-1"))
            .await
            .unwrap();
        let audit = admin.takedowns();
        assert_eq!(audit.len(), 1);
        assert_eq!(audit[0].admin_id, "admin-1");
        assert_eq!(audit[0].reason, "DMCA #42");
        assert!(admin.scores().is_empty());
    }

    /// A back-office audience token (no privileged role).
    /// A REAL console caller: the back-office audience **and** the music role its user
    /// actually holds. It used to carry the audience alone, which is what let the
    /// quota exemption be claimed by anyone — see
    /// `back_office_audience_alone_does_not_lift_the_quota`.
    fn authed_backoffice<T>(msg: T, user_id: &str) -> Request<T> {
        let mut req = Request::new(msg);
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: cymbra_platform::BACKOFFICE_AUDIENCE.into(),
            roles: vec!["user".into(), "moderator".into()],
            roles_by_scope: [("music".to_string(), vec!["moderator".to_string()])]
                .into_iter()
                .collect(),
        });
        req
    }

    /// A console token whose only privileged role is held in **another product**
    /// (`live`). Its flat `roles` contains "moderator" — the union across scopes is
    /// what every flat guard used to read — so it is the exact shape that walked
    /// through music moderation gates before group 3.
    fn authed_other_product_moderator<T>(msg: T, user_id: &str) -> Request<T> {
        let mut req = Request::new(msg);
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: cymbra_platform::BACKOFFICE_AUDIENCE.into(),
            roles: vec!["user".into(), "moderator".into()],
            roles_by_scope: [(
                cymbra_platform::LIVE_SCOPE.to_string(),
                vec!["moderator".to_string()],
            )]
            .into_iter()
            .collect(),
        });
        req
    }

    /// The audience with no role behind it — an ordinary account that re-signed in
    /// asking for `back-office`, which the sign-in path allows.
    fn authed_backoffice_no_role<T>(msg: T, user_id: &str) -> Request<T> {
        let mut req = Request::new(msg);
        req.extensions_mut().insert(AuthIdentity {
            user_id: user_id.into(),
            audience: cymbra_platform::BACKOFFICE_AUDIENCE.into(),
            roles: vec!["user".into()],
            ..Default::default()
        });
        req
    }

    #[tokio::test]
    async fn locked_open_is_a_state_with_no_bytes_and_records_no_engagement() {
        let (g, _repo) = grpc_gated(1, 20).await;
        // First distinct piece: served, state attached.
        let first = g
            .get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(first.data, b"<score/>");
        let a = first.access.expect("gate wired → state attached");
        assert!(a.enabled && !a.locked);
        assert_eq!((a.free_quota, a.free_used), (1, 1));
        assert_eq!(a.opened_today, vec![DEBUSSY.to_string()]);
        // Second distinct piece: LOCKED — empty data, not unchanged, state says so.
        let locked = g
            .get_catalog_score_bytes(authed(bytes_req(SATIE, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert!(locked.data.is_empty());
        assert!(!locked.unchanged);
        let a = locked.access.unwrap();
        assert!(a.locked);
        assert_eq!(a.day_slot_cost, 20);
        assert!(a.upsell);
        assert!(a.resets_at_ms > 0);
        // Re-opening the first piece stays free and served.
        let again = g
            .get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(again.data, b"<score/>");
        assert_eq!(again.access.unwrap().free_used, 1);
    }

    #[tokio::test]
    async fn conditional_fetch_of_a_locked_piece_is_locked_not_unchanged() {
        let (g, _repo) = grpc_gated(0, 20).await;
        let locked = g
            .get_catalog_score_bytes(authed(
                bytes_req(DEBUSSY, Some(&format!("etag-{DEBUSSY}"))),
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(
            !locked.unchanged,
            "a locked piece must never read as unchanged"
        );
        assert!(locked.data.is_empty());
        assert!(locked.access.unwrap().locked);
    }

    /// Regression guard: `exempt_from_quota` used to lead with
    /// `id.audience == BACKOFFICE_AUDIENCE ||  …`. The audience is a request field the
    /// client picks at sign-in, so that disjunct handed the daily-access exemption to
    /// anyone who asked for it. It is gone; the role clauses that followed it are what
    /// exempt a real console user.
    #[tokio::test]
    async fn back_office_audience_alone_does_not_lift_the_quota() {
        let (g, _repo) = grpc_gated(0, 20).await;
        let r = g
            .get_catalog_score_bytes(authed_backoffice_no_role(bytes_req(DEBUSSY, None), "imp"))
            .await
            .unwrap()
            .into_inner();
        assert!(
            r.access.unwrap().locked,
            "the back-office audience with no music role must be quota'd like any player"
        );
    }

    #[tokio::test]
    async fn moderator_backoffice_and_contributor_are_outside_the_quota() {
        let (g, _repo) = grpc_gated(0, 20).await;
        // Music-scope moderator: served, no gate for them.
        let r = g
            .get_catalog_score_bytes(authed_music_moderator(bytes_req(DEBUSSY, None), "mod1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(r.data, b"<score/>");
        assert!(!r.access.unwrap().enabled);
        // Back-office audience (catalog-table download): served.
        let r = g
            .get_catalog_score_bytes(authed_backoffice(bytes_req(DEBUSSY, None), "bo1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(r.data, b"<score/>");
        // The contributor opens their own accepted piece free…
        let r = g
            .get_catalog_score_bytes(authed(bytes_req(SATIE, None), CONTRIB))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(r.data, b"<score/>");
        assert!(!r.access.unwrap().locked);
        // …but is a regular player on someone else's piece.
        let r = g
            .get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), CONTRIB))
            .await
            .unwrap()
            .into_inner();
        assert!(r.access.unwrap().locked);
        // A music moderator is exempt on BOTH counts. This used to assert the opposite
        // — `locked`, because `allow_unvalidated` read the flat role set while
        // `exempt_from_quota` was scope-checked, so the same caller was staff for one
        // decision and not the other. Group 3 removed that split.
        let r = g
            .get_catalog_score_bytes(authed_moderator(bytes_req(DEBUSSY, None), "musicmod"))
            .await
            .unwrap()
            .into_inner();
        assert!(!r.access.unwrap().locked);
        // A moderator of ANOTHER product, on a console token: quota'd like anyone else.
        // Their flat role set still contains "moderator" — that is what the old check
        // read — so this is the hole, asserted closed.
        let live_mod = authed_other_product_moderator(bytes_req(DEBUSSY, None), "livemod");
        let r = g
            .get_catalog_score_bytes(live_mod)
            .await
            .unwrap()
            .into_inner();
        assert!(r.access.unwrap().locked);
    }

    #[tokio::test]
    async fn gate_off_serves_everything_and_reports_disabled() {
        let g = grpc().await; // no gate wired at all
        let r = g
            .get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(r.data, b"<score/>");
        assert!(r.access.is_none());
        let s = g
            .get_catalog_daily_access(authed(GetCatalogDailyAccessRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner();
        assert!(s.state.is_none());
    }

    #[tokio::test]
    async fn unlock_charges_serves_and_is_charged_once() {
        let (g, repo) = grpc_gated(0, 20).await;
        repo.seed_balance("u1", 25);
        // Locked first.
        assert!(
            g.get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), "u1"))
                .await
                .unwrap()
                .into_inner()
                .access
                .unwrap()
                .locked
        );
        let s = g
            .unlock_catalog_score_for_today(authed(
                UnlockCatalogScoreForTodayRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .state
            .unwrap();
        assert_eq!(s.spendable_balance, 5);
        assert_eq!(s.paid_today, vec![DEBUSSY.to_string()]);
        // Served now, and the state read agrees.
        let r = g
            .get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(r.data, b"<score/>");
        let s = g
            .get_catalog_daily_access(authed(GetCatalogDailyAccessRequest {}, "u1"))
            .await
            .unwrap()
            .into_inner()
            .state
            .unwrap();
        assert_eq!(s.opened_today, vec![DEBUSSY.to_string()]);
        assert_eq!(s.free_used, 0);
        // A second confirmation is idempotent (no second debit).
        g.unlock_catalog_score_for_today(authed(
            UnlockCatalogScoreForTodayRequest {
                catalog_id: DEBUSSY.into(),
            },
            "u1",
        ))
        .await
        .unwrap();
        assert_eq!(repo.debits().len(), 1);
    }

    #[tokio::test]
    async fn unlock_with_insufficient_balance_is_failed_precondition() {
        let (g, repo) = grpc_gated(0, 20).await;
        repo.seed_balance("u1", 3);
        let err = g
            .unlock_catalog_score_for_today(authed(
                UnlockCatalogScoreForTodayRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::FailedPrecondition);
        assert!(repo.debits().is_empty());
        // An unknown / non-accepted piece is not-found for a normal caller.
        let err = g
            .unlock_catalog_score_for_today(authed(
                UnlockCatalogScoreForTodayRequest {
                    catalog_id: PENDING.into(),
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::NotFound);
    }

    #[tokio::test]
    async fn rating_deck_preview_and_metadata_stay_ungated() {
        let (g, _repo) = grpc_gated(0, 20).await;
        // Player-open is locked…
        assert!(
            g.get_catalog_score_bytes(authed(bytes_req(DEBUSSY, None), "u1"))
                .await
                .unwrap()
                .into_inner()
                .access
                .unwrap()
                .locked
        );
        // …but the deck's read-only preview bytes and the metadata read still work.
        let deck = g
            .get_rating_preview_bytes(authed(
                GetRatingPreviewBytesRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(deck.data, b"<score/>");
        let hit = g
            .get_catalog_score(authed(
                GetCatalogScoreRequest {
                    catalog_id: DEBUSSY.into(),
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(hit.id, DEBUSSY);
    }

    #[tokio::test]
    async fn suggest_composers_answers_names_and_needs_an_identity() {
        let g = grpc().await;
        let ask = |text: &str| SuggestComposersRequest {
            text: text.into(),
            instrument: Some("keyboard".into()),
        };
        let err = g
            .suggest_composers(Request::new(ask("deb")))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::Unauthenticated);
        let found = g
            .suggest_composers(authed(ask("Déb"), "u1"))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(
            found.composers,
            [ComposerSuggestion {
                name: "Claude Debussy".into(),
                author: "claude debussy".into(),
            }]
        );
    }

    #[tokio::test]
    async fn an_active_kit_filter_leaves_out_scores_without_a_kit() {
        let g = grpc().await;
        for (max_kit_pieces, total) in [(None, 2), (Some(3), 0), (Some(i32::MAX), 0)] {
            let page = g
                .search_catalog(authed(
                    SearchCatalogRequest {
                        max_kit_pieces,
                        limit: 10,
                        ..Default::default()
                    },
                    "u1",
                ))
                .await
                .unwrap()
                .into_inner();
            assert_eq!(page.total, total, "{max_kit_pieces:?}");
        }
    }

    #[tokio::test]
    async fn has_preview_filter_is_privileged_and_selects_by_marker() {
        let g = grpc().await;
        // A normal caller may not use it.
        let err = g
            .search_catalog(authed(
                SearchCatalogRequest {
                    has_preview: Some(false),
                    limit: 10,
                    ..Default::default()
                },
                "u1",
            ))
            .await
            .unwrap_err();
        assert_eq!(err.code(), tonic::Code::PermissionDenied);
        // A moderator lists the pieces WITHOUT a sample (all of them here).
        let resp = g
            .search_catalog(authed_moderator(
                SearchCatalogRequest {
                    has_preview: Some(false),
                    limit: 10,
                    ..Default::default()
                },
                "mod1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(resp.hits.iter().all(|h| !h.has_preview));
        assert!(resp.hits.iter().any(|h| h.id == DEBUSSY));
        let resp = g
            .search_catalog(authed_moderator(
                SearchCatalogRequest {
                    has_preview: Some(true),
                    limit: 10,
                    ..Default::default()
                },
                "mod1",
            ))
            .await
            .unwrap()
            .into_inner();
        assert!(resp.hits.is_empty());
    }

    // --- list details (change: extend-music-list-details) --------------------

    const DRUM_PIECE: &str = "77777777-7777-7777-8777-777777777777";
    const OWN: &str = "88888888-8888-7888-8888-888888888888";
    const OWN_DRUM: &str = "99999999-9999-7999-8999-999999999999";
    const DELETED: &str = "aaaaaaaa-aaaa-7aaa-8aaa-aaaaaaaaaaaa";

    fn own_score(id: &str, title: &str, instrument: crate::repo::Instrument) -> UserScore {
        UserScore {
            id: id.into(),
            owner_id: "u1".into(),
            level: "beginner".into(),
            rights_basis: "own_work".into(),
            rights_ack: true,
            sha256: id.into(),
            size_bytes: 1,
            object_key: id.into(),
            created_at: 1,
            favorite: true,
            proposed_catalog_id: None,
            meta: crate::repo::ScoreMeta {
                title: Some(title.into()),
                composer: None,
                title_norm: None,
                work_key: String::new(),
                key_fifths: 0,
                time_sig: "4/4".into(),
                measure_count: 4,
                instrument,
                facets: crate::repo::ScoreFacets::default(),
            },
        }
    }

    /// A service with a catalogue, two scores of `u1`, collections and points; the drums
    /// are open to every player only when `drums` is set.
    async fn grpc_with_details(
        drums: bool,
    ) -> (
        ScoreGrpc,
        Arc<CurationRewardsModule>,
        Arc<crate::user_collections::FakeUserCollectionRepo>,
    ) {
        use crate::repo::Instrument;
        use crate::user_scores::UserScoreRepo;
        let scores = Arc::new(FakeUserScoreRepo::default());
        for s in [
            own_score(OWN, "Ma valse", Instrument::Keyboard),
            own_score(OWN_DRUM, "Mon rythme", Instrument::Percussion),
        ] {
            scores.insert(&s).await.unwrap();
        }
        let mut measured = FakeCatalogRow::new(DEBUSSY, "Clair de Lune", "Debussy", None)
            .piano()
            .named("es", Some("Claro de luna"), Some("Debussy"))
            .named("fr", None, Some("Debussy"));
        measured.measure_count = 72;
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            measured,
            FakeCatalogRow::new(SATIE, "Gymnopédie", "Satie", None).piano(),
            FakeCatalogRow::new(DRUM_PIECE, "Rock basique", "Cymbra", None).percussion(),
            FakeCatalogRow::new(PENDING, "Pending", "Anon", None).with_moderation_status("pending"),
        ]));
        let cols = Arc::new(crate::user_collections::FakeUserCollectionRepo::default());
        let mut module = ScoreModule::new(
            scores,
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        )
        .with_collections(cols.clone());
        if drums {
            use cymbra_feature_flags::{FlagService, NoopBus, Registry};
            // No stored override: `drums.enabled` at its default, on for everyone.
            module = module.with_flags(Arc::new(FlagService::new(
                Registry::default(),
                None,
                Arc::new(NoopBus),
                Arc::new(cymbra_feature_flags::resolver::MockAdminScopeResolver::new()),
            )));
        }
        let rewards = Arc::new(CurationRewardsModule::new(Arc::new(
            crate::curation_rewards::FakeCurationRewardsRepo::default(),
        )));
        let g = ScoreGrpc::new(Arc::new(module)).with_rewards(rewards.clone());
        (g, rewards, cols)
    }

    async fn history(g: &ScoreGrpc, req: Request<GetCuratorRewardsRequest>) -> Vec<RewardActivity> {
        g.get_curator_rewards(req)
            .await
            .unwrap()
            .into_inner()
            .recent
    }

    fn titles(recent: &[RewardActivity]) -> Vec<Option<&str>> {
        recent.iter().rev().map(|a| a.title.as_deref()).collect()
    }

    #[tokio::test]
    async fn a_points_movement_names_its_piece_when_the_player_may_see_it() {
        use crate::curation_rewards::CurationRewardsSink;
        let (g, rewards, _) = grpc_with_details(true).await;
        let ids = [DEBUSSY, OWN, DELETED, "ode-to-joy", DRUM_PIECE];
        for (n, id) in ids.iter().enumerate() {
            rewards
                .award_performance("u1", id, 94.0, None, &format!("s{n}"))
                .await
                .unwrap();
        }
        rewards
            .award_practice("u1", "2026-08-14", Some(SATIE.into()))
            .await
            .unwrap();
        rewards.record_engagement("u1", SATIE).await.unwrap();
        rewards.award_coverage("u1", SATIE, 0).await.unwrap();

        let recent = history(&g, authed(GetCuratorRewardsRequest {}, "u1")).await;
        assert_eq!(
            titles(&recent),
            [
                Some("Clair de Lune"),
                Some("Ma valse"),
                None, // deleted: the movement stays, without a title
                None, // an old bundled piece the server does not know
                Some("Rock basique"),
                Some("Gymnopédie"),
                Some("Gymnopédie"),
            ]
        );
        let played = recent.last().unwrap();
        assert_eq!(played.score_pct, Some(94.0));
        // Only the languages that have a title of their own.
        let langs: Vec<_> = played.localized_names.iter().map(|n| &n.lang).collect();
        assert_eq!(langs, ["es"]);
        assert_eq!(
            played.localized_names[0].title.as_deref(),
            Some("Claro de luna")
        );
        // Neither a practised passage nor a rating has a score.
        assert!(recent[..2].iter().all(|a| a.score_pct.is_none()));

        // An unreviewed piece is not in the catalogue for a player; a moderator reads
        // the catalogue in any status, here as elsewhere.
        for user in ["u3", "mod"] {
            rewards
                .award_performance(user, PENDING, 94.0, None, "m1")
                .await
                .unwrap();
        }
        let recent = history(&g, authed(GetCuratorRewardsRequest {}, "u3")).await;
        assert_eq!(titles(&recent), [None]);
        let recent = history(&g, authed_moderator(GetCuratorRewardsRequest {}, "mod")).await;
        assert_eq!(titles(&recent), [Some("Pending")]);
    }

    #[tokio::test]
    async fn a_points_movement_never_names_a_drum_piece_to_a_player_without_the_drums() {
        use crate::curation_rewards::CurationRewardsSink;
        let (g, rewards, _) = grpc_with_details(false).await;
        for (n, id) in [DRUM_PIECE, OWN_DRUM, DEBUSSY].iter().enumerate() {
            rewards
                .award_performance("u1", id, 94.0, None, &format!("s{n}"))
                .await
                .unwrap();
        }
        rewards
            .award_practice("u1", "2026-08-14", Some(DRUM_PIECE.into()))
            .await
            .unwrap();
        rewards.record_engagement("u1", DRUM_PIECE).await.unwrap();
        rewards.award_coverage("u1", DRUM_PIECE, 0).await.unwrap();
        let recent = history(&g, authed(GetCuratorRewardsRequest {}, "u1")).await;
        assert_eq!(
            titles(&recent),
            [None, None, Some("Clair de Lune"), None, None]
        );
        // The points themselves are all there.
        assert!(recent.iter().all(|a| a.amount > 0));
    }

    /// Another player's own score is never named, even if its id reaches the ledger.
    #[tokio::test]
    async fn a_points_movement_never_names_someone_elses_own_score() {
        use crate::curation_rewards::CurationRewardsSink;
        let (g, rewards, _) = grpc_with_details(true).await;
        rewards
            .award_performance("u2", OWN, 94.0, None, "s1")
            .await
            .unwrap();
        let recent = history(&g, authed(GetCuratorRewardsRequest {}, "u2")).await;
        assert_eq!(titles(&recent), [None]);
    }

    #[tokio::test]
    async fn own_scores_carry_their_owners_collections_only() {
        use crate::user_collections::{Collection, UserCollectionRepo};
        let (g, _, cols) = grpc_with_details(true).await;
        for (id, owner, created_at) in [("old", "u1", 1), ("new", "u1", 2), ("foreign", "u2", 3)] {
            cols.create(&Collection {
                id: id.into(),
                owner_id: owner.into(),
                name: id.into(),
                created_at,
            })
            .await
            .unwrap();
        }
        cols.own_score("u1", OWN);
        // Not reachable through the app: proves the read itself is scoped to the owner.
        cols.own_score("u2", OWN);
        cols.add_item("old", OWN, "u1").await.unwrap();
        cols.add_item("new", OWN, "u1").await.unwrap();
        cols.add_item("foreign", OWN, "u2").await.unwrap();

        let list = async |collection_id: Option<String>| {
            g.list_my_scores(authed(ListMyScoresRequest { collection_id }, "u1"))
                .await
                .unwrap()
                .into_inner()
                .scores
        };
        let all = list(None).await;
        let of = |id: &str| &all.iter().find(|s| s.id == id).unwrap().collection_ids;
        assert_eq!(of(OWN), &["new", "old"]);
        assert!(of(OWN_DRUM).is_empty());
        // Listing one collection still says every collection of the score.
        let one = list(Some("old".into())).await;
        assert_eq!(one.len(), 1);
        assert_eq!(one[0].collection_ids, ["new", "old"]);
    }

    /// A completion carries no date: it counts only from a device that has seen the
    /// player's latest erasure (change: add-music-data-erasure).
    #[tokio::test]
    async fn a_completion_from_before_an_erasure_is_acknowledged_and_ignored() {
        let store = Arc::new(crate::course_progress::FakeCourseProgressStore::default());
        let mut marks = crate::erasure::MockMusicDataRepo::new();
        marks.expect_erased_at().returning(|_| Ok(1_000));
        let g = grpc().await;
        let g = g
            .with_course_progress(store.clone())
            .with_erasures(ErasureMarks::new(Arc::new(marks)));
        let complete = |known_erased_at| {
            let mut req = Request::new(RecordCourseCompletionRequest {
                course_id: "c1".into(),
                known_erased_at,
            });
            req.extensions_mut().insert(AuthIdentity {
                user_id: "u1".into(),
                ..Default::default()
            });
            req
        };

        let old = g.record_course_completion(complete(0)).await.unwrap();
        assert!(!old.into_inner().newly_completed);
        assert!(store.list("u1").await.unwrap().is_empty());

        let new = g.record_course_completion(complete(1_000)).await.unwrap();
        assert!(new.into_inner().newly_completed);
        assert_eq!(store.list("u1").await.unwrap().len(), 1);
    }

    /// The same for the piece of a lesson (change: add-music-piece-lessons).
    #[tokio::test]
    async fn a_piece_result_from_before_an_erasure_is_acknowledged_and_ignored() {
        let store = Arc::new(crate::course_progress::FakeCourseProgressStore::default());
        let mut marks = crate::erasure::MockMusicDataRepo::new();
        marks.expect_erased_at().returning(|_| Ok(1_000));
        let g = grpc()
            .await
            .with_course_progress(store.clone())
            .with_erasures(ErasureMarks::new(Arc::new(marks)));
        let result = |known_erased_at| {
            authed(
                RecordCoursePieceResultRequest {
                    course_id: "c1".into(),
                    passed: true,
                    sync_pct: 84.0,
                    known_erased_at,
                },
                "u1",
            )
        };

        let old = g.record_course_piece_result(result(0)).await.unwrap();
        assert!(!old.into_inner().newly_passed);
        assert!(store.list("u1").await.unwrap().is_empty());

        let new = g.record_course_piece_result(result(1_000)).await.unwrap();
        assert!(new.into_inner().newly_passed);
        assert_eq!(store.list("u1").await.unwrap().len(), 1);
    }

    #[tokio::test]
    async fn a_catalogue_result_carries_its_measures_and_never_a_zero() {
        let (g, _, _) = grpc_with_details(true).await;
        let hits = g
            .search_catalog(authed(
                SearchCatalogRequest {
                    limit: 50,
                    ..Default::default()
                },
                "u1",
            ))
            .await
            .unwrap()
            .into_inner()
            .hits;
        let of = |id: &str| hits.iter().find(|h| h.id == id).unwrap().measure_count;
        assert_eq!(of(DEBUSSY), Some(72));
        assert_eq!(of(SATIE), None);
    }
}
