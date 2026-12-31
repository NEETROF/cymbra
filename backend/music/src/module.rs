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

//! The user-upload business logic (design 2b / 4 / 9).
//!
//! Every upload is: **check client inputs → quota → re-validate & re-derive the
//! bytes (never trusting the client) → store canonical bytes → persist an
//! owner-attributed record**. Descriptive metadata comes from the server's own
//! parse; a client-supplied fallback title/composer is used ONLY when the file
//! itself carries none (a parsed value always wins — no spoofing). The client
//! otherwise supplies bytes + level + the rights attestation. Reads, deletes and
//! the quota count are all owner-scoped.

use std::collections::HashMap;
use std::sync::Arc;

use cymbra_musicxml_core::{ScoreSummary, SearchQuery, mxl, normalize_text, validate};
use cymbra_platform::{AppError, Result};
use cymbra_storage::{ObjectStorage, StorageError};
use sha2::{Digest, Sha256};

use crate::catalog_daily_access::{AccessState, CatalogDailyAccess, OpenDecision};
use crate::catalog_edit::{CurrentMeta, MetadataChanges, plan_edit};
use crate::catalog_names::LocalizedName;
use crate::catalog_search::{
    CatalogHit, CatalogQuery, CatalogSearchParams, CatalogSearchRepo, is_community_rateable,
};
use crate::composer_suggestions::{self, ComposerSuggestion};
use crate::content_report::{ContentReportRepo, ReportTarget, validate as validate_report};
use crate::curation_rewards::CurationRewardsSink;
use crate::offline_secret::{FakeOfflineSecretRepo, OfflineSecretRepo, generate_offline_secret};
use crate::repo::{CatalogEntry, ScoreFacets, ScoreMeta};
use crate::score_rating::{
    RatingAggregate, RatingConfig, ScoreRatingRepo, UserRating, Verdict, is_flagged_for_review,
};
use crate::user_collections::{Collection, UserCollectionRepo};
use crate::user_library::UserLibraryRepo;
use crate::user_score_admin::{Takedown, UserScoreAdminRepo};
use crate::user_scores::{UserScore, UserScoreRepo};

const LEVELS: [&str; 3] = ["beginner", "intermediate", "advanced"];
/// The rights basis under which a score is imported for the owner's own use only
/// (change: add-private-score-catalog). Structurally unshareable: [`MusicModule::propose`]
/// refuses a score stored under it, reading THIS stored value rather than the
/// proposal's own licence declaration, so a permissive declaration cannot launder a
/// personal-use import into the public catalog.
pub const PRIVATE_USE_BASIS: &str = "private_use";

/// Longest collection name accepted. Names are user data, but an unbounded one is
/// abuse, not a name; refused in the module so the app gets a typed error.
const COLLECTION_NAME_MAX: usize = 80;

/// Server cap on one takedown-search page, so a privileged lookup cannot be turned
/// into a bulk export of everyone's private library.
const TAKEDOWN_SEARCH_MAX_LIMIT: i64 = 50;

const RIGHTS_BASES: [&str; 3] = ["own_work", "public_domain", PRIVATE_USE_BASIS];

/// The allowed moderation statuses for the privileged search filter (change:
/// add-score-moderation-gating). A caller-supplied status outside this set is
/// rejected before the query runs.
const MODERATION_STATUSES: [&str; 3] = ["pending", "accepted", "rejected"];

/// Server maximum page size for catalog search — a caller-supplied limit is
/// clamped to `[1, SEARCH_MAX_LIMIT]` so one request can never scan the corpus.
const SEARCH_MAX_LIMIT: i64 = 50;

/// Valid note-value denominators for the rhythmic-granularity filter
/// (`4`=quarter … `128`=128th).
const NOTE_VALUE_DENOMINATORS: [i16; 8] = [1, 2, 4, 8, 16, 32, 64, 128];

/// The caller-supplied part of an upload (identity comes separately, from auth).
pub struct UploadInput {
    pub data: Vec<u8>,
    pub filename: String,
    pub level: String,
    pub rights_basis: String,
    pub rights_ack: bool,
    /// Fallback title/composer — used ONLY when the parsed file has none
    /// (design 2b): a parsed value always wins, so these cannot override or spoof
    /// real metadata.
    pub fallback_title: Option<String>,
    pub fallback_composer: Option<String>,
}

/// Trim, drop-if-empty, and cap a client-supplied fallback string.
fn clean_fallback(s: Option<String>) -> Option<String> {
    s.map(|v| v.trim().chars().take(200).collect::<String>())
        .filter(|v| !v.is_empty())
}

/// The bytes of a score plus its content hash (ETag), as served by the byte-fetch
/// paths (change: add-offline-score-cache). On a conditional fetch whose supplied
/// hash still matches, `unchanged` is `true` and `data` is intentionally empty so
/// the caller keeps its cached copy.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScoreBytes {
    /// The canonical MusicXML bytes; empty when `unchanged`.
    pub data: Vec<u8>,
    /// The stored content hash of those bytes (the ETag), echoed for the client's
    /// freshness/integrity cache.
    pub etag: String,
    /// `true` when the caller's `if_none_match` matched the stored hash — `data` is
    /// omitted and the caller reuses its cached bytes.
    pub unchanged: bool,
}

/// Per-plan score quotas (change: add-premium-subscription), resolved **per
/// request**: the rolling upload quota and the private-library cap, for the free
/// plan and for a plan granting the `scores.extended_quotas` unlock.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ScoreQuotas {
    pub upload_max: u32,
    pub upload_window_days: u32,
    /// `None` = no library cap.
    pub library_max: Option<i64>,
}

/// Where the score module reads its per-plan quotas (runtime config in
/// production, fixed values in tests).
#[cfg_attr(test, mockall::automock)]
pub trait ScoreQuotaSource: Send + Sync {
    fn score_quotas(&self, extended: bool) -> ScoreQuotas;
}

/// Fixed quotas: `free` = the constructor's values (today's behaviour),
/// `premium` = the design defaults.
#[derive(Debug, Clone, Copy)]
pub struct FixedScoreQuotas {
    pub free: ScoreQuotas,
    pub premium: ScoreQuotas,
}

impl ScoreQuotaSource for FixedScoreQuotas {
    fn score_quotas(&self, extended: bool) -> ScoreQuotas {
        if extended { self.premium } else { self.free }
    }
}

/// User-upload logic + catalog search / saved library / score ratings, over
/// owner-scoped repos, the public-catalog read port, and the object store.
pub struct ScoreModule {
    repo: Arc<dyn UserScoreRepo>,
    catalog: Arc<dyn CatalogSearchRepo>,
    library: Arc<dyn UserLibraryRepo>,
    ratings: Arc<dyn ScoreRatingRepo>,
    storage: Arc<dyn ObjectStorage>,
    max_bytes: usize,
    /// Hybrid re-review thresholds (change: add-app-score-rating, design D4).
    /// Defaults to N=5, T=2.0; overridable via [`Self::with_rating_config`].
    rating_config: RatingConfig,
    /// User directory, used to resolve a proposer's pseudo/visibility for attribution
    /// (change: add-score-catalog-proposal). `None` until wired via [`Self::with_user`];
    /// when unset, reads carry no resolved names and propose still works (attribution is
    /// best-effort).
    user: Option<Arc<dyn cymbra_user_port::UserPort>>,
    /// Curation-rewards producer seam (change: add-curation-rewards). `None` leaves
    /// ratings/moderation fully functional with no points awarded (design Rollback);
    /// wired via [`Self::with_rewards`]. The rating path records engagement + awards
    /// coverage through it; the moderation path settles honesty through it.
    rewards: Option<Arc<dyn CurationRewardsSink>>,
    /// In-app content-report intake (change: add-content-reporting). `None` ⇒
    /// `ReportContent` refuses with `FailedPrecondition` rather than silently
    /// accepting a report nobody will ever read — a reporting button that drops
    /// reports on the floor is worse than none. Wired via [`Self::with_reports`].
    reports: Option<Arc<dyn ContentReportRepo>>,
    /// Per-user offline-cache secret store (change: add-offline-score-cache).
    /// Defaults to an in-memory fake so existing call sites and tests are
    /// unaffected; **production MUST override it** via [`Self::with_offline_secrets`]
    /// with the Postgres-backed store, or the secret won't persist across restarts.
    offline_secrets: Arc<dyn OfflineSecretRepo>,
    /// The freemium daily-access gate on catalog player-opens (change:
    /// add-score-daily-access-rewards). `None` = no gate at all (tests, or a
    /// deployment without it): every open serves as before. Wired via
    /// [`Self::with_daily_access`]; even when wired, the gate is OFF until its
    /// flag is on.
    daily_access: Option<Arc<CatalogDailyAccess>>,
    /// Cross-owner admin surface over private scores — notice-and-takedown
    /// (change: add-private-score-catalog). `None` ⇒ the takedown RPCs refuse; the
    /// rest of the module is unaffected. Wired via [`Self::with_score_admin`].
    score_admin: Option<Arc<dyn UserScoreAdminRepo>>,
    /// Private-library collections (change: add-private-score-catalog). `None` ⇒ the
    /// collection surface is inert: every method refuses with `Unavailable` and the
    /// library lists unfiltered, exactly as before this change. Wired via
    /// [`Self::with_collections`].
    collections: Option<Arc<dyn UserCollectionRepo>>,
    /// Effective-plan source (change: add-premium-subscription): a plan granting
    /// `scores.extended_quotas` gets the premium upload quota / library cap. `None`
    /// ⇒ everyone is `free`.
    plans: Option<Arc<dyn cymbra_plans::PlanSource>>,
    /// Per-plan quotas; defaults to the constructor's values for free and the
    /// design defaults for premium; the server overrides with the flag-backed source.
    score_quotas: Arc<dyn ScoreQuotaSource>,
    /// The shared flag service (change: add-drums-access), read from the hot
    /// in-memory store like `notifications/src/dispatch.rs`. `None` = unwired ⇒
    /// the drum gate fails closed for everyone.
    flags: Option<Arc<cymbra_feature_flags::FlagService>>,
}

/// The drum-eligibility seam for surfaces that do not hold the score module
/// (change: add-drums-access): the HTTP preview route and the leaderboard RPCs
/// (change: add-drum-scoring) resolve the caller's drum audience through the same
/// module predicate the score RPCs use, so no second implementation can drift.
///
/// `#[automock]`ed (the rust-testing default) so a call site can be proved to
/// consult it — a predicate tested in isolation proves nothing about its callers.
#[cfg_attr(test, mockall::automock)]
#[async_trait::async_trait]
pub trait DrumsEligibility: Send + Sync {
    /// Whether the drum feature is in effect for this caller.
    async fn eligible_for_percussion(&self, user_id: &str, staff: bool) -> bool;
}

#[async_trait::async_trait]
impl DrumsEligibility for ScoreModule {
    async fn eligible_for_percussion(&self, user_id: &str, staff: bool) -> bool {
        self.caller_may_see_percussion(user_id, staff).await
    }
}

/// Who is opening a catalog piece in the player (change: add-score-daily-access-
/// rewards) — the identity facts the gate needs, resolved by the gRPC layer.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PlayerCaller {
    pub user_id: String,
    /// A moderator/admin may open a score in any moderation status.
    pub allow_unvalidated: bool,
    /// Outside the daily quota: back-office audience or music-scope moderator/admin.
    pub exempt_from_quota: bool,
    /// Holds a staff role (a `staff_only` rollout of the gate reaches them first).
    pub staff: bool,
    /// The drum feature is in effect for this caller (change: add-drums-access),
    /// resolved by the gRPC layer from identity + memberships, never the request.
    pub eligible_for_percussion: bool,
}

impl PlayerCaller {
    /// A plain signed-in player (tests): quota'd, accepted-only.
    pub fn regular(user_id: &str) -> Self {
        Self {
            user_id: user_id.to_string(),
            allow_unvalidated: false,
            exempt_from_quota: false,
            staff: false,
            eligible_for_percussion: false,
        }
    }

    /// A moderator/admin (tests): any status, outside the quota.
    pub fn privileged(user_id: &str) -> Self {
        Self {
            user_id: user_id.to_string(),
            allow_unvalidated: true,
            exempt_from_quota: true,
            staff: true,
            // Tests construct staff directly; the real path resolves this
            // through the flag, so a privileged test caller is NOT eligible
            // unless the test says so.
            eligible_for_percussion: false,
        }
    }
}

/// What a piece is called: its original title and, for a catalogue score, its names in
/// the app's languages (change: extend-music-list-details).
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct PieceName {
    pub title: Option<String>,
    pub localized: Vec<LocalizedName>,
}

/// The outcome of a catalog player-open (change: add-score-daily-access-rewards).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PlayerOpen {
    /// The bytes (empty + `unchanged=false` when `locked`).
    pub bytes: ScoreBytes,
    /// The caller's daily-access state; `None` when no gate is wired.
    pub access: Option<AccessState>,
}

impl PlayerOpen {
    /// The piece was refused by the daily quota.
    pub fn locked(&self) -> bool {
        self.access.as_ref().is_some_and(|a| a.locked)
    }
}

/// The `drums.enabled` default the drum gate evaluates with (change:
/// graduate-drums-from-beta): on — every player — and equal to the registry's.
const DRUMS_DEFAULT: bool = true;

impl ScoreModule {
    #[allow(clippy::too_many_arguments)]
    pub fn new(
        repo: Arc<dyn UserScoreRepo>,
        catalog: Arc<dyn CatalogSearchRepo>,
        library: Arc<dyn UserLibraryRepo>,
        ratings: Arc<dyn ScoreRatingRepo>,
        storage: Arc<dyn ObjectStorage>,
        quota_max: u32,
        quota_window_days: u32,
        max_bytes: usize,
    ) -> Self {
        Self {
            repo,
            catalog,
            library,
            ratings,
            storage,
            max_bytes,
            rating_config: RatingConfig::default(),
            user: None,
            rewards: None,
            reports: None,
            offline_secrets: Arc::new(FakeOfflineSecretRepo::default()),
            daily_access: None,
            collections: None,
            score_admin: None,
            plans: None,
            flags: None,
            score_quotas: Arc::new(FixedScoreQuotas {
                free: ScoreQuotas {
                    upload_max: quota_max,
                    upload_window_days: quota_window_days,
                    library_max: None,
                },
                premium: ScoreQuotas {
                    upload_max: quota_max.max(50),
                    upload_window_days: quota_window_days,
                    library_max: None,
                },
            }),
        }
    }

    /// Wire the plan seam (change: add-premium-subscription).
    /// Wire the privileged takedown surface (change: add-private-score-catalog).
    pub fn with_score_admin(mut self, admin: Arc<dyn UserScoreAdminRepo>) -> Self {
        self.score_admin = Some(admin);
        self
    }

    /// Wire the private-library collections store (change: add-private-score-catalog).
    pub fn with_collections(mut self, collections: Arc<dyn UserCollectionRepo>) -> Self {
        self.collections = Some(collections);
        self
    }

    pub fn with_plans(mut self, plans: Arc<dyn cymbra_plans::PlanSource>) -> Self {
        self.plans = Some(plans);
        self
    }

    /// Wire the shared flag service (change: add-drums-access) — the drum gate
    /// stays closed for everyone until it is.
    pub fn with_flags(mut self, flags: Arc<cymbra_feature_flags::FlagService>) -> Self {
        self.flags = Some(flags);
        self
    }

    /// The drum-audience predicate (changes: add-drums-access,
    /// graduate-drums-from-beta): whether the drum feature is in effect for this
    /// caller, resolved through the declared `drums.enabled` flag. The feature is
    /// open to every player — the flag **defaults on** and is the kill-switch: a
    /// global off override hides the drums from everyone, staff included. An
    /// unreachable flag store keeps the last-known value, else the default (on);
    /// an **unwired** flag service is a deployment defect and stays closed.
    /// Memberships are still passed to the evaluation so the flag keeps honouring
    /// any rollout scope an operator sets, but none is required any more. Never
    /// influenced by any request field.
    ///
    /// Mirrors `notifications/src/dispatch.rs`: the flag read hits the hot
    /// in-memory store, and every unreadable value resolves to disabled.
    pub async fn caller_may_see_percussion(&self, user_id: &str, staff: bool) -> bool {
        let Some(flags) = self.flags.as_ref() else {
            return false; // unwired ⇒ closed, for staff too
        };
        let mut ctx = cymbra_feature_flags::EvalContext {
            app: "music".to_string(),
            staff,
            premium: false,
            betas: Default::default(),
        };
        if let Some(plans) = self.plans.as_ref() {
            match plans.snapshot(user_id, cymbra_platform::MUSIC_SCOPE).await {
                Ok(s) => {
                    ctx = ctx.with_plan(s.plan == cymbra_plans::Plan::Premium, s.beta_keys());
                }
                Err(e) => {
                    // Unresolvable memberships: treated as none — only staff
                    // retain the feature.
                    tracing::warn!(error = %e,
                        "drum gate: plan snapshot failed; caller treated as holding no memberships");
                }
            }
        }
        // The default passed here IS the one applied when no override reaches
        // the caller — `FlagService::bool` does not read the registry's — so it
        // must match the registry's `drums.enabled` default (pinned by a test).
        flags.bool(
            cymbra_feature_flags::registry::DRUMS_ENABLED,
            DRUMS_DEFAULT,
            &ctx,
        )
    }

    /// Override the per-plan quota source (the server's flag-backed one; tests).
    pub fn with_score_quotas(mut self, quotas: Arc<dyn ScoreQuotaSource>) -> Self {
        self.score_quotas = quotas;
        self
    }

    /// Whether the caller's effective plan grants the extended score quotas —
    /// `false` when plans are not wired or the read fails (never grant on error).
    async fn plan_extends_quotas(&self, user_id: &str) -> bool {
        match self.plans.as_ref() {
            None => false,
            Some(p) => match p.snapshot(user_id, cymbra_platform::MUSIC_SCOPE).await {
                Ok(s) => s.grants(cymbra_plans::Unlock::ScoresExtendedQuotas),
                Err(e) => {
                    tracing::warn!(error = %e, "plan snapshot failed; quotas treat caller as free");
                    false
                }
            },
        }
    }

    /// Wire the freemium daily-access gate (change: add-score-daily-access-rewards).
    /// The server sets this; tests opt in with a fake-backed gate.
    pub fn with_daily_access(mut self, gate: Arc<CatalogDailyAccess>) -> Self {
        self.daily_access = Some(gate);
        self
    }

    /// Wire the curation-rewards seam (change: add-curation-rewards). The server
    /// sets this; tests opt in with a fake. When unset, rating/moderation still
    /// work and award nothing.
    pub fn with_rewards(mut self, rewards: Arc<dyn CurationRewardsSink>) -> Self {
        self.rewards = Some(rewards);
        self
    }

    /// Wire the content-report intake (change: add-content-reporting). The server
    /// sets this; tests opt in with [`crate::FakeContentReportRepo`]. When unset,
    /// `report_content` refuses instead of dropping reports.
    pub fn with_reports(mut self, reports: Arc<dyn ContentReportRepo>) -> Self {
        self.reports = Some(reports);
        self
    }

    /// Override the hybrid re-review thresholds (design D4). Defaults to N=5,
    /// T=2.0 when unset; used to exercise the flag at a small `min_count` in tests
    /// without seeding a full quorum of ratings.
    pub fn with_rating_config(mut self, cfg: RatingConfig) -> Self {
        self.rating_config = cfg;
        self
    }

    /// Wire the user directory used to resolve proposer attribution (change:
    /// add-score-catalog-proposal). The server sets this; tests opt in with a mock.
    pub fn with_user(mut self, user: Arc<dyn cymbra_user_port::UserPort>) -> Self {
        self.user = Some(user);
        self
    }

    /// Wire the persistent per-user offline-cache secret store (change:
    /// add-offline-score-cache). Production passes the Postgres-backed
    /// `PgOfflineSecretRepo`; the default is an in-memory fake.
    pub fn with_offline_secrets(mut self, secrets: Arc<dyn OfflineSecretRepo>) -> Self {
        self.offline_secrets = secrets;
        self
    }

    /// Validate, re-derive, enforce the quota, store, and persist. Returns the
    /// stored record. `owner_id` is the authenticated caller.
    pub async fn upload(
        &self,
        owner_id: &str,
        input: UploadInput,
        eligible_for_percussion: bool,
    ) -> Result<UserScore> {
        // 1. Client inputs the server owns the truth of (design 2b).
        if !input.rights_ack {
            return Err(AppError::InvalidArgument(
                "rights acknowledgement is required".into(),
            ));
        }
        if !LEVELS.contains(&input.level.as_str()) {
            return Err(AppError::InvalidArgument(format!(
                "unknown level {:?}",
                input.level
            )));
        }
        if !RIGHTS_BASES.contains(&input.rights_basis.as_str()) {
            return Err(AppError::InvalidArgument(format!(
                "unknown rights basis {:?}",
                input.rights_basis
            )));
        }
        if input.data.len() > self.max_bytes {
            return Err(AppError::InvalidArgument("file is too large".into()));
        }

        // 2. Quotas — before any validation/storage work (design 9), resolved per
        //    request from the caller's plan (change: add-premium-subscription). The
        //    refusal tells the app whether a higher plan raises the limit
        //    (`upgrade_raises_limit`), so the surface can upsell.
        let extended = self.plan_extends_quotas(owner_id).await;
        let quotas = self.score_quotas.score_quotas(extended);
        let raised = self.score_quotas.score_quotas(true);
        let recent = self
            .repo
            .count_recent(owner_id, quotas.upload_window_days)
            .await?;
        if recent >= quotas.upload_max as i64 {
            return Err(AppError::ResourceExhausted(format!(
                "upload quota reached ({} per {} days); upgrade_raises_limit={}",
                quotas.upload_max,
                quotas.upload_window_days,
                raised.upload_max > quotas.upload_max
            )));
        }
        if let Some(cap) = quotas.library_max {
            let held = self.repo.count_library(owner_id).await?;
            if held >= cap {
                return Err(AppError::ResourceExhausted(format!(
                    "private library full ({cap} scores); upgrade_raises_limit={}",
                    raised.library_max.is_none_or(|max| max > cap)
                )));
            }
        }

        // 3. Re-validate the received bytes and re-derive metadata (never trust
        //    the client's parse). The summary IS the stored metadata.
        let summary: ScoreSummary = validate(&input.data).map_err(|r| {
            AppError::InvalidArgument(format!("invalid score ({}): {}", r.code(), r))
        })?;
        // A percussion upload requires the drum audience (change:
        // add-drums-access). This is an ACCEPT path — the caller holds the
        // file, so a not-found would be incoherent: a typed refusal the app
        // maps to a localised reason. The stable code is the message prefix.
        if summary.instrument == cymbra_musicxml_core::InstrumentKind::Percussion
            && !eligible_for_percussion
        {
            return Err(AppError::PermissionDenied(
                "drums_not_available: percussion uploads require the drum feature".into(),
            ));
        }

        // 3b. Fallback title/composer: fill only what the file itself lacks; a
        //     parsed value always wins (design 2b). Re-derive the search keys from
        //     the effective title/composer so they stay consistent.
        let title = summary
            .title
            .clone()
            .or_else(|| clean_fallback(input.fallback_title));
        let composer = summary
            .composer
            .clone()
            .or_else(|| clean_fallback(input.fallback_composer));

        // A title is mandatory: reject a file with no `<work-title>` and no
        // fallback rather than storing an untitled score (the client gates this
        // too, but the server is the real guard — design 2b).
        if title.is_none() {
            return Err(AppError::InvalidArgument("a title is required".into()));
        }

        let title_norm = title.as_deref().map(cymbra_musicxml_core::normalize_text);
        let composer_norm = composer
            .as_deref()
            .map(cymbra_musicxml_core::normalize_text)
            .unwrap_or_default();
        let work_key = format!(
            "{}::{}",
            composer_norm,
            title_norm.clone().unwrap_or_default()
        );

        // 4. Canonical bytes = the decoded MusicXML (so a re-zip of the same piece
        //    dedups); the read path decodes `.mxl` transparently, so we store the
        //    plain XML. sha256 over the canonical form is the per-owner dedup key.
        let canonical = decode_canonical(&input.data)?;
        let sha = sha256_hex(&canonical);

        // 4b. Derive the musical facets from the canonical parse (same as the
        //     crawler does for the catalog), so uploads carry them too. A parse
        //     failure here is impossible after `validate`, but default rather than
        //     abort if it somehow occurs.
        let core_facets = cymbra_musicxml_core::parse(&canonical)
            .map(|doc| cymbra_musicxml_core::ScoreFacets::from_document(&doc))
            .unwrap_or_default();
        let facets = ScoreFacets::from_core(&core_facets);

        // 5. Store the object, then persist the row (design 4: object before row;
        //    an orphaned object is invisible/reclaimable, a dangling row is not).
        let id = uuid::Uuid::now_v7().to_string();
        let object_key = format!("user-scores/{owner_id}/{id}.musicxml");
        self.storage
            .put(&object_key, canonical)
            .await
            .map_err(|e| AppError::Internal(anyhow::anyhow!("store score: {e}")))?;

        let record = UserScore {
            id,
            owner_id: owner_id.to_string(),
            level: input.level,
            rights_basis: input.rights_basis,
            rights_ack: true,
            sha256: sha,
            size_bytes: input.data.len() as i64,
            object_key: object_key.clone(),
            created_at: now_unix(),
            favorite: true,            // a new upload lands in the caller's favorites
            proposed_catalog_id: None, // not proposed until the owner opts in
            meta: ScoreMeta {
                title,
                composer,
                title_norm,
                work_key,
                key_fifths: summary.key_fifths,
                time_sig: summary.time_sig,
                measure_count: summary.measure_count as i32,
                instrument: crate::repo::Instrument::from_core(summary.instrument),
                facets,
            },
        };

        if let Err(e) = self.repo.insert(&record).await {
            // Row write lost the race (e.g. a duplicate): reclaim the object we
            // just wrote so it does not linger as an orphan.
            let _ = self.storage.delete(&object_key).await;
            return Err(e);
        }
        Ok(record)
    }

    /// The caller's own contributed scores, newest first.
    pub async fn list(&self, owner_id: &str) -> Result<Vec<UserScore>> {
        self.repo.list_by_owner(owner_id).await
    }

    /// The caller's remaining upload allowance in the current rolling window
    /// (change: add-private-score-catalog), resolved through the SAME plan-based
    /// quota the upload path enforces — so a batch import can say up front how many
    /// of the selected files can land, instead of discovering it file by file.
    /// Returns `(remaining, max, window_days, upgrade_raises_limit)`.
    pub async fn upload_allowance(&self, owner_id: &str) -> Result<(u32, u32, u32, bool)> {
        let extended = self.plan_extends_quotas(owner_id).await;
        let quotas = self.score_quotas.score_quotas(extended);
        let used = self
            .repo
            .count_recent(owner_id, quotas.upload_window_days)
            .await?;
        let remaining = (quotas.upload_max as i64 - used).max(0) as u32;
        Ok((
            remaining,
            quotas.upload_max,
            quotas.upload_window_days,
            self.score_quotas.score_quotas(true).upload_max > quotas.upload_max,
        ))
    }

    // --- private-library collections (change: add-private-score-catalog) ------

    /// The wired collections store, or a configuration error. Every collection
    /// method goes through here so an unwired deployment refuses loudly instead of
    /// silently pretending the caller has none.
    fn collections(&self) -> Result<&Arc<dyn UserCollectionRepo>> {
        self.collections
            .as_ref()
            .ok_or_else(|| AppError::Config("collections store not wired".into()))
    }

    /// Trim and validate a caller-supplied collection name. Names are user data —
    /// never localised, never normalised beyond trimming — but an empty or absurdly
    /// long one is refused here rather than at the DB constraint, so the app gets a
    /// typed error it can localise.
    fn collection_name(name: &str) -> Result<String> {
        let name = name.trim();
        if name.is_empty() {
            return Err(AppError::InvalidArgument(
                "a collection name is required".into(),
            ));
        }
        if name.chars().count() > COLLECTION_NAME_MAX {
            return Err(AppError::InvalidArgument(format!(
                "a collection name is at most {COLLECTION_NAME_MAX} characters"
            )));
        }
        Ok(name.to_string())
    }

    /// Create a collection for the caller. A case-insensitive name they already use
    /// is an `AlreadyExists` the app localises ("you already have a collection
    /// called…"), never a raw constraint violation.
    pub async fn create_collection(&self, owner_id: &str, name: &str) -> Result<Collection> {
        let c = Collection {
            id: uuid::Uuid::now_v7().to_string(),
            owner_id: owner_id.to_string(),
            name: Self::collection_name(name)?,
            created_at: now_unix(),
        };
        self.collections()?.create(&c).await?;
        Ok(c)
    }

    /// Rename one of the caller's collections.
    pub async fn rename_collection(&self, owner_id: &str, id: &str, name: &str) -> Result<()> {
        let name = Self::collection_name(name)?;
        self.collections()?.rename(id, owner_id, &name).await
    }

    /// Delete one of the caller's collections. Its memberships go with it; **no
    /// score is deleted or altered**.
    pub async fn delete_collection(&self, owner_id: &str, id: &str) -> Result<()> {
        self.collections()?.delete(id, owner_id).await
    }

    /// The caller's collections, newest first.
    pub async fn list_collections(&self, owner_id: &str) -> Result<Vec<Collection>> {
        self.collections()?.list(owner_id).await
    }

    /// Add one of the caller's scores to one of their collections. Idempotent; the
    /// repo refuses unless BOTH sides are theirs.
    pub async fn add_to_collection(
        &self,
        owner_id: &str,
        collection_id: &str,
        score_id: &str,
    ) -> Result<()> {
        self.collections()?
            .add_item(collection_id, score_id, owner_id)
            .await
    }

    /// Remove a score from one of the caller's collections. Idempotent.
    pub async fn remove_from_collection(
        &self,
        owner_id: &str,
        collection_id: &str,
        score_id: &str,
    ) -> Result<()> {
        self.collections()?
            .remove_item(collection_id, score_id, owner_id)
            .await
    }

    /// File a piece of the public catalogue in one of the caller's collections (change:
    /// restyle-music-app). It does not become a favourite. A piece the caller cannot see
    /// is refused as an unknown one, exactly like saving it.
    pub async fn file_catalog_score(
        &self,
        owner_id: &str,
        collection_id: &str,
        catalog_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<()> {
        let collections = self.collections()?;
        self.guard_visible_catalog(catalog_id, eligible_for_percussion)
            .await?;
        collections
            .add_catalog_item(collection_id, catalog_id, owner_id)
            .await
    }

    /// Take a catalogue piece out of one of the caller's collections. Idempotent, and
    /// open to a piece that is no longer visible.
    pub async fn unfile_catalog_score(
        &self,
        owner_id: &str,
        collection_id: &str,
        catalog_id: &str,
    ) -> Result<()> {
        self.collections()?
            .remove_catalog_item(collection_id, catalog_id, owner_id)
            .await
    }

    /// The caller's filed catalogue pieces and the collections each is in, last filed
    /// first. A piece the caller cannot see any more is left out; its filing is kept.
    pub async fn list_filed_catalog_scores(
        &self,
        owner_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<(Vec<CatalogHit>, HashMap<String, Vec<String>>)> {
        let mut ids: Vec<String> = Vec::new();
        let mut filed: HashMap<String, Vec<String>> = HashMap::new();
        for (piece, collection) in self
            .collections()?
            .list_catalog_memberships(owner_id)
            .await?
        {
            let of_piece = filed.entry(piece.clone()).or_default();
            if of_piece.is_empty() {
                ids.push(piece);
            }
            of_piece.push(collection);
        }
        let hits = self.visible_hits(&ids, eligible_for_percussion).await?;
        Ok((hits, filed))
    }

    /// The caller's scores in one collection, in the collection's own
    /// newest-added-first order. Built by intersecting the collection's ids with the
    /// owner's own scores, so a membership that outlived its score (or was never
    /// theirs) simply does not appear — the listing can never widen ownership.
    pub async fn list_in_collection(
        &self,
        owner_id: &str,
        collection_id: &str,
    ) -> Result<Vec<UserScore>> {
        let ids = self
            .collections()?
            .list_score_ids(collection_id, owner_id)
            .await?;
        let mut mine = self.repo.list_by_owner(owner_id).await?;
        Ok(ids
            .iter()
            .filter_map(|id| {
                mine.iter()
                    .position(|s| &s.id == id)
                    .map(|pos| mine.remove(pos))
            })
            .collect())
    }

    /// The caller's collections holding each of their scores, newest collection first
    /// (change: extend-music-list-details). Empty when collections are not wired: the
    /// list of scores never depends on them.
    pub async fn collection_ids_by_score(
        &self,
        owner_id: &str,
    ) -> Result<HashMap<String, Vec<String>>> {
        let mut out: HashMap<String, Vec<String>> = HashMap::new();
        if let Some(collections) = self.collections.as_ref() {
            for (score, collection) in collections.list_memberships(owner_id).await? {
                out.entry(score).or_default().push(collection);
            }
        }
        Ok(out)
    }

    /// The current names of the pieces in `ids` the caller may see, by id (change:
    /// extend-music-list-details). The catalogue answers under the rule of its own reads
    /// (`accepted` only unless `allow_unvalidated`), the rest are looked up among the
    /// caller's own scores. A piece that is gone, hidden, or percussion for a caller
    /// without the drums is simply missing from the answer.
    pub async fn piece_names(
        &self,
        owner_id: &str,
        ids: &[String],
        allow_unvalidated: bool,
        eligible_for_percussion: bool,
    ) -> Result<HashMap<String, PieceName>> {
        let visible = |i: crate::repo::Instrument| {
            i != crate::repo::Instrument::Percussion || eligible_for_percussion
        };
        let hits = self.catalog.hits_by_ids(ids).await?;
        // Only an uploaded score can be missing from the catalogue under a UUID: a
        // bundled piece has a text id, not worth reading the caller's library for.
        let maybe_own = ids
            .iter()
            .any(|id| uuid::Uuid::parse_str(id).is_ok() && !hits.iter().any(|h| h.id == *id));
        let mut out: HashMap<String, PieceName> = hits
            .into_iter()
            .filter(|h| allow_unvalidated || h.moderation_status.as_deref() == Some("accepted"))
            .filter(|h| visible(h.instrument))
            .map(|h| {
                let name = PieceName {
                    title: h.title,
                    localized: h.names,
                };
                (h.id, name)
            })
            .collect();
        if maybe_own {
            let mine = self.repo.list_by_owner(owner_id).await?;
            out.extend(
                mine.into_iter()
                    .filter(|s| ids.contains(&s.id) && visible(s.meta.instrument))
                    .map(|s| {
                        let name = PieceName {
                            title: s.meta.title,
                            localized: Vec::new(),
                        };
                        (s.id, name)
                    }),
            );
        }
        Ok(out)
    }

    // --- private-score takedown (change: add-private-score-catalog) ----------

    fn score_admin(&self) -> Result<&Arc<dyn UserScoreAdminRepo>> {
        self.score_admin
            .as_ref()
            .ok_or_else(|| AppError::Config("score admin surface not wired".into()))
    }

    /// Find private scores for a takedown notice. At least one criterion is
    /// required: this answers a notice, it is never a corpus browser — an
    /// unfiltered call is refused rather than silently listing everyone's uploads.
    /// The limit is clamped so one request cannot page the whole table.
    pub async fn admin_search_user_scores(
        &self,
        owner_id: Option<&str>,
        title: Option<&str>,
        limit: i64,
        offset: i64,
    ) -> Result<Vec<UserScore>> {
        let owner = owner_id.map(str::trim).filter(|s| !s.is_empty());
        let title = title.map(str::trim).filter(|s| !s.is_empty());
        if owner.is_none() && title.is_none() {
            return Err(AppError::InvalidArgument(
                "an owner id or a title fragment is required".into(),
            ));
        }
        let limit = limit.clamp(1, TAKEDOWN_SEARCH_MAX_LIMIT);
        self.score_admin()?
            .search(owner, title, limit, offset.max(0))
            .await
    }

    /// Remove a private score on an illicit-content notice. Irreversible.
    ///
    /// Order matters and is the point of the method: the audit row is written
    /// **first**, so the record of what was removed and why cannot be lost by a
    /// failure midway; only then does the row go, and last the object (best-effort,
    /// like the owner's own delete — the row is the source of truth).
    pub async fn admin_remove_user_score(
        &self,
        admin_id: &str,
        score_id: &str,
        reason: &str,
    ) -> Result<()> {
        let reason = reason.trim();
        if reason.is_empty() {
            return Err(AppError::InvalidArgument(
                "a takedown reason is required".into(),
            ));
        }
        let admin = self.score_admin()?;
        let score = admin
            .get_any(score_id)
            .await?
            .ok_or_else(|| AppError::NotFound("score not found".into()))?;

        admin
            .record_takedown(&Takedown {
                id: uuid::Uuid::now_v7().to_string(),
                user_score_id: score.id.clone(),
                owner_id: score.owner_id.clone(),
                admin_id: admin_id.to_string(),
                sha256: score.sha256.clone(),
                title: score.meta.title.clone(),
                reason: reason.to_string(),
                created_at: now_unix(),
            })
            .await?;

        if let Some(removed) = admin.delete_any(score_id).await? {
            let _ = self.storage.delete(&removed.object_key).await;
        }
        Ok(())
    }

    /// Favorite / un-favorite one of the caller's own uploads (change:
    /// favorites-home). Un-favoriting hides it from the home but keeps the
    /// upload (still in the hub's "mes partitions").
    pub async fn set_favorite(&self, owner_id: &str, id: &str, favorite: bool) -> Result<()> {
        self.repo.set_favorite(id, owner_id, favorite).await
    }

    /// Delete a score the caller owns: remove the row, then best-effort delete the
    /// object. The row is the source of truth; a failed object delete leaves a
    /// reclaimable orphan (an idempotent cleanup job is wired in task 4.1).
    pub async fn delete(&self, owner_id: &str, id: &str) -> Result<()> {
        let removed = self.repo.delete_owned(id, owner_id).await?;
        let Some(row) = removed else {
            return Err(AppError::NotFound("score not found".into()));
        };
        let _ = self.storage.delete(&row.object_key).await;
        Ok(())
    }

    /// Fetch the bytes of a score the caller owns (for the player), with the stored
    /// content hash as the ETag. When `if_none_match` equals that hash the bytes are
    /// omitted (`unchanged`) so a client with a fresh cache skips the download
    /// (change: add-offline-score-cache). Owner-scoped: a non-owner id is not-found.
    pub async fn get_bytes(
        &self,
        owner_id: &str,
        id: &str,
        if_none_match: Option<&str>,
    ) -> Result<ScoreBytes> {
        let row = self
            .repo
            .get_owned(id, owner_id)
            .await?
            .ok_or_else(|| AppError::NotFound("score not found".into()))?;
        // `user_scores.sha256` is computed over the canonical bytes at upload and the
        // stored object IS those canonical bytes, so the ETag matches what we return.
        let etag = row.sha256.clone();
        if if_none_match.is_some_and(|h| h == etag) {
            return Ok(ScoreBytes {
                data: Vec::new(),
                etag,
                unchanged: true,
            });
        }
        let data = self
            .storage
            .get(&row.object_key)
            .await
            .map_err(|e| AppError::Internal(anyhow::anyhow!("read score: {e}")))?;
        Ok(ScoreBytes {
            data,
            etag,
            unchanged: false,
        })
    }

    /// Get-or-create this user's stable offline-cache secret (change:
    /// add-offline-score-cache). Created with fresh CSPRNG entropy on first request
    /// and returned unchanged thereafter, so the same favorites decrypt across all of
    /// the caller's devices. Owner-scoped: `owner_id` is the authenticated caller.
    pub async fn offline_cache_secret(&self, owner_id: &str) -> Result<Vec<u8>> {
        if let Some(secret) = self.offline_secrets.get(owner_id).await? {
            return Ok(secret);
        }
        // Create-on-first-request. `create_if_absent` is atomic: on a concurrent
        // race the already-stored value wins, so every device converges on one
        // secret rather than clobbering each other.
        let candidate = generate_offline_secret();
        self.offline_secrets
            .create_if_absent(owner_id, &candidate)
            .await
    }

    /// Rotate this user's offline-cache secret to a fresh value (change:
    /// add-offline-score-cache). The kill-switch lever: after rotation the next
    /// request returns a different secret and prior offline caches stop decrypting
    /// once devices re-derive. (Account deletion instead removes the row entirely in
    /// the `purge_user` worker job, which has the same effect.)
    pub async fn rotate_offline_cache_secret(&self, owner_id: &str) -> Result<Vec<u8>> {
        let fresh = generate_offline_secret();
        self.offline_secrets.rotate(owner_id, &fresh).await?;
        Ok(fresh)
    }

    // --- catalog search + saved library (change: score-hub-search) ----------
    // The public catalog is not owner-scoped, but every op requires an
    // authenticated caller (enforced at the gRPC interceptor); save/remove/list
    // are owner-scoped by `owner_id`.

    /// Search the public catalog by free-text (title/composer), an optional
    /// author (composer) filter, and an optional difficulty — all composed
    /// conjunctively. The query/author are split into folded words here so they match
    /// the persisted search text; `level` is validated against the fixed
    /// set; `limit` is clamped to the server maximum.
    pub async fn search_catalog(&self, q: CatalogQuery) -> Result<(Vec<CatalogHit>, i64)> {
        if let Some(l) = q.level.as_deref()
            && !LEVELS.contains(&l)
        {
            return Err(AppError::InvalidArgument(format!("unknown level {l:?}")));
        }
        if let Some(v) = q.facets.max_note_value
            && !NOTE_VALUE_DENOMINATORS.contains(&v)
        {
            return Err(AppError::InvalidArgument(format!(
                "unknown note-value denominator {v}"
            )));
        }
        if let Some(s) = q.facets.staff_count
            && !(1..=2).contains(&s)
        {
            return Err(AppError::InvalidArgument(format!(
                "unknown staff count {s}"
            )));
        }
        // Privileged moderation-status filter: validate the value (the gRPC layer
        // has already authorised the caller). `None` keeps the accepted-only default.
        if let Some(s) = q.moderation_status.as_deref()
            && !MODERATION_STATUSES.contains(&s)
        {
            return Err(AppError::InvalidArgument(format!(
                "unknown moderation status {s:?}"
            )));
        }
        // Validate every sort field against the allow-list; an unknown field is
        // rejected and the query does not run (change: add-moderation-back-office).
        // Privilege of moderation-oriented keys is enforced at the gRPC layer.
        for key in &q.sort {
            if crate::catalog_search::sort_field_privilege(&key.field).is_none() {
                return Err(AppError::InvalidArgument(format!(
                    "unknown sort field {:?}",
                    key.field
                )));
            }
        }
        let params = CatalogSearchParams {
            text: SearchQuery::parse(&q.query),
            // A blank author imposes no filter.
            author: SearchQuery::parse(q.author.as_deref().unwrap_or_default()),
            level: q.level,
            facets: q.facets,
            eligible_for_percussion: q.eligible_for_percussion,
            moderation_status: q.moderation_status,
            review_queue: q.review_queue,
            all_statuses: q.all_statuses,
            source: q.source.filter(|s| !s.is_empty()),
            has_preview: q.has_preview,
            sort: q.sort,
            limit: q.limit.clamp(1, SEARCH_MAX_LIMIT),
            offset: q.offset.max(0),
        };
        self.catalog.search(&params).await
    }

    /// The composers whose name begins with what the player typed (change:
    /// extend-music-catalogue-filters), among the published scores.
    pub async fn suggest_composers(
        &self,
        typed: &str,
        instrument: Option<crate::repo::Instrument>,
        eligible_for_percussion: bool,
    ) -> Result<Vec<ComposerSuggestion>> {
        let words = composer_suggestions::typed_words(typed);
        if words.is_empty() {
            return Ok(Vec::new());
        }
        let spellings = self
            .catalog
            .composer_counts(&words, instrument, eligible_for_percussion)
            .await?;
        Ok(composer_suggestions::suggest(&words, spellings))
    }

    /// Evaluate a catalog score (change: add-moderation-back-office): set its
    /// moderation status and stamp the reviewer + time. Restricted to
    /// moderator/admin at the gRPC layer; here we validate the target status and
    /// treat an unknown score id as not-found. `reviewer_id` is the authenticated
    /// caller. Returns once the single conditional UPDATE has run.
    pub async fn set_moderation_status(
        &self,
        reviewer_id: &str,
        score_id: &str,
        status: &str,
        reason: Option<&str>,
    ) -> Result<()> {
        if !MODERATION_STATUSES.contains(&status) {
            return Err(AppError::InvalidArgument(format!(
                "unknown moderation status {status:?}"
            )));
        }
        // The reason is the rejection motive: keep it only on `rejected`, so accepting
        // or re-queuing clears any stale reason (change: add-score-catalog-proposal).
        let reason = reason
            .map(str::trim)
            .filter(|r| !r.is_empty() && status == "rejected");
        // A score shipped in the app stays visible (change: include-catalogue-scores-in-
        // music). The table refuses it too, for whatever slips between the two.
        if status != "accepted"
            && self
                .catalog
                .hit_by_id(score_id, true)
                .await?
                .is_some_and(|h| h.included)
        {
            return Err(AppError::FailedPrecondition(
                "included_in_app: this score is shipped in the app; an admin must lift the \
                 mark before it can be rejected or re-queued"
                    .into(),
            ));
        }
        let updated = self
            .catalog
            .set_moderation_status(score_id, status, reviewer_id, reason)
            .await?;
        if !updated {
            return Err(AppError::NotFound("catalog score not found".into()));
        }
        // Settle honesty against this moderator decision (change: add-curation-
        // rewards): an accept/reject is a ground truth for every OTHER rater; a
        // re-queue to `pending` is not a truth, so it settles nothing. The deciding
        // moderator's own rating is skipped inside the sink (no self-settlement).
        if let Some(rewards) = &self.rewards {
            match status {
                "accepted" => {
                    rewards
                        .settle_by_moderator(score_id, reviewer_id, true)
                        .await?
                }
                "rejected" => {
                    rewards
                        .settle_by_moderator(score_id, reviewer_id, false)
                        .await?
                }
                _ => {}
            }
        }
        Ok(())
    }

    /// Mark a catalogue score as shipped in the app, or lift the mark (change:
    /// include-catalogue-scores-in-music). Restricted to a music admin at the gRPC
    /// layer. Marking needs an accepted score with a recorded source and a licence the
    /// app may ship; lifting needs a reason. Asking for the state the score is already
    /// in succeeds and logs nothing.
    pub async fn set_included(
        &self,
        admin_id: &str,
        score_id: &str,
        included: bool,
        reason: Option<&str>,
    ) -> Result<()> {
        let reason = reason.map(str::trim).filter(|r| !r.is_empty());
        if !included && reason.is_none() {
            return Err(AppError::InvalidArgument(
                "a reason is required to lift the mark".into(),
            ));
        }
        let hit = self
            .catalog
            .hit_by_id(score_id, true)
            .await?
            .ok_or_else(|| AppError::NotFound("catalog score not found".into()))?;
        if included && hit.moderation_status.as_deref() != Some("accepted") {
            return Err(AppError::FailedPrecondition(
                "not_accepted: only an accepted score can be shipped in the app".into(),
            ));
        }
        if included && (hit.source.trim().is_empty() || !may_ship_in_app(&hit.license)) {
            return Err(AppError::FailedPrecondition(
                "licence_not_shippable: only a public domain, CC0 or CC-BY score with a \
                 recorded source can be shipped in the app"
                    .into(),
            ));
        }
        self.catalog
            .set_included(score_id, admin_id, included, reason)
            .await?;
        Ok(())
    }

    /// Propose one of the caller's private scores to the public catalog (change:
    /// add-score-catalog-proposal) — the ONLY bridge from a private upload into the
    /// moderation review queue. Requires a licence declaration + rights attestation.
    /// Branches on the catalog's content match (`sha256` is unique there): no match →
    /// materialise a fresh row (`accepted` for an admin, else `pending`), attributed to
    /// the proposer; a non-`rejected` match → duplicate (`AlreadyExists`, reporting the
    /// existing id); a `rejected` match → reopen that row (→ `pending`, re-attributed,
    /// reason cleared), requiring a non-empty `resubmission_note` justification.
    /// `proposer_is_admin` comes from the authenticated caller's role (never the body).
    #[allow(clippy::too_many_arguments)]
    pub async fn propose(
        &self,
        owner_id: &str,
        score_id: &str,
        license: &str,
        rights_ack: bool,
        resubmission_note: Option<&str>,
        proposer_is_admin: bool,
        eligible_for_percussion: bool,
    ) -> Result<()> {
        if !rights_ack {
            return Err(AppError::InvalidArgument(
                "rights acknowledgement is required".into(),
            ));
        }
        let license = license.trim();
        if license.is_empty() {
            return Err(AppError::InvalidArgument(
                "a licence declaration is required".into(),
            ));
        }
        let score = self
            .repo
            .get_owned(score_id, owner_id)
            .await?
            .ok_or_else(|| AppError::NotFound("score not found".into()))?;

        // A personal-use import can never reach the public catalog (change:
        // add-private-score-catalog). The decision reads the STORED basis, never the
        // `license` argument above: a proposal carries its own licence declaration, so
        // trusting the payload would let a permissive declaration launder a
        // `private_use` score into the catalog. Refused before any catalog lookup, so
        // no row, no bytes copy and no moderation entry can be created.
        if score.rights_basis == PRIVATE_USE_BASIS {
            return Err(AppError::FailedPrecondition(
                "private_use: a score imported for personal use cannot be proposed".into(),
            ));
        }

        // Proposing a percussion score requires the drum audience (change:
        // add-drums-access): the own-uploads carve-out covers listing, fetching
        // and deleting one's own files — never publishing one.
        if score.meta.instrument == crate::repo::Instrument::Percussion && !eligible_for_percussion
        {
            return Err(AppError::PermissionDenied(
                "drums_not_available: proposing a percussion score requires the drum feature"
                    .into(),
            ));
        }

        match self.catalog.find_by_sha(&score.sha256).await? {
            Some((catalog_id, status)) if status == "rejected" => {
                let note = resubmission_note
                    .map(str::trim)
                    .filter(|n| !n.is_empty())
                    .ok_or_else(|| {
                        AppError::InvalidArgument(
                            "a justification is required to re-propose a rejected score".into(),
                        )
                    })?;
                self.catalog
                    .reopen_rejected(&catalog_id, owner_id, note)
                    .await?;
                self.repo
                    .set_proposed_catalog_id(score_id, owner_id, &catalog_id)
                    .await?;
                Ok(())
            }
            Some((catalog_id, _)) => Err(AppError::AlreadyExists(format!(
                "this score is already in the catalog ({catalog_id})"
            ))),
            None => {
                self.insert_fresh_proposal(owner_id, &score, license, proposer_is_admin)
                    .await
            }
        }
    }

    /// Materialise a brand-new catalog row from a private score (the no-existing-row
    /// branch of [`Self::propose`]): copy the bytes into a catalog object, derive the
    /// provenance, attribute the proposer, and link the private row back.
    async fn insert_fresh_proposal(
        &self,
        owner_id: &str,
        score: &UserScore,
        license: &str,
        proposer_is_admin: bool,
    ) -> Result<()> {
        let bytes = self
            .storage
            .get(&score.object_key)
            .await
            .map_err(|e| AppError::Internal(anyhow::anyhow!("read score: {e}")))?;
        let catalog_id = uuid::Uuid::now_v7().to_string();
        let object_key = format!("catalog/user-proposal/{catalog_id}.musicxml");
        self.storage
            .put(&object_key, bytes)
            .await
            .map_err(|e| AppError::Internal(anyhow::anyhow!("store proposed score: {e}")))?;
        let entry = CatalogEntry {
            id: catalog_id.clone(),
            arranger: None,
            source: "user-proposal".into(),
            source_url: String::new(),
            source_item_id: score.id.clone(),
            license: license.to_string(),
            license_url: None,
            confidence: "unverified".into(),
            sha256: score.sha256.clone(),
            content_fingerprint: score.sha256.clone(),
            origin_format: "music_xml".into(),
            conversion_status: "converted".into(),
            object_key: object_key.clone(),
            size_bytes: score.size_bytes,
            composer_norm: score.meta.composer.as_deref().map(normalize_text),
            language: None,
            voicing: None,
            level: Some(score.level.clone()),
            level_source: Some("manual".into()),
            proposed_by: Some(owner_id.to_string()),
            meta: score.meta.clone(),
        };
        if !self
            .catalog
            .insert_proposed(&entry, proposer_is_admin)
            .await?
        {
            let _ = self.storage.delete(&object_key).await;
            return Err(AppError::AlreadyExists(
                "this score is already in the catalog".into(),
            ));
        }
        self.repo
            .set_proposed_catalog_id(&score.id, owner_id, &catalog_id)
            .await?;
        Ok(())
    }

    /// The caller's contributions with each one's proposal state (change: add-score-
    /// catalog-proposal): every private score plus, when it was proposed, the linked
    /// catalog row's moderation status and (for a `rejected` proposal) the moderator's
    /// reason. A not-proposed score carries `None`/`None`.
    pub async fn list_contributions(
        &self,
        owner_id: &str,
    ) -> Result<Vec<(UserScore, Option<String>, Option<String>)>> {
        let scores = self.repo.list_by_owner(owner_id).await?;
        self.attach_proposal_state(scores).await
    }

    /// The caller's contributions in one of their collections, with the same
    /// proposal-state join as [`Self::list_contributions`] (change:
    /// add-private-score-catalog).
    pub async fn list_contributions_in_collection(
        &self,
        owner_id: &str,
        collection_id: &str,
    ) -> Result<Vec<(UserScore, Option<String>, Option<String>)>> {
        let scores = self.list_in_collection(owner_id, collection_id).await?;
        self.attach_proposal_state(scores).await
    }

    /// Join each score to the moderation state of the catalog row it was proposed to
    /// (`None` when it was never proposed, or its row is gone).
    async fn attach_proposal_state(
        &self,
        scores: Vec<UserScore>,
    ) -> Result<Vec<(UserScore, Option<String>, Option<String>)>> {
        let mut out = Vec::with_capacity(scores.len());
        for s in scores {
            let (status, reason) = match s.proposed_catalog_id.as_deref() {
                Some(cid) => match self.catalog.hit_by_id(cid, true).await? {
                    Some(h) => (h.moderation_status, h.review_reason),
                    None => (None, None),
                },
                None => (None, None),
            };
            out.push((s, status, reason));
        }
        Ok(out)
    }

    /// Fill privileged proposer attribution on hits for a moderator/admin read: resolve
    /// each user-proposed row's `proposed_by` to a display name (any visibility, via the
    /// account directory). Leaves crawler rows untouched. No-op without a wired directory.
    pub async fn attach_review_attribution(&self, hits: &mut [CatalogHit]) {
        let Some(user) = self.user.clone() else {
            return;
        };
        for h in hits.iter_mut() {
            if let Some(pid) = h.proposed_by.clone()
                && let Some(acct) =
                    crate::seam::optional("proposer account", user.get_account(&pid).await)
            {
                h.proposer_display_name = acct.handle.or(acct.display_name);
            }
        }
    }

    /// Sanitise hits for a normal (non-moderator) read: strip every privileged proposer
    /// field, then fill the opt-in public `contributor_credit` — the proposer's public
    /// handle — only for an `accepted`, user-proposed row whose proposer opted into a
    /// public profile (fail-closed: a private/unknown profile resolves as absent).
    pub async fn attach_public_credit(&self, hits: &mut [CatalogHit], today: chrono::NaiveDate) {
        for h in hits.iter_mut() {
            let proposed_by = h.proposed_by.take();
            h.proposer_display_name = None;
            h.review_reason = None;
            h.resubmission_note = None;
            h.contributor_credit = None;
            if h.moderation_status.as_deref() == Some("accepted")
                && let (Some(user), Some(pid)) = (self.user.clone(), proposed_by)
                && let Some(p) = crate::seam::optional(
                    "public contributor credit",
                    user.get_player_profile("public", &pid, today).await,
                )
            {
                h.contributor_credit = p.handle.or(p.display_name);
            }
        }
    }

    /// Edit a public-corpus catalog score's curatorial metadata (change:
    /// add-catalog-metadata-editing). Restricted to moderator/admin at the gRPC layer;
    /// here we resolve the current values, plan + validate the edit (title mandatory,
    /// level enum), and — if anything actually changed — apply it in one transaction
    /// (row + recomputed search keys + audit + provenance). A no-op edit is an idempotent
    /// success; an unknown score id is not-found. `catalog_scores` has no owner, so this
    /// is inherently corpus-only (user uploads live in a separate table and are untouched).
    pub async fn update_catalog_score(
        &self,
        editor_id: &str,
        score_id: &str,
        changes: MetadataChanges,
    ) -> Result<()> {
        let hit = self
            .catalog
            .hit_by_id(score_id, true)
            .await?
            .ok_or_else(|| AppError::NotFound("catalog score not found".into()))?;
        let current = CurrentMeta {
            title: hit.title,
            composer: hit.composer,
            arranger: hit.arranger,
            level: hit.level,
            names: hit.names,
        };
        let plan = plan_edit(&current, &changes)?;
        if plan.changes.is_empty() {
            return Ok(()); // nothing actually changed — idempotent, no audit rows
        }
        if !self
            .catalog
            .apply_metadata_edit(score_id, editor_id, &plan)
            .await?
        {
            return Err(AppError::NotFound("catalog score not found".into()));
        }
        Ok(())
    }

    /// Save a public catalog score to the caller's library. Validates the catalog
    /// id exists first, then records an idempotent owner-scoped save.
    pub async fn save_catalog_score(
        &self,
        owner_id: &str,
        catalog_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<()> {
        self.guard_visible_catalog(catalog_id, eligible_for_percussion)
            .await?;
        self.library.save(owner_id, catalog_id).await
    }

    /// Refuse, as an unknown id, a catalogue piece the caller cannot see.
    async fn guard_visible_catalog(
        &self,
        catalog_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<()> {
        // The drum gate first (change: add-drums-access): saving is an
        // existence oracle, so an ineligible caller gets the unknown-id answer.
        self.guard_catalog_drums(catalog_id, eligible_for_percussion)
            .await?;
        // A normal caller can only save a validated (`accepted`) score — an
        // unvalidated id resolves as absent, matching what search exposes.
        if self.catalog.object_key(catalog_id, false).await?.is_none() {
            return Err(AppError::NotFound("catalog score not found".into()));
        }
        Ok(())
    }

    /// Remove a saved catalog score from the caller's library (idempotent no-op if
    /// it was not saved). Never touches the public catalog entry.
    pub async fn remove_saved_catalog_score(&self, owner_id: &str, catalog_id: &str) -> Result<()> {
        self.library.remove(owner_id, catalog_id).await
    }

    // --- content reports (change: add-content-reporting) --------------------

    /// Record a report against a piece of public content. `reporter_id` is the
    /// authenticated caller — never the body.
    ///
    /// Deliberately does **not** verify that the target exists: a reporter should
    /// be able to flag something that has just been withdrawn or renamed, and a
    /// lookup here would leak whether a given id is in the catalog. The moderator
    /// resolves the target when they triage.
    ///
    /// Returns the report id and whether this call created it — a second report by
    /// the same user against the same target returns the first one's id with
    /// `created == false`, so a double tap is idempotent rather than an error.
    pub async fn report_content(
        &self,
        reporter_id: &str,
        target_kind: &str,
        target_id: &str,
        reason: &str,
        note: Option<&str>,
    ) -> Result<(String, bool)> {
        let Some(reports) = self.reports.as_ref() else {
            return Err(AppError::FailedPrecondition(
                "content reporting is not available".into(),
            ));
        };
        let report = validate_report(target_kind, target_id, reason, note)?;
        let before = reports
            .count_open_for(report.target, &report.target_id)
            .await?;
        let id = reports.insert(reporter_id, &report).await?;
        let after = reports
            .count_open_for(report.target, &report.target_id)
            .await?;
        Ok((id, after > before))
    }

    /// The moderator's open queue, oldest first. Caller authorization is the gRPC
    /// layer's job (scope-matched `music` admin), as everywhere else here.
    pub async fn list_open_reports(&self, limit: i64) -> Result<Vec<crate::ReportRow>> {
        let Some(reports) = self.reports.as_ref() else {
            return Err(AppError::FailedPrecondition(
                "content reporting is not available".into(),
            ));
        };
        reports.list_open(limit.clamp(1, 500)).await
    }

    /// How many open reports stand against one target.
    pub async fn open_report_count(&self, target: ReportTarget, target_id: &str) -> Result<i64> {
        match self.reports.as_ref() {
            Some(reports) => reports.count_open_for(target, target_id).await,
            None => Ok(0),
        }
    }

    // --- score ratings (change: add-app-score-rating) -----------------------

    /// Submit or update the caller's rating of an `accepted` catalog score.
    /// Validates the verdict + optional 1–5 stars, rejects a non-`accepted` or
    /// unknown target (resolved through the accepted-only path, exactly like
    /// [`Self::save_catalog_score`]), upserts the single (user, score) row, and
    /// returns the freshly-recomputed aggregate. `user_id` is the authenticated
    /// caller.
    pub async fn submit_rating(
        &self,
        user_id: &str,
        catalog_id: &str,
        verdict: &str,
        stars: Option<i32>,
        eligible_for_percussion: bool,
    ) -> Result<(RatingAggregate, i64)> {
        // The drum gate first (change: add-drums-access): rating is an
        // existence oracle too.
        self.guard_catalog_drums(catalog_id, eligible_for_percussion)
            .await?;
        let verdict = Verdict::parse(verdict)?;
        let stars = match stars {
            None => None,
            Some(s) if (1..=5).contains(&s) => Some(s as i16),
            Some(s) => {
                return Err(AppError::InvalidArgument(format!(
                    "stars must be between 1 and 5, got {s}"
                )));
            }
        };
        // A `pending` or `accepted` score is rateable (change: rate-pending-scores):
        // the community rates candidates too, so ratings feed the moderation backlog.
        // A `rejected` or unknown id, or a `pending` one from a review-first source,
        // is not rateable → not-found.
        if !self.is_rateable(catalog_id).await? {
            return Err(AppError::NotFound("catalog score not found".into()));
        }
        // Coverage points are sized by how covered the score ALREADY is — capture the
        // count before this rating upserts (change: add-curation-rewards).
        let existing = self.ratings.aggregate(catalog_id).await?.count;
        self.ratings
            .upsert(user_id, catalog_id, verdict, stars)
            .await?;
        let agg = self.ratings.aggregate(catalog_id).await?;
        // Award coverage through the rewards seam (diminishing + capped + engagement-
        // gated + once-per-score). No seam wired → no award, rating unaffected.
        let points = match &self.rewards {
            Some(rewards) => {
                rewards
                    .award_coverage(user_id, catalog_id, existing)
                    .await?
            }
            None => 0,
        };
        Ok((agg, points))
    }

    /// The per-score rating aggregate (average effective value + count + verdict
    /// breakdown), for hub ranking/recommendation.
    pub async fn rating_aggregate(&self, catalog_id: &str) -> Result<RatingAggregate> {
        self.ratings.aggregate(catalog_id).await
    }

    /// The caller's OWN rating of one score (change: add-post-play-rating-prompt),
    /// so the player can suppress the post-play prompt for a score already rated on
    /// any device.
    ///
    /// **Fail-closed**: an unknown or `rejected` id reports `None` — the same answer
    /// as a genuinely un-rated score — so this read can't be used to probe which
    /// scores exist. Owner-scoped at the data layer, so another user's rating is
    /// unreachable whatever the id.
    pub async fn my_score_rating(
        &self,
        user_id: &str,
        catalog_id: &str,
    ) -> Result<Option<UserRating>> {
        if !self.is_rateable(catalog_id).await? {
            return Ok(None);
        }
        self.ratings.find_by_user(user_id, catalog_id).await
    }

    /// Source the swipe-rating deck (change: improve-rating-deck-sourcing, widened by
    /// rate-pending-scores): the caller's un-rated `pending` + `accepted` scores
    /// (never `rejected`), least-rated first, paginated. Excludes what the user
    /// already rated, so the deck empties once everything is rated. `limit` is clamped
    /// to the server page maximum.
    pub async fn list_rating_deck(
        &self,
        user_id: &str,
        limit: i64,
        offset: i64,
        eligible_for_percussion: bool,
        instrument: Option<crate::repo::Instrument>,
    ) -> Result<Vec<CatalogHit>> {
        self.catalog
            .rating_deck(
                user_id,
                limit.clamp(1, SEARCH_MAX_LIMIT),
                offset.max(0),
                eligible_for_percussion,
                instrument,
            )
            .await
    }

    /// Whether a validated score is eligible for moderator re-review under the
    /// hybrid flag (design D4): at least `min_count` ratings AND an average
    /// effective value at or below `review_threshold`. Derived on demand from the
    /// aggregate + config; it never changes `moderation_status` — change #3's queue
    /// consumes this signal and a moderator decides.
    pub async fn needs_review(&self, catalog_id: &str) -> Result<bool> {
        let agg = self.ratings.aggregate(catalog_id).await?;
        Ok(is_flagged_for_review(&agg, &self.rating_config))
    }

    /// A single catalog score's metadata by id, so a detail/deep-link view is
    /// self-sufficient (change: add-moderation-back-office). `allow_unvalidated`
    /// reflects the caller's authorisation, mirroring [`Self::get_catalog_bytes`]:
    /// a normal caller only resolves `accepted` scores (a non-`accepted` id is a
    /// typed not-found); an authorised reviewer resolves any status.
    pub async fn get_catalog_hit(
        &self,
        catalog_id: &str,
        allow_unvalidated: bool,
        eligible_for_percussion: bool,
    ) -> Result<CatalogHit> {
        let hit = self
            .catalog
            .hit_by_id(catalog_id, allow_unvalidated)
            .await?
            .ok_or_else(|| AppError::NotFound("catalog score not found".into()))?;
        if hit.instrument == crate::repo::Instrument::Percussion && !eligible_for_percussion {
            // The drum gate (change: add-drums-access): same answer as an
            // unknown id, never a distinguishable refusal.
            return Err(AppError::NotFound("catalog score not found".into()));
        }
        Ok(hit)
    }

    /// The drum gate on one catalog target (change: add-drums-access): a
    /// percussion score is withheld from an ineligible caller with the SAME
    /// answer as an unknown id — success-versus-not-found is itself a
    /// disclosure. An `unknown`-instrument row passes: uncertainty about a
    /// score serves it (fail open about the score, closed about the caller).
    /// Resolved in any moderation status — the guard only ever narrows.
    async fn guard_catalog_drums(&self, catalog_id: &str, eligible: bool) -> Result<()> {
        if eligible {
            return Ok(());
        }
        match self.catalog.hit_by_id(catalog_id, true).await? {
            Some(h) if h.instrument == crate::repo::Instrument::Percussion => {
                Err(AppError::NotFound("catalog score not found".into()))
            }
            _ => Ok(()),
        }
    }

    /// The caller's saved catalog scores, newest-saved first. Joins the saved ids
    /// to the catalog and omits any whose entry is gone (e.g. after a re-ingest),
    /// so a stale save is never surfaced as a broken row.
    pub async fn list_saved_catalog_scores(
        &self,
        owner_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<Vec<CatalogHit>> {
        let ids = self.library.list_ids(owner_id).await?;
        self.visible_hits(&ids, eligible_for_percussion).await
    }

    /// The catalogue pieces of `ids` the caller may see, in the order of `ids`.
    async fn visible_hits(
        &self,
        ids: &[String],
        eligible_for_percussion: bool,
    ) -> Result<Vec<CatalogHit>> {
        if ids.is_empty() {
            return Ok(Vec::new());
        }
        let hits = self.catalog.hits_by_ids(ids).await?;
        // Preserve the order of the ids and drop missing entries. A
        // percussion save is withheld from a caller who lost the drum feature
        // (change: add-drums-access) — absent from the list, exactly like a
        // row whose entry is gone; the save itself is kept, so regaining the
        // feature restores it.
        let mut by_id: std::collections::HashMap<String, CatalogHit> =
            hits.into_iter().map(|h| (h.id.clone(), h)).collect();
        Ok(ids
            .iter()
            .filter_map(|id| by_id.remove(id))
            .filter(|h| {
                h.instrument != crate::repo::Instrument::Percussion || eligible_for_percussion
            })
            .collect())
    }

    /// Fetch the canonical bytes of a public catalog score by id, from the object
    /// store, so the app can open it in the player. Not owner-scoped (public
    /// corpus); a non-existent id is a typed not-found.
    ///
    /// Catalog objects are stored as compressed `.mxl` (the crawler's output),
    /// but the app's parser consumes **uncompressed** MusicXML — so decode the
    /// `.mxl` container transparently here, exactly as the upload path does before
    /// storing. A plain-XML object passes straight through.
    /// `allow_unvalidated` reflects the caller's authorisation (change:
    /// add-score-moderation-gating): a normal caller (`false`) is served only
    /// `accepted` scores — a `pending`/`rejected` id is a typed not-found, so it
    /// can't be opened by id; an authorised reviewer (`true`) is served a score in
    /// any status so they can evaluate it.
    pub async fn get_catalog_bytes(
        &self,
        catalog_id: &str,
        allow_unvalidated: bool,
        if_none_match: Option<&str>,
    ) -> Result<ScoreBytes> {
        let obj = self.catalog_object(catalog_id, allow_unvalidated).await?;
        self.serve_catalog_object(obj, if_none_match).await
    }

    /// Resolve a catalog piece's object reference (moderation-gated), or a typed
    /// not-found.
    async fn catalog_object(
        &self,
        catalog_id: &str,
        allow_unvalidated: bool,
    ) -> Result<crate::catalog_search::CatalogObjectRef> {
        self.catalog
            .object_ref(catalog_id, allow_unvalidated)
            .await?
            .ok_or_else(|| AppError::NotFound("catalog score not found".into()))
    }

    /// Serve a resolved catalog object: the conditional-fetch short-circuit, else
    /// the decoded bytes.
    async fn serve_catalog_object(
        &self,
        obj: crate::catalog_search::CatalogObjectRef,
        if_none_match: Option<&str>,
    ) -> Result<ScoreBytes> {
        // Conditional fetch: an unchanged hash skips the object read entirely
        // (change: add-offline-score-cache). The stored `sha256` is opaque to the
        // client, which only ever echoes back what we gave it.
        if if_none_match.is_some_and(|h| h == obj.sha256) {
            return Ok(ScoreBytes {
                data: Vec::new(),
                etag: obj.sha256,
                unchanged: true,
            });
        }
        let raw = self
            .storage
            .get(&obj.object_key)
            .await
            .map_err(|e| match e {
                // The catalog row exists but its bytes are not in the store yet (e.g.
                // a corpus not synced to the serving store yet). Report a distinct,
                // typed precondition failure so the app can say "not available yet"
                // rather than a generic internal error.
                StorageError::NotFound(_) => {
                    AppError::FailedPrecondition("catalog score bytes not available yet".into())
                }
                other => AppError::Internal(anyhow::anyhow!("read catalog score: {other}")),
            })?;
        Ok(ScoreBytes {
            data: decode_canonical(&raw)?,
            etag: obj.sha256,
            unchanged: false,
        })
    }

    /// Whether the community may rate or preview `catalog_id` (see
    /// [`is_rateable_catalog_score`]). Shared gate for [`Self::submit_rating`] and
    /// [`Self::rating_preview_bytes`]; an unknown id is not rateable.
    async fn is_rateable(&self, catalog_id: &str) -> Result<bool> {
        is_rateable_catalog_score(self.catalog.as_ref(), catalog_id).await
    }

    /// Fetch a catalog score's bytes for the **rating deck's read-only preview**
    /// (change: rate-pending-scores). Unlike [`Self::get_catalog_bytes`] (the
    /// player-open path, `accepted`-only for a normal caller), this deck-scoped path
    /// serves a `pending` score too so a signed-in rater can hear a candidate before
    /// rating it; a `rejected`/unknown id is a typed not-found. It is NOT a player
    /// open and does not affect library save — both stay `accepted`-only.
    pub async fn rating_preview_bytes(
        &self,
        user_id: &str,
        catalog_id: &str,
        eligible_for_percussion: bool,
    ) -> Result<Vec<u8>> {
        // The drum gate first (change: add-drums-access): this path serves a
        // pending/accepted score's full bytes to any signed-in rater, bypassing
        // the deck listing — it must hold the same line the deck does.
        self.guard_catalog_drums(catalog_id, eligible_for_percussion)
            .await?;
        if !self.is_rateable(catalog_id).await? {
            return Err(AppError::NotFound("catalog score not found".into()));
        }
        // Previewing a score IS the engagement signal that gates coverage points
        // (change: add-curation-rewards): record it so a later rating of this score
        // is eligible. Best-effort — failing to record must not block the preview.
        self.record_engagement(user_id, catalog_id).await;
        // The score is already gated as rateable here, so resolving the bytes in
        // any status (`true`) can only reach a previewable score. The preview always
        // wants the full bytes, so no conditional hash is supplied.
        Ok(self.get_catalog_bytes(catalog_id, true, None).await?.data)
    }

    /// Fetch a catalog score's bytes for a **player open** — [`Self::get_catalog_bytes`]
    /// behind the freemium daily-access gate (change: add-score-daily-access-
    /// rewards), plus the coverage engagement signal (change: add-post-play-
    /// rating-prompt).
    ///
    /// Order matters (design D2): the piece is resolved (moderation gate), then
    /// the daily-access decision runs **before** the conditional-fetch short-circuit
    /// — so a locked piece can never answer `unchanged`, which the offline cache
    /// reads as "play your copy" — and **before** engagement is recorded, so a
    /// locked open (no bytes, nothing played) records nothing. A `Locked` decision
    /// returns empty bytes with the access state; it is data, not an error.
    ///
    /// Playing a piece is stronger evidence of engagement than previewing it, so it
    /// gates coverage points the same way; without this, a rating submitted from the
    /// post-play prompt would silently earn nothing. Engagement is recorded only for a
    /// *rateable* (`pending`/`accepted`) score, so a moderator opening a `rejected`
    /// one to review it records nothing.
    pub async fn catalog_bytes_for_player(
        &self,
        caller: &PlayerCaller,
        catalog_id: &str,
        if_none_match: Option<&str>,
    ) -> Result<PlayerOpen> {
        // The drum gate (change: add-drums-access): an ineligible caller gets
        // the unknown-id answer before anything else is looked at.
        self.guard_catalog_drums(catalog_id, caller.eligible_for_percussion)
            .await?;
        let obj = self
            .catalog_object(catalog_id, caller.allow_unvalidated)
            .await?;
        // A percussion open consumes a day slot like any other (change:
        // add-drum-scoring): the interim exemption existed only because charging
        // quota for a piece that could not yet be honestly played would have been
        // wrong, and that premise is gone — so the gate is instrument-agnostic.
        let access = match &self.daily_access {
            None => None,
            Some(gate) => {
                let kind = gate
                    .caller_kind(
                        &caller.user_id,
                        caller.exempt_from_quota,
                        obj.proposed_by.as_deref(),
                    )
                    .await;
                match gate
                    .open(&caller.user_id, catalog_id, kind, caller.staff)
                    .await?
                {
                    OpenDecision::Locked(state) => {
                        return Ok(PlayerOpen {
                            bytes: ScoreBytes {
                                data: Vec::new(),
                                etag: obj.sha256,
                                unchanged: false,
                            },
                            access: Some(state),
                        });
                    }
                    OpenDecision::Serve(state) => Some(state),
                }
            }
        };
        if self.is_rateable(catalog_id).await.unwrap_or(false) {
            self.record_engagement(&caller.user_id, catalog_id).await;
        }
        let bytes = self.serve_catalog_object(obj, if_none_match).await?;
        Ok(PlayerOpen { bytes, access })
    }

    /// The caller's daily-access state (change: add-score-daily-access-rewards,
    /// design D3) — the one read the hub/library render their quota chip and
    /// opened-today marks from. `None` when no gate is wired.
    pub async fn catalog_daily_access(&self, caller: &PlayerCaller) -> Result<Option<AccessState>> {
        let Some(gate) = &self.daily_access else {
            return Ok(None);
        };
        let kind = gate
            .caller_kind(&caller.user_id, caller.exempt_from_quota, None)
            .await;
        Ok(Some(gate.state(&caller.user_id, kind, caller.staff).await?))
    }

    /// Buy a day-slot for `catalog_id` after the user's explicit confirmation
    /// (change: add-score-daily-access-rewards, design D4). Not-found for a piece
    /// the caller may not see; a typed precondition failure (nothing written) when
    /// the balance is insufficient; `None` when no gate is wired (nothing to buy).
    pub async fn unlock_catalog_for_today(
        &self,
        caller: &PlayerCaller,
        catalog_id: &str,
    ) -> Result<Option<AccessState>> {
        // The drum gate (change: add-drums-access): the unlock is an existence
        // oracle (not-found for a piece the caller may not see).
        self.guard_catalog_drums(catalog_id, caller.eligible_for_percussion)
            .await?;
        let obj = self
            .catalog_object(catalog_id, caller.allow_unvalidated)
            .await?;
        // A percussion piece can be day-locked since its opens consume slots
        // (change: add-drum-scoring), so it buys back exactly like any other —
        // no instrument carve-out on this path either.
        let Some(gate) = &self.daily_access else {
            return Ok(None);
        };
        let kind = gate
            .caller_kind(
                &caller.user_id,
                caller.exempt_from_quota,
                obj.proposed_by.as_deref(),
            )
            .await;
        Ok(Some(
            gate.unlock_for_today(&caller.user_id, catalog_id, kind, caller.staff)
                .await?,
        ))
    }

    /// Record the coverage engagement signal for `(user, score)`, best-effort: the
    /// rewards seam may be unwired (no award path at all) and a storage failure must
    /// never fail the caller's real work — a lost engagement only costs the user
    /// coverage points on a later rating. Idempotent per (user, score) at the repo.
    async fn record_engagement(&self, user_id: &str, catalog_id: &str) {
        let Some(rewards) = &self.rewards else { return };
        if let Err(e) = rewards.record_engagement(user_id, catalog_id).await {
            tracing::warn!(
                user_id = %user_id, catalog_id = %catalog_id, error = %e,
                "curation: engagement not recorded"
            );
        }
    }
}

/// Whether `id` is a catalog score the community may rate or preview — it exists in
/// the catalog and [`is_community_rateable`] allows its status and source.
///
/// Free-standing (rather than a `ScoreModule` method) because the play-ingest path
/// needs the same gate without owning a score module: an id that merely *looks*
/// like a catalog id is not one. A **user upload**'s id is also a UUID but lives in
/// `music.user_scores`, so treating UUID shape as proof would push a row that
/// violates `score_engagements`' foreign key into the catalog (change:
/// add-post-play-rating-prompt).
pub async fn is_rateable_catalog_score(catalog: &dyn CatalogSearchRepo, id: &str) -> Result<bool> {
    Ok(catalog.hit_by_id(id, true).await?.is_some_and(|h| {
        h.moderation_status
            .is_some_and(|status| is_community_rateable(&status, &h.source))
    }))
}

/// Whether the app may ship a score under `license` (change: include-catalogue-scores-
/// in-music): public domain, CC0 or CC-BY in any version, never a variant with more
/// conditions. Codes come from the crawler (`CC-BY-4.0`) and from the propose form
/// (`CC-BY 4.0`).
fn may_ship_in_app(license: &str) -> bool {
    let code = license.trim().to_lowercase().replace([' ', '_'], "-");
    let version = |rest: &str| {
        rest.is_empty()
            || rest
                .strip_prefix('-')
                .is_some_and(|v| v.starts_with(|c: char| c.is_ascii_digit()))
    };
    matches!(code.as_str(), "publicdomain" | "public-domain" | "pd")
        || code.strip_prefix("cc0").is_some_and(version)
        || code.strip_prefix("cc-by").is_some_and(version)
}

/// The canonical MusicXML bytes: the decoded payload for a `.mxl`, else the input.
fn decode_canonical(data: &[u8]) -> Result<Vec<u8>> {
    if mxl::is_mxl(data) {
        mxl::decode(data)
            .map_err(|e| AppError::InvalidArgument(format!("could not decode .mxl: {e}")))
    } else {
        Ok(data.to_vec())
    }
}

fn sha256_hex(bytes: &[u8]) -> String {
    let digest = Sha256::digest(bytes);
    let mut s = String::with_capacity(64);
    for b in digest {
        use std::fmt::Write;
        let _ = write!(s, "{b:02x}");
    }
    s
}

fn now_unix() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use cymbra_storage::FakeStore;

    use crate::catalog_daily_access::FakeCatalogDayAccessRepo;
    use crate::catalog_daily_access_core::DailyAccessConfig;
    use crate::catalog_search::{FacetFilters, FakeCatalogRow, FakeCatalogSearchRepo};
    use crate::curation_rewards::{CurationRewardsRepo, FakeCurationRewardsRepo};
    use crate::curation_rewards_module::CurationRewardsModule;
    use crate::score_rating::{FakeScoreRatingRepo, RatingConfig};
    use crate::user_library::FakeUserLibraryRepo;
    use crate::user_scores::FakeUserScoreRepo;

    const VALID: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0">
  <work><work-title>Test Piece</work-title></work>
  <identification><creator type="composer">A. Composer</creator></identification>
  <part-list><score-part id="P1"/></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions>
      <key><fifths>2</fifths></key>
      <time><beats>3</beats><beat-type>4</beat-type></time>
      <staves>2</staves>
    </attributes>
    <note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration><staff>1</staff></note>
  </measure></part>
</score-partwise>"#;

    fn module(max: u32, window: u32) -> (ScoreModule, Arc<FakeUserScoreRepo>, Arc<FakeStore>) {
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::default());
        let library = Arc::new(FakeUserLibraryRepo::default());
        let m = ScoreModule::new(
            repo.clone(),
            catalog,
            library,
            Arc::new(FakeScoreRatingRepo::default()),
            store.clone(),
            max,
            window,
            8 * 1024 * 1024,
        );
        (m, repo, store)
    }

    /// Module wired with a seeded catalog + an empty library, for the catalog
    /// search / saved-library tests.
    fn catalog_module() -> (
        ScoreModule,
        Arc<FakeCatalogSearchRepo>,
        Arc<FakeUserLibraryRepo>,
    ) {
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(
                "11111111-1111-7111-8111-111111111111",
                "Clair de Lune",
                "Claude Debussy",
                Some("intermediate"),
            ),
            FakeCatalogRow::new(
                "22222222-2222-7222-8222-222222222222",
                "Gymnopédie",
                "Erik Satie",
                Some("beginner"),
            ),
            FakeCatalogRow::new(
                "33333333-3333-7333-8333-333333333333",
                "Prélude",
                "Claude Debussy",
                Some("advanced"),
            ),
        ]));
        let library = Arc::new(FakeUserLibraryRepo::default());
        let m = ScoreModule::new(
            repo,
            catalog.clone(),
            library.clone(),
            Arc::new(FakeScoreRatingRepo::default()),
            store,
            5,
            7,
            8 * 1024 * 1024,
        );
        (m, catalog, library)
    }

    // The seeded editable score: Clair de Lune / Claude Debussy / intermediate.
    const EDIT_ID: &str = "11111111-1111-7111-8111-111111111111";

    #[tokio::test]
    async fn update_catalog_score_edits_and_audits_changed_fields() {
        let (m, catalog, _lib) = catalog_module();
        m.update_catalog_score(
            "mod-abc",
            EDIT_ID,
            crate::catalog_edit::MetadataChanges {
                composer: Some("Debussy".into()),
                level: Some("advanced".into()),
                ..Default::default()
            },
        )
        .await
        .unwrap();

        let edits = catalog.edit_calls();
        assert_eq!(edits.len(), 1);
        let (sid, editor, changes) = &edits[0];
        assert_eq!(sid, EDIT_ID);
        assert_eq!(editor, "mod-abc");
        // Both the composer (Claude Debussy → Debussy) and level (intermediate →
        // advanced) changed → one audit entry each; title/arranger untouched.
        assert_eq!(changes.len(), 2);
        assert!(
            changes
                .iter()
                .any(|c| c.field == "composer" && c.new.as_deref() == Some("Debussy"))
        );
        assert!(
            changes
                .iter()
                .any(|c| c.field == "level" && c.new.as_deref() == Some("advanced"))
        );
    }

    // --- scores shipped in the app (change: include-catalogue-scores-in-music) ---

    const ADMIN: &str = "admin-1";

    #[tokio::test]
    async fn an_included_score_can_be_neither_rejected_nor_requeued() {
        let (m, catalog, _lib) = catalog_module();
        m.set_included(ADMIN, EDIT_ID, true, None).await.unwrap();
        for status in ["rejected", "pending"] {
            match m
                .set_moderation_status("mod-1", EDIT_ID, status, Some("trim"))
                .await
            {
                Err(AppError::FailedPrecondition(why)) => {
                    assert!(why.starts_with("included_in_app:"), "{why}")
                }
                other => panic!("{status}: expected a refusal, got {other:?}"),
            }
        }
        let hit = m.get_catalog_hit(EDIT_ID, false, true).await.unwrap();
        assert!(hit.included);
        // Accepting it again is harmless, and the other scores are not concerned.
        m.set_moderation_status("mod-1", EDIT_ID, "accepted", None)
            .await
            .unwrap();
        m.set_moderation_status(
            "mod-1",
            "22222222-2222-7222-8222-222222222222",
            "rejected",
            None,
        )
        .await
        .unwrap();
        assert!(
            !catalog
                .log()
                .iter()
                .any(|l| l.0 == EDIT_ID && l.2 == "rejected")
        );
    }

    #[tokio::test]
    async fn an_included_score_keeps_its_names_and_level_editable() {
        let (m, catalog, _lib) = catalog_module();
        m.set_included(ADMIN, EDIT_ID, true, None).await.unwrap();
        m.update_catalog_score(
            "mod-1",
            EDIT_ID,
            crate::catalog_edit::MetadataChanges {
                title: Some("Clair de lune".into()),
                composer: Some("Debussy".into()),
                level: Some("advanced".into()),
                ..Default::default()
            },
        )
        .await
        .unwrap();
        assert_eq!(catalog.edit_calls()[0].2.len(), 3);
    }

    #[tokio::test]
    async fn lifting_the_mark_needs_a_reason_then_the_score_can_leave() {
        let (m, catalog, _lib) = catalog_module();
        m.set_included(ADMIN, EDIT_ID, true, None).await.unwrap();
        for blank in [None, Some("   ")] {
            assert!(matches!(
                m.set_included(ADMIN, EDIT_ID, false, blank).await,
                Err(AppError::InvalidArgument(_))
            ));
        }
        m.set_included(ADMIN, EDIT_ID, false, Some(" rights claim "))
            .await
            .unwrap();
        m.set_moderation_status("mod-1", EDIT_ID, "rejected", Some("claim"))
            .await
            .unwrap();
        let log: Vec<_> = catalog
            .log()
            .into_iter()
            .map(|(_, who, what, why)| (who, what, why))
            .collect();
        let entry = |who: &str, what: &str, why: Option<&str>| {
            (who.to_string(), what.to_string(), why.map(str::to_string))
        };
        assert_eq!(
            log,
            [
                entry(ADMIN, "included", None),
                entry(ADMIN, "released", Some("rights claim")),
                entry("mod-1", "rejected", Some("claim")),
            ]
        );
    }

    #[tokio::test]
    async fn marking_twice_succeeds_and_logs_once() {
        let (m, catalog, _lib) = catalog_module();
        m.set_included(ADMIN, EDIT_ID, true, None).await.unwrap();
        m.set_included(ADMIN, EDIT_ID, true, None).await.unwrap();
        assert_eq!(catalog.log().len(), 1);
    }

    #[tokio::test]
    async fn only_an_accepted_score_with_a_verified_licence_can_be_marked() {
        let (m, catalog, _lib) = catalog_module();
        assert!(matches!(
            m.set_included(ADMIN, "missing", true, None).await,
            Err(AppError::NotFound(_))
        ));
        let row = || FakeCatalogRow::new(EDIT_ID, "T", "C", None);
        let share_alike = FakeCatalogRow {
            license: "CC-BY-SA-4.0".into(),
            ..row()
        };
        for (bad, why) in [
            (row().with_moderation_status("pending"), "not_accepted:"),
            (share_alike, "licence_not_shippable:"),
            (row().with_source(" "), "licence_not_shippable:"),
        ] {
            catalog.set_rows(vec![bad]);
            match m.set_included(ADMIN, EDIT_ID, true, None).await {
                Err(AppError::FailedPrecondition(msg)) => assert!(msg.starts_with(why), "{msg}"),
                other => panic!("expected {why}, got {other:?}"),
            }
        }
        assert!(catalog.log().is_empty());
    }

    #[test]
    fn licences_the_app_may_ship() {
        for ok in [
            "CC0-1.0",
            "CC0 1.0",
            "PublicDomain",
            "Public Domain",
            "CC-BY",
            "CC-BY-4.0",
            "CC-BY 3.0",
        ] {
            assert!(may_ship_in_app(ok), "{ok}");
        }
        for no in [
            "",
            "CC-BY-SA-4.0",
            "CC-BY-NC 4.0",
            "CC-BY-ND",
            "GPL",
            "all rights reserved",
        ] {
            assert!(!may_ship_in_app(no), "{no}");
        }
    }

    #[tokio::test]
    async fn update_catalog_score_noop_when_nothing_changed() {
        let (m, catalog, _lib) = catalog_module();
        // Same composer as stored → no diff → idempotent success, no audit rows.
        m.update_catalog_score(
            "mod-abc",
            EDIT_ID,
            crate::catalog_edit::MetadataChanges {
                composer: Some("Claude Debussy".into()),
                ..Default::default()
            },
        )
        .await
        .unwrap();
        assert!(catalog.edit_calls().is_empty());
    }

    #[tokio::test]
    async fn update_catalog_score_unknown_id_is_not_found() {
        let (m, _catalog, _lib) = catalog_module();
        let err = m
            .update_catalog_score(
                "mod-abc",
                "99999999-9999-7999-8999-999999999999",
                crate::catalog_edit::MetadataChanges {
                    title: Some("X".into()),
                    ..Default::default()
                },
            )
            .await
            .unwrap_err();
        assert!(matches!(err, AppError::NotFound(_)));
    }

    fn input(data: &str, level: &str, basis: &str, ack: bool) -> UploadInput {
        UploadInput {
            data: data.as_bytes().to_vec(),
            filename: "x.musicxml".into(),
            level: level.into(),
            rights_basis: basis.into(),
            rights_ack: ack,
            fallback_title: None,
            fallback_composer: None,
        }
    }

    /// A valid piano score carrying NO title/composer (for the fallback tests).
    const NO_META: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0">
  <part-list><score-part id="P1"/></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions><staves>2</staves></attributes>
    <note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration><staff>1</staff></note>
  </measure></part>
</score-partwise>"#;

    #[tokio::test]
    async fn fallback_fills_missing_title_but_never_overrides_a_parsed_one() {
        let (m, repo, _store) = module(5, 7);
        // File has no title/composer → the fallbacks are used, and the search
        // keys are re-derived from them.
        let mut i = input(NO_META, "beginner", "own_work", true);
        i.fallback_title = Some("  My Untitled Piece  ".into());
        i.fallback_composer = Some("Me".into());
        let rec = m.upload("u1", i, false).await.unwrap();
        assert_eq!(rec.meta.title.as_deref(), Some("My Untitled Piece")); // trimmed
        assert_eq!(rec.meta.composer.as_deref(), Some("Me"));
        assert_eq!(rec.meta.work_key, "me::my untitled piece"); // normalized keys
        assert_eq!(rec.meta.title_norm.as_deref(), Some("my untitled piece"));

        // A file WITH a title: the fallback is ignored (parsed wins — design 2b).
        let mut i2 = input(VALID, "beginner", "own_work", true);
        i2.fallback_title = Some("Spoofed Title".into());
        let rec2 = m.upload("u1", i2, false).await.unwrap();
        assert_eq!(rec2.meta.title.as_deref(), Some("Test Piece"));
        assert_eq!(repo.rows().len(), 2);
    }

    #[tokio::test]
    async fn upload_rejects_a_file_with_no_title_and_no_fallback() {
        let (m, repo, store) = module(5, 7);
        // File carries no <work-title> and the user typed no fallback title.
        assert!(matches!(
            m.upload("u1", input(NO_META, "beginner", "own_work", true), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        // Nothing stored, nothing persisted.
        assert!(store.is_empty());
        assert!(repo.rows().is_empty());
    }

    #[tokio::test]
    async fn upload_validates_derives_stores_and_persists() {
        let (m, repo, store) = module(5, 7);
        let rec = m
            .upload("u1", input(VALID, "intermediate", "own_work", true), false)
            .await
            .unwrap();
        // Server-derived metadata (client sent none).
        assert_eq!(rec.meta.title.as_deref(), Some("Test Piece"));
        assert_eq!(rec.meta.composer.as_deref(), Some("A. Composer"));
        assert_eq!(rec.meta.key_fifths, 2);
        assert_eq!(rec.meta.time_sig, "3/4");
        assert_eq!(rec.meta.instrument, crate::repo::Instrument::Keyboard);
        assert!(
            rec.meta
                .facets
                .opening_notes
                .as_deref()
                .is_some_and(|o| o.starts_with("1 G2 2 3/4 ")),
            "the opening notes come from the file: {:?}",
            rec.meta.facets.opening_notes
        );
        assert_eq!(rec.level, "intermediate");
        assert_eq!(
            rec.object_key,
            format!("user-scores/u1/{}.musicxml", rec.id)
        );
        // Object stored + row persisted.
        assert!(store.contains(&rec.object_key));
        assert_eq!(repo.rows().len(), 1);
    }

    #[tokio::test]
    async fn upload_rejects_bad_inputs_without_storing() {
        let (m, repo, store) = module(5, 7);
        // Missing ack, bad level, bad basis, unparseable bytes.
        assert!(matches!(
            m.upload("u1", input(VALID, "intermediate", "own_work", false), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            m.upload("u1", input(VALID, "expert", "own_work", true), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            m.upload("u1", input(VALID, "beginner", "stolen", true), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            m.upload(
                "u1",
                input("<not-a-score/>", "beginner", "own_work", true),
                false
            )
            .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(store.is_empty());
        assert!(repo.rows().is_empty());
    }

    /// The personal-use basis is a first-class import (change:
    /// add-private-score-catalog): stored exactly like the other two, with the basis
    /// persisted verbatim — that stored value is what `propose` later refuses on.
    #[tokio::test]
    async fn upload_accepts_and_persists_the_private_use_basis() {
        let (m, repo, store) = module(5, 7);
        let rec = m
            .upload(
                "u1",
                input(VALID, "beginner", PRIVATE_USE_BASIS, true),
                false,
            )
            .await
            .unwrap();
        assert_eq!(rec.rights_basis, PRIVATE_USE_BASIS);
        assert!(store.contains(&rec.object_key));
        let stored = repo.rows();
        assert_eq!(stored.len(), 1);
        assert_eq!(stored[0].rights_basis, PRIVATE_USE_BASIS);
        assert!(stored[0].rights_ack);
    }

    /// The allowance read is the same plan-resolved quota the upload path enforces
    /// (change: add-private-score-catalog) — it decreases as uploads land and floors
    /// at zero rather than going negative.
    #[tokio::test]
    async fn upload_allowance_tracks_the_same_quota_the_upload_enforces() {
        let (m, _repo, _store) = module(2, 7);
        let (remaining, max, window, upgrade) = m.upload_allowance("u1").await.unwrap();
        assert_eq!((remaining, max, window), (2, 2, 7));
        assert!(upgrade, "the free plan can be raised by upgrading");
        // Equal quotas on both plans: no plan would help (change: make-music-free).
        let (same, _repo, _store) = module(50, 7);
        assert!(!same.upload_allowance("u1").await.unwrap().3);

        for i in 0..2 {
            let xml = VALID.replace("Test Piece", &format!("Piece {i}"));
            m.upload("u1", input(&xml, "beginner", "own_work", true), false)
                .await
                .unwrap();
        }
        let (remaining, _, _, _) = m.upload_allowance("u1").await.unwrap();
        assert_eq!(remaining, 0);

        // Another account is unaffected — the allowance is per owner.
        let (other, _, _, _) = m.upload_allowance("u2").await.unwrap();
        assert_eq!(other, 2);
    }

    #[tokio::test]
    async fn upload_enforces_the_quota_before_storing() {
        let (m, _repo, store) = module(2, 7);
        for i in 0..2 {
            // Distinct content so per-owner sha dedup doesn't interfere.
            let xml = VALID.replace("Test Piece", &format!("Piece {i}"));
            m.upload("u1", input(&xml, "beginner", "own_work", true), false)
                .await
                .unwrap();
        }
        let third = VALID.replace("Test Piece", "Piece 3");
        assert!(matches!(
            m.upload("u1", input(&third, "beginner", "own_work", true), false)
                .await,
            Err(AppError::ResourceExhausted(_))
        ));
        assert_eq!(store.len(), 2); // the rejected one stored nothing
    }

    /// Per-plan quotas (change: add-premium-subscription): a plan granting the
    /// extended unlock gets the premium quota; the free refusal says a higher plan
    /// raises the limit; the library cap refuses before storing.
    #[tokio::test]
    async fn quotas_are_resolved_per_plan_and_library_cap_refuses() {
        use cymbra_plans::ports::MockPlanSource;
        use cymbra_plans::{Plan, PlanSnapshot};
        let (m, _repo, store) = module(1, 7);
        let mut plans = MockPlanSource::new();
        plans.expect_snapshot().returning(|u, _| {
            Ok(if u == "premium" {
                PlanSnapshot {
                    plan: Plan::Premium,
                    ..PlanSnapshot::free()
                }
            } else {
                PlanSnapshot::free()
            })
        });
        let m = m
            .with_plans(Arc::new(plans))
            .with_score_quotas(Arc::new(FixedScoreQuotas {
                free: ScoreQuotas {
                    upload_max: 1,
                    upload_window_days: 7,
                    library_max: Some(1),
                },
                premium: ScoreQuotas {
                    upload_max: 3,
                    upload_window_days: 7,
                    library_max: Some(2),
                },
            }));
        // Free: one upload, then the rolling quota refuses and names the upgrade.
        m.upload(
            "free",
            input(
                &VALID.replace("Test Piece", "F1"),
                "beginner",
                "own_work",
                true,
            ),
            false,
        )
        .await
        .unwrap();
        match m
            .upload(
                "free",
                input(
                    &VALID.replace("Test Piece", "F2"),
                    "beginner",
                    "own_work",
                    true,
                ),
                false,
            )
            .await
        {
            Err(AppError::ResourceExhausted(msg)) => {
                assert!(msg.contains("upgrade_raises_limit=true"), "{msg}");
            }
            other => panic!("expected quota refusal, got {other:?}"),
        }
        // Premium: the upload quota is 3 but the library cap (2) refuses the third,
        // and says no upgrade will help.
        for i in 0..2 {
            m.upload(
                "premium",
                input(
                    &VALID.replace("Test Piece", &format!("P{i}")),
                    "beginner",
                    "own_work",
                    true,
                ),
                false,
            )
            .await
            .unwrap();
        }
        match m
            .upload(
                "premium",
                input(
                    &VALID.replace("Test Piece", "P9"),
                    "beginner",
                    "own_work",
                    true,
                ),
                false,
            )
            .await
        {
            Err(AppError::ResourceExhausted(msg)) => {
                assert!(msg.contains("library full"), "{msg}");
                assert!(msg.contains("upgrade_raises_limit=false"), "{msg}");
            }
            other => panic!("expected library-cap refusal, got {other:?}"),
        }
        assert_eq!(store.len(), 3);
    }

    #[tokio::test]
    async fn oversized_upload_rejected_before_validation() {
        let (m, _repo, store) = module(5, 7);
        let mut m2 = m;
        m2.max_bytes = 10;
        assert!(matches!(
            m2.upload("u1", input(VALID, "beginner", "own_work", true), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(store.is_empty());
    }

    #[tokio::test]
    async fn list_delete_and_get_bytes_are_owner_scoped() {
        let (m, _repo, store) = module(5, 7);
        let rec = m
            .upload("u1", input(VALID, "beginner", "own_work", true), false)
            .await
            .unwrap();
        assert_eq!(m.list("u1").await.unwrap().len(), 1);
        assert!(m.list("u2").await.unwrap().is_empty());
        // Non-owner cannot read or delete.
        assert!(matches!(
            m.get_bytes("u2", &rec.id, None).await,
            Err(AppError::NotFound(_))
        ));
        assert!(matches!(
            m.delete("u2", &rec.id).await,
            Err(AppError::NotFound(_))
        ));
        // Owner reads the canonical bytes back, then deletes (row + object).
        let bytes = m.get_bytes("u1", &rec.id, None).await.unwrap().data;
        assert!(!bytes.is_empty());
        m.delete("u1", &rec.id).await.unwrap();
        assert!(m.list("u1").await.unwrap().is_empty());
        assert!(!store.contains(&rec.object_key));
    }

    /// A store that stores/reads fine but always fails to delete — models a
    /// transient object-store fault during a delete.
    #[derive(Default)]
    struct DeleteFailsStore {
        inner: FakeStore,
    }

    #[async_trait::async_trait]
    impl ObjectStorage for DeleteFailsStore {
        async fn put(&self, key: &str, bytes: Vec<u8>) -> cymbra_storage::Result<()> {
            self.inner.put(key, bytes).await
        }
        async fn get(&self, key: &str) -> cymbra_storage::Result<Vec<u8>> {
            self.inner.get(key).await
        }
        async fn delete(&self, _key: &str) -> cymbra_storage::Result<()> {
            Err(cymbra_storage::StorageError::Backend(anyhow::anyhow!(
                "object store unavailable"
            )))
        }
        async fn size(&self, key: &str) -> cymbra_storage::Result<u64> {
            self.inner.size(key).await
        }
        async fn get_range(
            &self,
            key: &str,
            range: std::ops::Range<usize>,
        ) -> cymbra_storage::Result<Vec<u8>> {
            self.inner.get_range(key, range).await
        }
        async fn list(&self, prefix: &str) -> cymbra_storage::Result<Vec<String>> {
            self.inner.list(prefix).await
        }
    }

    #[tokio::test]
    async fn delete_removes_the_row_even_when_the_object_delete_fails() {
        // The row is the source of truth: a failed object delete must NOT fail the
        // request — it leaves a reclaimable orphan, but the record is gone.
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(DeleteFailsStore::default());
        let m = ScoreModule::new(
            repo.clone(),
            Arc::new(FakeCatalogSearchRepo::default()),
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store.clone(),
            5,
            7,
            8 * 1024 * 1024,
        );

        let rec = m
            .upload("u1", input(VALID, "beginner", "own_work", true), false)
            .await
            .unwrap();
        assert_eq!(repo.rows().len(), 1);

        // Object delete errors internally, but the call still succeeds…
        m.delete("u1", &rec.id).await.unwrap();
        // …and the row is gone (source of truth), while the orphan object remains.
        assert!(repo.rows().is_empty());
        assert!(store.inner.contains(&rec.object_key));
    }

    #[tokio::test]
    async fn duplicate_upload_is_rejected_and_leaves_no_orphan() {
        let (m, _repo, store) = module(5, 7);
        m.upload("u1", input(VALID, "beginner", "own_work", true), false)
            .await
            .unwrap();
        // Same bytes again → per-owner sha conflict; the just-written object is
        // reclaimed, so exactly one object remains.
        assert!(matches!(
            m.upload("u1", input(VALID, "beginner", "own_work", true), false)
                .await,
            Err(AppError::AlreadyExists(_))
        ));
        assert_eq!(store.len(), 1);
    }

    // --- catalog search + saved library ------------------------------------

    const DEBUSSY_1: &str = "11111111-1111-7111-8111-111111111111";
    const SATIE: &str = "22222222-2222-7222-8222-222222222222";
    const DEBUSSY_2: &str = "33333333-3333-7333-8333-333333333333";

    /// A [`CatalogQuery`] with just text/author/level set (facets unconstrained).
    fn q(query: &str, author: Option<&str>, level: Option<&str>, limit: i64) -> CatalogQuery {
        CatalogQuery {
            query: query.into(),
            author: author.map(Into::into),
            level: level.map(Into::into),
            limit,
            ..Default::default()
        }
    }

    #[tokio::test]
    async fn search_catalog_normalises_and_composes_filters() {
        let (m, _cat, _lib) = catalog_module();
        // Accent-insensitive composer match across two works, title_norm ordered.
        let (hits, _) = m
            .search_catalog(q("debussy", None, None, 50))
            .await
            .unwrap();
        assert_eq!(
            hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_1, DEBUSSY_2]
        );
        // Author + difficulty compose conjunctively.
        let (hits, _) = m
            .search_catalog(q("", Some("Debussy"), Some("advanced"), 50))
            .await
            .unwrap();
        assert_eq!(
            hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_2]
        );
    }

    #[tokio::test]
    async fn search_catalog_rejects_bad_inputs_and_clamps_limit() {
        let (m, _cat, _lib) = catalog_module();
        assert!(matches!(
            m.search_catalog(q("", None, Some("expert"), 50)).await,
            Err(AppError::InvalidArgument(_))
        ));
        // A note-value denominator outside the allowed set is rejected.
        let bad_nv = CatalogQuery {
            facets: FacetFilters {
                max_note_value: Some(7),
                ..Default::default()
            },
            limit: 50,
            ..Default::default()
        };
        assert!(matches!(
            m.search_catalog(bad_nv).await,
            Err(AppError::InvalidArgument(_))
        ));
        // A staff count outside 1..=2 is rejected.
        let bad_sc = CatalogQuery {
            facets: FacetFilters {
                staff_count: Some(3),
                ..Default::default()
            },
            limit: 50,
            ..Default::default()
        };
        assert!(matches!(
            m.search_catalog(bad_sc).await,
            Err(AppError::InvalidArgument(_))
        ));
        // A limit above the server max is clamped (3 rows exist, limit 999 → all).
        let (hits, _) = m.search_catalog(q("", None, None, 999)).await.unwrap();
        assert_eq!(hits.len(), 3);
        // A non-positive limit clamps up to 1.
        let (hits, _) = m.search_catalog(q("", None, None, 0)).await.unwrap();
        assert_eq!(hits.len(), 1);
    }

    #[tokio::test]
    async fn kit_filters_compose_and_exclude_unknown_kits() {
        let (m, cat, _lib) = catalog_module();
        let row = |id: &str| FakeCatalogRow::new(id, id, "X", None);
        cat.set_rows(vec![
            row("small").with_kit(3, false),
            row("medium").with_kit(5, true),
            row("full").with_kit(6, true),
            row("unknown").percussion(),
            row("piano").piano(),
        ]);
        for (min, max, open, expected) in [
            (None, Some(3), None, vec!["small"]),
            (None, Some(5), None, vec!["medium", "small"]),
            (Some(6), None, None, vec!["full"]),
            (None, None, Some(true), vec!["full", "medium"]),
            (None, None, Some(false), vec!["small"]),
            (None, Some(5), Some(true), vec!["medium"]),
        ] {
            let query = CatalogQuery {
                facets: FacetFilters {
                    min_kit_pieces: min,
                    max_kit_pieces: max,
                    has_open_hi_hat: open,
                    ..Default::default()
                },
                eligible_for_percussion: true,
                limit: 50,
                ..Default::default()
            };
            let (hits, _) = m.search_catalog(query).await.unwrap();
            let ids: Vec<&str> = hits.iter().map(|h| h.id.as_str()).collect();
            assert_eq!(ids, expected, "{min:?} {max:?} {open:?}");
        }
    }

    #[tokio::test]
    async fn composers_are_suggested_from_the_published_scores_of_the_instrument() {
        use crate::repo::Instrument::{Keyboard, Percussion};
        let (m, cat, _lib) = catalog_module();
        let row = |id: &str, composer: &str| FakeCatalogRow::new(id, id, composer, None);
        cat.set_rows(vec![
            row("1", "Franz Schubert").piano(),
            row("2", "Robert Schumann").piano(),
            row("3", "Robert Schumann (1810-1856)").piano(),
            row("4", "Arnold Schoenberg")
                .piano()
                .with_moderation_status("pending"),
            row("5", "Otto Schlagzeug").percussion(),
        ]);
        for (typed, instrument, eligible, expected) in [
            (
                "sch",
                Some(Keyboard),
                true,
                vec!["Robert Schumann", "Franz Schubert"],
            ),
            ("sch", Some(Percussion), true, vec!["Otto Schlagzeug"]),
            ("sch", Some(Percussion), false, vec![]),
            ("schu", Some(Percussion), true, vec![]),
            ("s", Some(Keyboard), true, vec![]),
        ] {
            let found = m
                .suggest_composers(typed, instrument, eligible)
                .await
                .unwrap();
            let names: Vec<&str> = found.iter().map(|c| c.name.as_str()).collect();
            assert_eq!(names, expected, "{typed} {instrument:?} {eligible}");
        }
    }

    #[tokio::test]
    async fn search_catalog_facet_filters_compose_and_exclude_unknowns() {
        // Two rows with facets, one without (unknown) — filters must exclude the
        // unknown and compose conjunctively.
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY_1, "Fast", "X", Some("advanced")).with_facets(
                crate::repo::Instrument::Keyboard,
                16,
                Some(140),
                (48, 84),
            ), // sixteenths, 140bpm, 3 octaves
            FakeCatalogRow::new(SATIE, "Slow", "Y", Some("beginner")).with_facets(
                crate::repo::Instrument::Keyboard,
                8,
                Some(72),
                (60, 72),
            ), // eighths, 72bpm, 1 octave
            FakeCatalogRow::new(DEBUSSY_2, "Unknown", "Z", Some("beginner")), // no facets
        ]));
        let m = ScoreModule::new(
            repo,
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store,
            5,
            7,
            8 * 1024 * 1024,
        );

        // "Nothing faster than an eighth" keeps only the eighth-note row.
        let only_eighths = CatalogQuery {
            facets: FacetFilters {
                max_note_value: Some(8),
                ..Default::default()
            },
            limit: 50,
            ..Default::default()
        };
        let (hits, _) = m.search_catalog(only_eighths).await.unwrap();
        assert_eq!(
            hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [SATIE]
        );

        // Tempo range + ambitus compose; the unknown-facet row is excluded even
        // though it would pass on text.
        let slow_narrow = CatalogQuery {
            facets: FacetFilters {
                max_bpm: Some(100),
                max_ambitus_semitones: Some(12),
                ..Default::default()
            },
            limit: 50,
            ..Default::default()
        };
        let (hits, _) = m.search_catalog(slow_narrow).await.unwrap();
        assert_eq!(
            hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [SATIE]
        );
    }

    #[tokio::test]
    async fn save_validates_existence_then_lists_newest_first() {
        let (m, _cat, lib) = catalog_module();
        // Unknown catalog id is rejected and nothing is saved.
        assert!(matches!(
            m.save_catalog_score("u1", "99999999-9999-7999-8999-999999999999", false)
                .await,
            Err(AppError::NotFound(_))
        ));
        assert_eq!(lib.count("u1"), 0);

        m.save_catalog_score("u1", SATIE, false).await.unwrap();
        m.save_catalog_score("u1", DEBUSSY_1, false).await.unwrap();
        m.save_catalog_score("u1", DEBUSSY_1, false).await.unwrap(); // idempotent
        assert_eq!(lib.count("u1"), 2);

        // Saved list is newest-first and joined to the catalog.
        let saved = m.list_saved_catalog_scores("u1", false).await.unwrap();
        assert_eq!(
            saved.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_1, SATIE]
        );
        assert_eq!(saved[0].composer.as_deref(), Some("Claude Debussy"));
    }

    #[tokio::test]
    async fn remove_is_a_no_op_when_not_saved_and_owner_scoped() {
        let (m, _cat, _lib) = catalog_module();
        m.save_catalog_score("u1", SATIE, false).await.unwrap();
        // Removing a not-saved score succeeds and changes nothing.
        m.remove_saved_catalog_score("u1", DEBUSSY_1).await.unwrap();
        assert_eq!(
            m.list_saved_catalog_scores("u1", false)
                .await
                .unwrap()
                .len(),
            1
        );
        // Removing the saved one drops it; a re-list reflects that (sync source).
        m.remove_saved_catalog_score("u1", SATIE).await.unwrap();
        assert!(
            m.list_saved_catalog_scores("u1", false)
                .await
                .unwrap()
                .is_empty()
        );
    }

    #[tokio::test]
    async fn list_saved_omits_entries_whose_catalog_row_is_gone() {
        let (m, cat, _lib) = catalog_module();
        m.save_catalog_score("u1", SATIE, false).await.unwrap();
        m.save_catalog_score("u1", DEBUSSY_1, false).await.unwrap();
        // Simulate a re-ingest that dropped the Satie row: the library still has
        // the save, but the join omits it rather than surfacing a broken entry.
        cat.set_rows(vec![FakeCatalogRow::new(
            DEBUSSY_1,
            "Clair de Lune",
            "Claude Debussy",
            Some("intermediate"),
        )]);
        let saved = m.list_saved_catalog_scores("u1", false).await.unwrap();
        assert_eq!(
            saved.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_1]
        );
    }

    #[tokio::test]
    async fn get_catalog_bytes_rejects_unknown_id() {
        let (m, _cat, _lib) = catalog_module();
        assert!(matches!(
            m.get_catalog_bytes("99999999-9999-7999-8999-999999999999", false, None)
                .await,
            Err(AppError::NotFound(_))
        ));
    }

    #[tokio::test]
    async fn get_catalog_bytes_when_object_missing_is_failed_precondition() {
        // The catalog row exists but its bytes are not in the store yet (the
        // fake store is empty) — a distinct, typed precondition failure so the
        // app can say "not available yet", not a generic internal error.
        let (m, _cat, _lib) = catalog_module();
        assert!(matches!(
            m.get_catalog_bytes("11111111-1111-7111-8111-111111111111", false, None)
                .await,
            Err(AppError::FailedPrecondition(_))
        ));
    }

    // --- moderation gating (change: add-score-moderation-gating) -------------

    const PENDING_ID: &str = "44444444-4444-7444-8444-444444444444";
    const REJECTED_ID: &str = "55555555-5555-7555-8555-555555555555";

    /// A module over a corpus of one accepted + one pending + one rejected score,
    /// with all three scores' bytes in the store, so both the search gate and the
    /// fetch-bytes gate can be exercised.
    async fn moderated_module() -> ScoreModule {
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let rows = vec![
            FakeCatalogRow::new(
                DEBUSSY_1,
                "Clair de Lune",
                "Claude Debussy",
                Some("advanced"),
            ),
            FakeCatalogRow::new(PENDING_ID, "Pending Piece", "Anon", Some("beginner"))
                .with_source("mutopia")
                .with_moderation_status("pending"),
            FakeCatalogRow::new(REJECTED_ID, "Rejected Piece", "Anon", Some("beginner"))
                .with_moderation_status("rejected"),
        ];
        let catalog = Arc::new(FakeCatalogSearchRepo::with(rows));
        // Seed the object store with each row's bytes so a resolved key fetches.
        for id in [DEBUSSY_1, PENDING_ID, REJECTED_ID] {
            store
                .put(&format!("safe/pdmx/{id}.mxl"), b"<score/>".to_vec())
                .await
                .unwrap();
        }
        ScoreModule::new(
            repo,
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store,
            5,
            7,
            8 * 1024 * 1024,
        )
    }

    #[tokio::test]
    async fn search_catalog_hides_unvalidated_by_default_and_honours_privileged_filter() {
        let m = moderated_module().await;
        // Default (normal caller): only the accepted score.
        let (hits, _) = m.search_catalog(q("", None, None, 50)).await.unwrap();
        assert_eq!(
            hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_1]
        );
        // Privileged `pending` filter (already authorised at the gRPC layer).
        let pending = CatalogQuery {
            moderation_status: Some("pending".into()),
            limit: 50,
            ..Default::default()
        };
        let (hits, _) = m.search_catalog(pending).await.unwrap();
        assert_eq!(
            hits.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [PENDING_ID]
        );
    }

    #[tokio::test]
    async fn search_catalog_rejects_an_unknown_moderation_status() {
        let m = moderated_module().await;
        let bad = CatalogQuery {
            moderation_status: Some("bogus".into()),
            limit: 50,
            ..Default::default()
        };
        assert!(matches!(
            m.search_catalog(bad).await,
            Err(AppError::InvalidArgument(_))
        ));
    }

    #[tokio::test]
    async fn get_catalog_bytes_gated_by_moderation_status() {
        let m = moderated_module().await;
        // Accepted bytes are served to a normal caller.
        assert_eq!(
            m.get_catalog_bytes(DEBUSSY_1, false, None)
                .await
                .unwrap()
                .data,
            b"<score/>"
        );
        // Pending / rejected bytes are not-found for a normal caller…
        for id in [PENDING_ID, REJECTED_ID] {
            assert!(matches!(
                m.get_catalog_bytes(id, false, None).await,
                Err(AppError::NotFound(_))
            ));
            // …but an authorised reviewer (allow_unvalidated) is served them.
            assert_eq!(
                m.get_catalog_bytes(id, true, None).await.unwrap().data,
                b"<score/>"
            );
        }
    }

    // --- content reports (change: add-content-reporting) --------------------

    /// [`moderated_module`] with the report intake wired to an in-memory repo the
    /// test can assert on.
    async fn module_with_reports() -> (ScoreModule, Arc<crate::FakeContentReportRepo>) {
        let reports = Arc::new(crate::FakeContentReportRepo::default());
        (
            moderated_module().await.with_reports(reports.clone()),
            reports,
        )
    }

    #[tokio::test]
    async fn report_content_records_the_caller_as_reporter() {
        let (m, reports) = module_with_reports().await;
        let (id, created) = m
            .report_content(
                "u1",
                "catalog_score",
                DEBUSSY_1,
                "copyright",
                Some(" mine "),
            )
            .await
            .unwrap();
        assert!(created);
        let rows = reports.all();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].id, id);
        assert_eq!(rows[0].reporter_id.as_deref(), Some("u1"));
        assert_eq!(rows[0].target_id, DEBUSSY_1);
        // The note is trimmed by the shared validator, not by the caller.
        assert_eq!(rows[0].note.as_deref(), Some("mine"));
    }

    #[tokio::test]
    async fn reporting_twice_is_idempotent_and_reports_it_as_not_created() {
        let (m, reports) = module_with_reports().await;
        let (first, created_first) = m
            .report_content("u1", "soundfont", "sf-1", "inappropriate", None)
            .await
            .unwrap();
        let (second, created_second) = m
            .report_content("u1", "soundfont", "sf-1", "inappropriate", None)
            .await
            .unwrap();
        assert_eq!(first, second);
        assert!(created_first);
        assert!(!created_second);
        assert_eq!(reports.all().len(), 1);
    }

    #[tokio::test]
    async fn report_content_rejects_unknown_vocabulary_before_writing() {
        let (m, reports) = module_with_reports().await;
        assert!(matches!(
            m.report_content("u1", "user_score", "s-1", "copyright", None)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            m.report_content("u1", "catalog_score", "s-1", "spam", None)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(reports.all().is_empty());
    }

    #[tokio::test]
    async fn report_content_accepts_a_target_that_is_not_in_the_catalog() {
        // Deliberate: a reporter must be able to flag something just withdrawn or
        // renamed, and a lookup here would leak whether an id exists.
        let (m, reports) = module_with_reports().await;
        m.report_content("u1", "catalog_score", "not-in-catalog", "other", None)
            .await
            .unwrap();
        assert_eq!(reports.all().len(), 1);
    }

    #[tokio::test]
    async fn report_content_refuses_when_the_intake_is_not_wired() {
        // A reporting button that drops reports on the floor is worse than none.
        let m = moderated_module().await;
        assert!(matches!(
            m.report_content("u1", "catalog_score", DEBUSSY_1, "copyright", None)
                .await,
            Err(AppError::FailedPrecondition(_))
        ));
        assert!(matches!(
            m.list_open_reports(10).await,
            Err(AppError::FailedPrecondition(_))
        ));
        // The count degrades to zero rather than erroring: it decorates a screen.
        assert_eq!(
            m.open_report_count(ReportTarget::CatalogScore, DEBUSSY_1)
                .await
                .unwrap(),
            0
        );
    }

    /// [`moderated_module`] plus a real rewards module over a fake repo, returned
    /// alongside so a test can assert what engagement was recorded.
    async fn module_with_rewards() -> (ScoreModule, Arc<FakeCurationRewardsRepo>) {
        let repo = Arc::new(FakeCurationRewardsRepo::default());
        let rewards = Arc::new(CurationRewardsModule::new(repo.clone()));
        (moderated_module().await.with_rewards(rewards), repo)
    }

    #[tokio::test]
    async fn player_open_records_coverage_engagement() {
        // change: add-post-play-rating-prompt — playing a score is engagement, so a
        // rating submitted from the post-play prompt is coverage-eligible.
        let (m, rewards) = module_with_rewards().await;
        assert!(!rewards.has_engagement("u1", DEBUSSY_1).await.unwrap());
        assert_eq!(
            m.catalog_bytes_for_player(&PlayerCaller::regular("u1"), DEBUSSY_1, None)
                .await
                .unwrap()
                .bytes
                .data,
            b"<score/>"
        );
        assert!(rewards.has_engagement("u1", DEBUSSY_1).await.unwrap());
        // Idempotent: opening again (or previewing the same score in the deck) does
        // not double-record, and the preview path agrees.
        m.catalog_bytes_for_player(&PlayerCaller::regular("u1"), DEBUSSY_1, None)
            .await
            .unwrap();
        m.rating_preview_bytes("u1", DEBUSSY_1, false)
            .await
            .unwrap();
        assert!(rewards.has_engagement("u1", DEBUSSY_1).await.unwrap());
        // Another user's open is their own signal, not u1's.
        assert!(!rewards.has_engagement("u2", DEBUSSY_1).await.unwrap());
    }

    #[tokio::test]
    async fn player_open_engagement_only_for_rateable_scores() {
        // A moderator opening a `rejected` score to review it is not "engagement":
        // the score isn't rateable, so nothing must reach the rewards store — but the
        // bytes are still served exactly as before.
        let (m, rewards) = module_with_rewards().await;
        assert_eq!(
            m.catalog_bytes_for_player(&PlayerCaller::privileged("mod1"), REJECTED_ID, None)
                .await
                .unwrap()
                .bytes
                .data,
            b"<score/>"
        );
        assert!(!rewards.has_engagement("mod1", REJECTED_ID).await.unwrap());
        // A pending candidate IS rateable, so opening it does record engagement.
        m.catalog_bytes_for_player(&PlayerCaller::privileged("mod1"), PENDING_ID, None)
            .await
            .unwrap();
        assert!(rewards.has_engagement("mod1", PENDING_ID).await.unwrap());
    }

    #[tokio::test]
    async fn player_open_still_gated_by_moderation_status() {
        // The engagement signal must not widen what the player can open: a normal
        // caller still gets not-found for pending/rejected, and records nothing.
        let (m, rewards) = module_with_rewards().await;
        for id in [PENDING_ID, REJECTED_ID] {
            assert!(matches!(
                m.catalog_bytes_for_player(&PlayerCaller::regular("u1"), id, None)
                    .await,
                Err(AppError::NotFound(_))
            ));
        }
        // PENDING_ID is rateable, so the signal fired before the bytes were refused —
        // harmless (the user did try to open it) and never a reason to fail the call.
        assert!(!rewards.has_engagement("u1", REJECTED_ID).await.unwrap());
    }

    #[tokio::test]
    async fn a_play_only_engagement_makes_a_later_rating_earn_coverage() {
        // The whole point of the widening: rate a score you PLAYED (never previewed
        // in the deck) and still earn coverage points.
        let (m, _rewards) = module_with_rewards().await;
        // Rating without any engagement earns nothing…
        let (_, points) = m
            .submit_rating("u1", DEBUSSY_1, "love", Some(5), false)
            .await
            .unwrap();
        assert_eq!(points, 0);
        // …but after a player open, a rating of a different score does earn.
        m.catalog_bytes_for_player(&PlayerCaller::privileged("u1"), PENDING_ID, None)
            .await
            .unwrap();
        let (_, points) = m
            .submit_rating("u1", PENDING_ID, "love", Some(5), false)
            .await
            .unwrap();
        assert!(points > 0, "a played score's rating must earn coverage");
    }

    // --- ETag / conditional fetch (change: add-offline-score-cache) ----------

    #[tokio::test]
    async fn catalog_bytes_expose_the_stored_hash_as_etag() {
        let m = moderated_module().await;
        let out = m.get_catalog_bytes(DEBUSSY_1, false, None).await.unwrap();
        assert!(!out.unchanged);
        assert_eq!(out.data, b"<score/>");
        // The ETag is the row's stored content hash, stable across fetches.
        assert_eq!(out.etag, format!("etag-{DEBUSSY_1}"));
        let again = m.get_catalog_bytes(DEBUSSY_1, false, None).await.unwrap();
        assert_eq!(again.etag, out.etag);
    }

    #[tokio::test]
    async fn catalog_bytes_conditional_fetch_skips_unchanged() {
        let m = moderated_module().await;
        let etag = format!("etag-{DEBUSSY_1}");
        // Matching hash → "unchanged", no bytes (the caller keeps its cached copy).
        let cond = m
            .get_catalog_bytes(DEBUSSY_1, false, Some(&etag))
            .await
            .unwrap();
        assert!(cond.unchanged);
        assert!(cond.data.is_empty());
        assert_eq!(cond.etag, etag);
        // A stale / non-matching hash → full bytes + the current hash.
        let changed = m
            .get_catalog_bytes(DEBUSSY_1, false, Some("stale-hash"))
            .await
            .unwrap();
        assert!(!changed.unchanged);
        assert_eq!(changed.data, b"<score/>");
        assert_eq!(changed.etag, etag);
    }

    #[tokio::test]
    async fn conditional_fetch_keeps_moderation_access_rules() {
        let m = moderated_module().await;
        // A normal caller supplying any hash for a pending score is still not-found —
        // the conditional path reveals nothing the unconditional path wouldn't.
        assert!(matches!(
            m.get_catalog_bytes(PENDING_ID, false, Some("whatever"))
                .await,
            Err(AppError::NotFound(_))
        ));
    }

    // --- offline-cache secret (change: add-offline-score-cache) ---------------

    #[tokio::test]
    async fn offline_cache_secret_is_created_once_and_stable_per_user() {
        let secrets = Arc::new(FakeOfflineSecretRepo::default());
        let (m, _repo, _store) = module(5, 7);
        let m = m.with_offline_secrets(secrets.clone());
        // First request mints a >= 32-byte secret and persists it.
        let first = m.offline_cache_secret("u1").await.unwrap();
        assert!(first.len() >= 32);
        assert_eq!(secrets.stored("u1").unwrap(), first);
        // Repeat requests return the SAME value (so a user's devices all agree).
        assert_eq!(m.offline_cache_secret("u1").await.unwrap(), first);
        // Owner-scoped: a different user gets a different secret.
        assert_ne!(m.offline_cache_secret("u2").await.unwrap(), first);
    }

    #[tokio::test]
    async fn rotate_offline_cache_secret_changes_the_returned_value() {
        let secrets = Arc::new(FakeOfflineSecretRepo::default());
        let (m, _repo, _store) = module(5, 7);
        let m = m.with_offline_secrets(secrets.clone());
        let before = m.offline_cache_secret("u1").await.unwrap();
        let rotated = m.rotate_offline_cache_secret("u1").await.unwrap();
        assert_ne!(rotated, before);
        // The next fetch returns the rotated value; caches derived from `before`
        // can no longer be re-derived (the kill-switch).
        assert_eq!(m.offline_cache_secret("u1").await.unwrap(), rotated);
    }

    #[tokio::test]
    async fn get_catalog_hit_gated_by_moderation_status() {
        let m = moderated_module().await;
        // Accepted metadata resolves for a normal caller.
        assert_eq!(
            m.get_catalog_hit(DEBUSSY_1, false, false).await.unwrap().id,
            DEBUSSY_1
        );
        for id in [PENDING_ID, REJECTED_ID] {
            // Pending/rejected are not-found for a normal caller…
            assert!(matches!(
                m.get_catalog_hit(id, false, false).await,
                Err(AppError::NotFound(_))
            ));
            // …but resolve for an authorised reviewer.
            assert_eq!(m.get_catalog_hit(id, true, false).await.unwrap().id, id);
        }
        // Unknown id → not-found even for a reviewer.
        assert!(matches!(
            m.get_catalog_hit("99999999-9999-7999-8999-999999999999", true, false)
                .await,
            Err(AppError::NotFound(_))
        ));
    }

    #[tokio::test]
    async fn save_catalog_score_refuses_an_unvalidated_score() {
        let m = moderated_module().await;
        // A normal user cannot save a pending/rejected score (it's invisible to
        // them, exactly as search hides it).
        for id in [PENDING_ID, REJECTED_ID] {
            assert!(matches!(
                m.save_catalog_score("u1", id, false).await,
                Err(AppError::NotFound(_))
            ));
        }
        // The accepted one saves fine.
        m.save_catalog_score("u1", DEBUSSY_1, false).await.unwrap();
    }

    // --- evaluate + sort (change: add-moderation-back-office) ----------------

    #[tokio::test]
    async fn set_moderation_status_accepts_rejects_and_requeues() {
        let m = moderated_module().await;
        // Accept the pending score → it becomes visible in the default search.
        m.set_moderation_status("mod-1", PENDING_ID, "accepted", None)
            .await
            .unwrap();
        let (hits, _) = m.search_catalog(q("", None, None, 50)).await.unwrap();
        assert!(hits.iter().any(|h| h.id == PENDING_ID));
        // Re-queue it back to pending → it leaves the accepted-only hub again.
        m.set_moderation_status("mod-1", PENDING_ID, "pending", None)
            .await
            .unwrap();
        let (hits, _) = m.search_catalog(q("", None, None, 50)).await.unwrap();
        assert!(!hits.iter().any(|h| h.id == PENDING_ID));
    }

    #[tokio::test]
    async fn set_moderation_status_rejects_unknown_id_and_bad_status() {
        let m = moderated_module().await;
        assert!(matches!(
            m.set_moderation_status(
                "mod-1",
                "99999999-9999-7999-8999-999999999999",
                "accepted",
                None
            )
            .await,
            Err(AppError::NotFound(_))
        ));
        assert!(matches!(
            m.set_moderation_status("mod-1", PENDING_ID, "bogus", None)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
    }

    #[tokio::test]
    async fn search_catalog_rejects_an_unknown_sort_field() {
        let m = moderated_module().await;
        let bad = CatalogQuery {
            sort: vec![crate::catalog_search::SortKey {
                field: "not_a_column".into(),
                descending: true,
            }],
            limit: 50,
            ..Default::default()
        };
        assert!(matches!(
            m.search_catalog(bad).await,
            Err(AppError::InvalidArgument(_))
        ));
    }

    // --- score ratings (change: add-app-score-rating) ------------------------

    /// A module over three accepted scores, exposing the shared rating repo so a
    /// test can assert single-row upsert, plus a small `min_count` so the
    /// re-review flag can be exercised without seeding a full quorum.
    fn rating_module() -> (ScoreModule, Arc<FakeScoreRatingRepo>) {
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(
                DEBUSSY_1,
                "Clair de Lune",
                "Claude Debussy",
                Some("advanced"),
            ),
            FakeCatalogRow::new(SATIE, "Gymnopédie", "Erik Satie", Some("beginner")),
        ]));
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings.clone(),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        )
        // N = 2 so two low ratings flag a score (the default N = 5 would need a quorum).
        .with_rating_config(RatingConfig {
            min_count: 2,
            review_threshold: 2.0,
        });
        (m, ratings)
    }

    #[tokio::test]
    async fn submit_rating_upserts_a_single_row_and_returns_the_aggregate() {
        let (m, ratings) = rating_module();
        // First rating: a verdict-only like (implied 3.5).
        let (agg, _points) = m
            .submit_rating("u1", DEBUSSY_1, "like", None, false)
            .await
            .unwrap();
        assert_eq!(agg.count, 1);
        assert_eq!(agg.like, 1);
        assert!((agg.avg_effective - 3.5).abs() < 1e-9);
        // The SAME user re-rates with explicit stars → the row is updated, not
        // duplicated, and the aggregate reflects the new value (5.0), not 3.5.
        let (agg, _points) = m
            .submit_rating("u1", DEBUSSY_1, "love", Some(5), false)
            .await
            .unwrap();
        assert_eq!(ratings.len(), 1); // one row per (user, score)
        assert_eq!(agg.count, 1);
        assert_eq!(agg.love, 1);
        assert_eq!(agg.like, 0);
        assert!((agg.avg_effective - 5.0).abs() < 1e-9);
    }

    #[tokio::test]
    async fn submit_rating_validates_verdict_and_stars() {
        let (m, ratings) = rating_module();
        // Unknown verdict → InvalidArgument, nothing recorded.
        assert!(matches!(
            m.submit_rating("u1", DEBUSSY_1, "meh", None, false).await,
            Err(AppError::InvalidArgument(_))
        ));
        // Stars out of range → InvalidArgument.
        assert!(matches!(
            m.submit_rating("u1", DEBUSSY_1, "like", Some(6), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            m.submit_rating("u1", DEBUSSY_1, "like", Some(0), false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(ratings.is_empty());
    }

    #[tokio::test]
    async fn submit_rating_allows_pending_accepted_rejects_rejected_or_unknown() {
        // change: rate-pending-scores — pending + accepted are rateable (community
        // helps moderate); rejected and unknown are not.
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(
                DEBUSSY_1,
                "Clair de Lune",
                "Claude Debussy",
                Some("advanced"),
            ),
            FakeCatalogRow::new(PENDING_ID, "Pending Piece", "Anon", Some("beginner"))
                .with_source("mutopia")
                .with_moderation_status("pending"),
            FakeCatalogRow::new(REJECTED_ID, "Rejected Piece", "Anon", Some("beginner"))
                .with_moderation_status("rejected"),
        ]));
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let m = ScoreModule::new(
            repo,
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings.clone(),
            store,
            5,
            7,
            8 * 1024 * 1024,
        );
        // Rejected / unknown ids are not rateable (not-found) and nothing is written.
        for id in [REJECTED_ID, "99999999-9999-7999-8999-999999999999"] {
            assert!(matches!(
                m.submit_rating("u1", id, "like", None, false).await,
                Err(AppError::NotFound(_))
            ));
        }
        assert!(ratings.is_empty());
        // A pending candidate rates fine (feeds the moderation backlog)…
        m.submit_rating("u1", PENDING_ID, "like", None, false)
            .await
            .unwrap();
        assert_eq!(ratings.len(), 1);
        // …and so does an accepted score.
        m.submit_rating("u1", DEBUSSY_1, "love", None, false)
            .await
            .unwrap();
        assert_eq!(ratings.len(), 2);
    }

    #[tokio::test]
    async fn my_score_rating_returns_the_callers_own_rating_only() {
        // change: add-post-play-rating-prompt — the player's "have I rated this?"
        // read. Owner-scoped, and fail-closed on ids the caller may not see.
        let (m, _ratings) = rating_module();
        // Never rated → None (the player prompts).
        assert_eq!(m.my_score_rating("u1", DEBUSSY_1).await.unwrap(), None);
        // After rating, the caller reads their own verdict + stars back.
        m.submit_rating("u1", DEBUSSY_1, "love", Some(5), false)
            .await
            .unwrap();
        assert_eq!(
            m.my_score_rating("u1", DEBUSSY_1).await.unwrap(),
            Some(UserRating {
                verdict: Verdict::Love,
                stars: Some(5),
            })
        );
        // A swipe-only rating reads back with no stars.
        m.submit_rating("u1", SATIE, "dislike", None, false)
            .await
            .unwrap();
        assert_eq!(
            m.my_score_rating("u1", SATIE).await.unwrap(),
            Some(UserRating {
                verdict: Verdict::Dislike,
                stars: None,
            })
        );
        // ANOTHER user's rating of the same score is invisible: u2 still reads None,
        // so u2 is still prompted.
        assert_eq!(m.my_score_rating("u2", DEBUSSY_1).await.unwrap(), None);
    }

    #[tokio::test]
    async fn my_score_rating_is_fail_closed_on_rejected_and_unknown_ids() {
        // A rejected or unknown id must be INDISTINGUISHABLE from an un-rated score
        // (no existence oracle) — `None`, not an error.
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(REJECTED_ID, "Rejected Piece", "Anon", Some("beginner"))
                .with_moderation_status("rejected"),
        ]));
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings.clone(),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        );
        // Seed a rating on the rejected score directly (bypassing the module's gate)
        // so the test proves the *status* gate hides it, not just the missing row.
        ratings
            .upsert("u1", REJECTED_ID, Verdict::Like, None)
            .await
            .unwrap();
        for id in [REJECTED_ID, "99999999-9999-7999-8999-999999999999"] {
            assert_eq!(m.my_score_rating("u1", id).await.unwrap(), None);
        }
    }

    #[tokio::test]
    async fn rating_deck_excludes_rated_and_orders_least_rated_first() {
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY_1, "A", "X", Some("beginner")).piano(),
            FakeCatalogRow::new(SATIE, "B", "Y", Some("beginner")).piano(),
            FakeCatalogRow::new(DEBUSSY_2, "C", "Z", Some("beginner")).piano(),
        ]));
        // Share the ratings view so the deck query sees what the module writes.
        catalog.set_rating_view(ratings.clone());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings.clone(),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        );
        // Other users rate SATIE twice and DEBUSSY_2 once; DEBUSSY_1 has none.
        m.submit_rating("other1", SATIE, "like", None, false)
            .await
            .unwrap();
        m.submit_rating("other2", SATIE, "like", None, false)
            .await
            .unwrap();
        m.submit_rating("other1", DEBUSSY_2, "like", None, false)
            .await
            .unwrap();
        // u1 rated nothing → all three, least-rated first (0, 1, 2 ratings).
        let deck = m.list_rating_deck("u1", 50, 0, false, None).await.unwrap();
        assert_eq!(
            deck.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_1, DEBUSSY_2, SATIE]
        );
        // u1 rates DEBUSSY_1 → it's excluded next time.
        m.submit_rating("u1", DEBUSSY_1, "love", None, false)
            .await
            .unwrap();
        let deck = m.list_rating_deck("u1", 50, 0, false, None).await.unwrap();
        assert_eq!(deck.len(), 2);
        assert!(!deck.iter().any(|h| h.id == DEBUSSY_1));
        // u1 rates the rest → the deck empties (natural last-card state).
        m.submit_rating("u1", DEBUSSY_2, "like", None, false)
            .await
            .unwrap();
        m.submit_rating("u1", SATIE, "dislike", None, false)
            .await
            .unwrap();
        assert!(
            m.list_rating_deck("u1", 50, 0, false, None)
                .await
                .unwrap()
                .is_empty()
        );
    }

    #[tokio::test]
    async fn rating_deck_sources_pending_and_accepted_never_rejected() {
        // change: rate-pending-scores — the deck sources pending + accepted so the
        // community can help clear the backlog; rejected is never offered.
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY_1, "A", "X", Some("beginner")).piano(),
            FakeCatalogRow::new(PENDING_ID, "P", "Q", Some("beginner"))
                .piano()
                .with_source("mutopia")
                .with_moderation_status("pending"),
            FakeCatalogRow::new(REJECTED_ID, "R", "S", Some("beginner"))
                .piano()
                .with_moderation_status("rejected"),
        ]));
        catalog.set_rating_view(ratings.clone());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings,
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        );
        let deck = m.list_rating_deck("u1", 50, 0, false, None).await.unwrap();
        let ids: Vec<&str> = deck.iter().map(|h| h.id.as_str()).collect();
        // Both the accepted and the pending score are offered; the rejected one never.
        assert!(ids.contains(&DEBUSSY_1));
        assert!(ids.contains(&PENDING_ID));
        assert!(!ids.contains(&REJECTED_ID));
        assert_eq!(ids.len(), 2);
    }

    #[tokio::test]
    async fn pending_score_from_a_review_first_source_is_out_of_the_communitys_reach() {
        // change: restrict-rating-deck-unreviewed-sources — hiding the card is not
        // enough: the id must not yield bytes or take a rating either, or a client
        // holding an older deck page would still fetch the score.
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY_1, "Accepted", "X", None).with_source("pdmx"),
            FakeCatalogRow::new(PENDING_ID, "Unreviewed", "Y", None)
                .with_source("pdmx")
                .with_moderation_status("pending"),
            FakeCatalogRow::new(SATIE, "Proposed", "Z", None)
                .proposed_by("u9")
                .with_moderation_status("pending"),
        ]));
        catalog.set_rating_view(ratings.clone());
        let store = Arc::new(FakeStore::default());
        for id in [DEBUSSY_1, PENDING_ID, SATIE] {
            store
                .put(&format!("safe/pdmx/{id}.mxl"), b"<score/>".to_vec())
                .await
                .unwrap();
        }
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings.clone(),
            store,
            5,
            7,
            8 * 1024 * 1024,
        );
        let deck = m.list_rating_deck("u1", 50, 0, false, None).await.unwrap();
        assert_eq!(
            deck.iter().map(|h| h.id.as_str()).collect::<Vec<_>>(),
            [DEBUSSY_1, SATIE]
        );
        assert!(matches!(
            m.rating_preview_bytes("u1", PENDING_ID, false).await,
            Err(AppError::NotFound(_))
        ));
        assert!(matches!(
            m.submit_rating("u1", PENDING_ID, "like", None, false).await,
            Err(AppError::NotFound(_))
        ));
        assert!(ratings.is_empty());
        for id in [DEBUSSY_1, SATIE] {
            m.rating_preview_bytes("u1", id, false).await.unwrap();
        }
        // A moderator still opens it, and accepting it brings it back.
        m.get_catalog_bytes(PENDING_ID, true, None).await.unwrap();
        m.set_moderation_status("mod-1", PENDING_ID, "accepted", None)
            .await
            .unwrap();
        m.rating_preview_bytes("u1", PENDING_ID, false)
            .await
            .unwrap();
        let deck = m.list_rating_deck("u1", 50, 0, false, None).await.unwrap();
        assert!(deck.iter().any(|h| h.id == PENDING_ID));
    }

    #[tokio::test]
    async fn rating_deck_deals_the_family_the_rater_asked_for() {
        // The rater chooses what to be dealt (all / piano / drums). Filtering
        // client-side would empty the pages instead — the deck is sourced
        // least-rated-first and paginated, so a page of 20 could yield 2.
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            FakeCatalogRow::new(DEBUSSY_1, "A", "X", Some("beginner")).piano(),
            FakeCatalogRow::new(SATIE, "B", "Y", Some("beginner")).percussion(),
            // Never classified: matches no set filter, dealt only to "all".
            FakeCatalogRow::new(PENDING_ID, "C", "Z", Some("beginner")),
        ]));
        catalog.set_rating_view(ratings.clone());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings,
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        );
        let ids =
            |deck: Vec<CatalogHit>| -> Vec<String> { deck.into_iter().map(|h| h.id).collect() };

        // No filter: everything the caller may see.
        let all = ids(m.list_rating_deck("u1", 50, 0, true, None).await.unwrap());
        assert_eq!(all.len(), 3);

        let piano = ids(m
            .list_rating_deck("u1", 50, 0, true, Some(crate::repo::Instrument::Keyboard))
            .await
            .unwrap());
        assert_eq!(piano, vec![DEBUSSY_1.to_string()]);

        let drums = ids(m
            .list_rating_deck("u1", 50, 0, true, Some(crate::repo::Instrument::Percussion))
            .await
            .unwrap());
        assert_eq!(drums, vec![SATIE.to_string()]);

        // Eligibility still bounds the choice: an ineligible rater asking for
        // drums is dealt nothing, not a different answer.
        assert!(
            m.list_rating_deck(
                "u1",
                50,
                0,
                false,
                Some(crate::repo::Instrument::Percussion)
            )
            .await
            .unwrap()
            .is_empty()
        );
    }

    #[tokio::test]
    async fn needs_review_flags_only_at_min_count_and_low_average() {
        let (m, _ratings) = rating_module(); // N = 2, T = 2.0
        // One dislike (1.5): below threshold, but only one vote → not flagged.
        m.submit_rating("u1", DEBUSSY_1, "dislike", None, false)
            .await
            .unwrap();
        assert!(!m.needs_review(DEBUSSY_1).await.unwrap());
        // A second dislike reaches the count with a low average → flagged now.
        m.submit_rating("u2", DEBUSSY_1, "dislike", None, false)
            .await
            .unwrap();
        assert!(m.needs_review(DEBUSSY_1).await.unwrap());
        // A separate score rated highly is never flagged.
        m.submit_rating("u1", SATIE, "love", None, false)
            .await
            .unwrap();
        m.submit_rating("u2", SATIE, "love", None, false)
            .await
            .unwrap();
        assert!(!m.needs_review(SATIE).await.unwrap());
        // …and its aggregate reads back for hub ranking.
        let agg = m.rating_aggregate(SATIE).await.unwrap();
        assert_eq!(agg.count, 2);
        assert_eq!(agg.love, 2);
        assert!((agg.avg_effective - 5.0).abs() < 1e-9);
    }

    #[tokio::test]
    async fn review_queue_returns_pending_plus_flagged_accepted_flagged_first() {
        let ratings = Arc::new(FakeScoreRatingRepo::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![
            // accepted, will be community-flagged (a quorum of dislikes)
            FakeCatalogRow::new(DEBUSSY_1, "Flagged", "X", Some("advanced")),
            // accepted, unrated → stays healthy, must NOT enter the queue
            FakeCatalogRow::new(SATIE, "Healthy", "Y", Some("beginner")),
            FakeCatalogRow::new(PENDING_ID, "Pending", "Z", Some("beginner"))
                .with_moderation_status("pending"),
            FakeCatalogRow::new(REJECTED_ID, "Rejected", "W", Some("beginner"))
                .with_moderation_status("rejected"),
        ]));
        // Share the ratings view so the search sees what the module writes.
        catalog.set_rating_view(ratings.clone());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            ratings.clone(),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        );
        // The search-path flag uses the default thresholds (N = 5, T = 2.0): five
        // dislikes on DEBUSSY_1 reach the quorum with a low average → flagged. SATIE
        // stays unrated (healthy) so it must not enter the queue.
        for u in ["u1", "u2", "u3", "u4", "u5"] {
            m.submit_rating(u, DEBUSSY_1, "dislike", None, false)
                .await
                .unwrap();
        }

        // Review-queue read, flagged-first ordering (the console's default sort).
        let q = CatalogQuery {
            review_queue: true,
            sort: vec![crate::catalog_search::SortKey {
                field: "needs_review".into(),
                descending: true,
            }],
            limit: 50,
            ..Default::default()
        };
        let (hits, total) = m.search_catalog(q).await.unwrap();
        let ids: Vec<&str> = hits.iter().map(|h| h.id.as_str()).collect();
        // The work list = pending + flagged accepted; healthy accepted and rejected
        // are excluded, and the flagged re-review is surfaced first.
        assert_eq!(total, 2);
        assert_eq!(ids, [DEBUSSY_1, PENDING_ID]);
        let flagged_hit = hits.iter().find(|h| h.id == DEBUSSY_1).unwrap();
        let pending_hit = hits.iter().find(|h| h.id == PENDING_ID).unwrap();
        assert!(flagged_hit.needs_review);
        assert_eq!(flagged_hit.moderation_status.as_deref(), Some("accepted"));
        assert!(!pending_hit.needs_review); // pending scores are never flagged
        assert_eq!(pending_hit.moderation_status.as_deref(), Some("pending"));

        // A normal hub search (no review_queue / moderation sort) never exposes the
        // flag — the gate keeps the app hub's query cheap and status-blind.
        let (hub_hits, _) = m
            .search_catalog(CatalogQuery {
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        let hub_flagged = hub_hits.iter().find(|h| h.id == DEBUSSY_1).unwrap();
        assert!(!hub_flagged.needs_review);
    }

    // --- private-library collections (change: add-private-score-catalog) -----

    /// A module wired with collections + user scores, both fakes exposed.
    fn collections_module() -> (
        ScoreModule,
        Arc<FakeUserScoreRepo>,
        Arc<crate::user_collections::FakeUserCollectionRepo>,
    ) {
        let repo = Arc::new(FakeUserScoreRepo::default());
        let cols = Arc::new(crate::user_collections::FakeUserCollectionRepo::default());
        let m = ScoreModule::new(
            repo.clone(),
            Arc::new(FakeCatalogSearchRepo::default()),
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        )
        .with_collections(cols.clone());
        (m, repo, cols)
    }

    #[tokio::test]
    async fn collection_create_rename_delete_is_owner_scoped() {
        let (m, _repo, _cols) = collections_module();
        let c = m.create_collection("u1", "  Chopin  ").await.unwrap();
        assert_eq!(
            c.name, "Chopin",
            "the name is trimmed, not otherwise touched"
        );
        assert_eq!(m.list_collections("u1").await.unwrap().len(), 1);
        // Another account sees nothing of it.
        assert!(m.list_collections("u2").await.unwrap().is_empty());

        m.rename_collection("u1", &c.id, "Nocturnes").await.unwrap();
        assert_eq!(m.list_collections("u1").await.unwrap()[0].name, "Nocturnes");

        // Neither renaming nor deleting works from another account.
        assert!(matches!(
            m.rename_collection("u2", &c.id, "Stolen").await,
            Err(AppError::NotFound(_))
        ));
        assert!(matches!(
            m.delete_collection("u2", &c.id).await,
            Err(AppError::NotFound(_))
        ));

        m.delete_collection("u1", &c.id).await.unwrap();
        assert!(m.list_collections("u1").await.unwrap().is_empty());
    }

    #[tokio::test]
    async fn collection_names_collide_case_insensitively() {
        let (m, _repo, _cols) = collections_module();
        m.create_collection("u1", "Chopin").await.unwrap();
        assert!(matches!(
            m.create_collection("u1", "chopin").await,
            Err(AppError::AlreadyExists(_))
        ));
        // Another owner may hold the same name.
        m.create_collection("u2", "Chopin").await.unwrap();
        // Renaming onto a sibling's name collides too...
        let other = m.create_collection("u1", "Etudes").await.unwrap();
        assert!(matches!(
            m.rename_collection("u1", &other.id, "CHOPIN").await,
            Err(AppError::AlreadyExists(_))
        ));
        // ...but renaming a collection to its own current name is fine.
        m.rename_collection("u1", &other.id, "Etudes")
            .await
            .unwrap();
    }

    #[tokio::test]
    async fn collection_name_must_be_present_and_bounded() {
        let (m, _repo, _cols) = collections_module();
        assert!(matches!(
            m.create_collection("u1", "   ").await,
            Err(AppError::InvalidArgument(_))
        ));
        let too_long = "x".repeat(COLLECTION_NAME_MAX + 1);
        assert!(matches!(
            m.create_collection("u1", &too_long).await,
            Err(AppError::InvalidArgument(_))
        ));
    }

    #[tokio::test]
    async fn a_score_lives_in_several_collections_and_membership_is_idempotent() {
        let (m, _repo, cols) = collections_module();
        let a = m.create_collection("u1", "A").await.unwrap();
        let b = m.create_collection("u1", "B").await.unwrap();
        cols.own_score("u1", "s1");

        m.add_to_collection("u1", &a.id, "s1").await.unwrap();
        m.add_to_collection("u1", &b.id, "s1").await.unwrap();
        // Adding twice creates no duplicate.
        m.add_to_collection("u1", &a.id, "s1").await.unwrap();
        assert_eq!(cols.items().len(), 2);

        // Removing from one leaves the other; removing twice is a no-op success.
        m.remove_from_collection("u1", &a.id, "s1").await.unwrap();
        m.remove_from_collection("u1", &a.id, "s1").await.unwrap();
        assert_eq!(cols.items(), vec![(b.id.clone(), "s1".to_string())]);
    }

    #[tokio::test]
    async fn membership_refuses_a_collection_or_score_that_is_not_the_callers() {
        let (m, _repo, cols) = collections_module();
        let mine = m.create_collection("u1", "Mine").await.unwrap();
        let theirs = m.create_collection("u2", "Theirs").await.unwrap();
        cols.own_score("u1", "s1");

        // Someone else's collection.
        assert!(matches!(
            m.add_to_collection("u1", &theirs.id, "s1").await,
            Err(AppError::NotFound(_))
        ));
        // My collection, but not my score.
        assert!(matches!(
            m.add_to_collection("u1", &mine.id, "not-mine").await,
            Err(AppError::NotFound(_))
        ));
        assert!(cols.items().is_empty());
    }

    #[tokio::test]
    async fn deleting_a_collection_keeps_every_score() {
        let (m, repo, cols) = collections_module();
        let rec = upload_one(&m, "u1").await;
        let c = m.create_collection("u1", "A").await.unwrap();
        cols.own_score("u1", &rec.id);
        m.add_to_collection("u1", &c.id, &rec.id).await.unwrap();

        m.delete_collection("u1", &c.id).await.unwrap();

        assert_eq!(repo.rows().len(), 1, "the upload survives its collection");
        assert!(cols.items().is_empty(), "memberships cascade");
    }

    #[tokio::test]
    async fn listing_a_collection_returns_the_owners_scores_newest_added_first() {
        let (m, _repo, cols) = collections_module();
        let first = upload_one(&m, "u1").await;
        let second_xml = VALID.replace("Test Piece", "Second");
        let second = m
            .upload(
                "u1",
                input(&second_xml, "beginner", "own_work", true),
                false,
            )
            .await
            .unwrap();
        let c = m.create_collection("u1", "A").await.unwrap();
        cols.own_score("u1", &first.id);
        cols.own_score("u1", &second.id);
        m.add_to_collection("u1", &c.id, &first.id).await.unwrap();
        m.add_to_collection("u1", &c.id, &second.id).await.unwrap();

        let listed = m.list_in_collection("u1", &c.id).await.unwrap();
        assert_eq!(
            listed.iter().map(|s| s.id.as_str()).collect::<Vec<_>>(),
            vec![second.id.as_str(), first.id.as_str()]
        );
        // Reading another account's collection is a not-found, never a listing.
        assert!(matches!(
            m.list_in_collection("u2", &c.id).await,
            Err(AppError::NotFound(_))
        ));
    }

    /// A membership whose score is gone (deleted upload) must not surface as a
    /// phantom entry: the listing intersects with what the owner actually has.
    #[tokio::test]
    async fn a_membership_without_a_score_is_skipped_by_the_listing() {
        let (m, _repo, cols) = collections_module();
        let rec = upload_one(&m, "u1").await;
        let c = m.create_collection("u1", "A").await.unwrap();
        cols.own_score("u1", &rec.id);
        cols.own_score("u1", "ghost");
        m.add_to_collection("u1", &c.id, "ghost").await.unwrap();
        m.add_to_collection("u1", &c.id, &rec.id).await.unwrap();

        let listed = m.list_in_collection("u1", &c.id).await.unwrap();
        assert_eq!(listed.len(), 1);
        assert_eq!(listed[0].id, rec.id);
    }

    /// Filing a catalogue piece (change: restyle-music-app): once per collection, never a
    /// favourite, last filed first, and gone from the list out of its last collection.
    #[tokio::test]
    async fn a_catalogue_piece_is_filed_listed_and_taken_out() {
        let (m, _cat, library) = catalog_module();
        let m = m.with_collections(Arc::new(
            crate::user_collections::FakeUserCollectionRepo::default(),
        ));
        let c = m.create_collection("u1", "June concert").await.unwrap();
        for piece in [SATIE, DEBUSSY_1, DEBUSSY_1] {
            m.file_catalog_score("u1", &c.id, piece, false)
                .await
                .unwrap();
        }
        assert_eq!(library.count("u1"), 0, "filing is not saving");

        let (hits, filed) = m.list_filed_catalog_scores("u1", false).await.unwrap();
        let ids: Vec<_> = hits.iter().map(|h| h.id.as_str()).collect();
        assert_eq!(ids, [DEBUSSY_1, SATIE]);
        assert_eq!(filed[SATIE], std::slice::from_ref(&c.id));

        for _ in 0..2 {
            m.unfile_catalog_score("u1", &c.id, SATIE).await.unwrap();
        }
        let (hits, _) = m.list_filed_catalog_scores("u1", false).await.unwrap();
        assert_eq!(hits.len(), 1);
        m.delete_collection("u1", &c.id).await.unwrap();
        let (hits, _) = m.list_filed_catalog_scores("u1", false).await.unwrap();
        assert!(hits.is_empty());
    }

    #[tokio::test]
    async fn filing_refuses_an_unknown_piece_and_a_foreign_collection() {
        let (m, _cat, _library) = catalog_module();
        let m = m.with_collections(Arc::new(
            crate::user_collections::FakeUserCollectionRepo::default(),
        ));
        let mine = m.create_collection("u1", "Mine").await.unwrap();
        let unknown = "99999999-9999-7999-8999-999999999999";
        let refused = [
            m.file_catalog_score("u1", &mine.id, unknown, false).await,
            m.file_catalog_score("u2", &mine.id, SATIE, false).await,
            m.unfile_catalog_score("u2", &mine.id, SATIE).await,
        ];
        for r in refused {
            assert!(matches!(r, Err(AppError::NotFound(_))));
        }
        let (hits, _) = m.list_filed_catalog_scores("u1", false).await.unwrap();
        assert!(hits.is_empty());
    }

    /// An unwired deployment refuses loudly rather than reporting "no collections".
    #[tokio::test]
    async fn collections_refuse_when_the_store_is_unwired() {
        let (m, _repo, _store) = module(5, 7);
        assert!(matches!(
            m.list_collections("u1").await,
            Err(AppError::Config(_))
        ));
        assert!(matches!(
            m.create_collection("u1", "A").await,
            Err(AppError::Config(_))
        ));
    }

    // --- private-score takedown (change: add-private-score-catalog) ----------

    /// A module wired with the admin surface; the store is shared so a test can
    /// assert the object was cleaned up too.
    fn takedown_module() -> (
        ScoreModule,
        Arc<crate::user_score_admin::FakeUserScoreAdminRepo>,
        Arc<FakeStore>,
    ) {
        let store = Arc::new(FakeStore::default());
        let admin = Arc::new(crate::user_score_admin::FakeUserScoreAdminRepo::default());
        let m = ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            Arc::new(FakeCatalogSearchRepo::default()),
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store.clone(),
            5,
            7,
            8 * 1024 * 1024,
        )
        .with_score_admin(admin.clone());
        (m, admin, store)
    }

    /// Seed one score into the admin surface (and its object into the store).
    async fn seed_admin_score(
        admin: &crate::user_score_admin::FakeUserScoreAdminRepo,
        store: &FakeStore,
        id: &str,
        owner: &str,
        title: &str,
    ) -> UserScore {
        let meta = ScoreMeta {
            title: Some(title.into()),
            ..Default::default()
        };
        let s = UserScore {
            id: id.into(),
            owner_id: owner.into(),
            level: "beginner".into(),
            rights_basis: "own_work".into(),
            rights_ack: true,
            sha256: format!("sha-{id}"),
            size_bytes: 10,
            object_key: format!("user-scores/{owner}/{id}.mxl"),
            created_at: 1,
            favorite: false,
            proposed_catalog_id: None,
            meta,
        };
        store.put(&s.object_key, vec![1, 2, 3]).await.unwrap();
        admin.seed(s.clone());
        s
    }

    #[tokio::test]
    async fn takedown_search_needs_a_criterion_and_matches_owner_or_title() {
        let (m, admin, store) = takedown_module();
        seed_admin_score(&admin, &store, "s1", "u1", "Clair de Lune").await;
        seed_admin_score(&admin, &store, "s2", "u2", "Gymnopedie").await;

        // A criterion-less lookup is refused: this answers a notice, it is not a
        // browser over everyone's private library.
        assert!(matches!(
            m.admin_search_user_scores(None, None, 20, 0).await,
            Err(AppError::InvalidArgument(_))
        ));
        assert!(matches!(
            m.admin_search_user_scores(Some("  "), Some(""), 20, 0)
                .await,
            Err(AppError::InvalidArgument(_))
        ));

        // By owner.
        let by_owner = m
            .admin_search_user_scores(Some("u1"), None, 20, 0)
            .await
            .unwrap();
        assert_eq!(by_owner.len(), 1);
        assert_eq!(by_owner[0].id, "s1");

        // By case-insensitive title fragment.
        let by_title = m
            .admin_search_user_scores(None, Some("gymno"), 20, 0)
            .await
            .unwrap();
        assert_eq!(by_title.len(), 1);
        assert_eq!(by_title[0].id, "s2");
    }

    #[tokio::test]
    async fn takedown_search_limit_is_clamped() {
        let (m, admin, store) = takedown_module();
        for i in 0..60 {
            seed_admin_score(&admin, &store, &format!("s{i}"), "u1", "T").await;
        }
        let hits = m
            .admin_search_user_scores(Some("u1"), None, 10_000, 0)
            .await
            .unwrap();
        assert_eq!(hits.len(), TAKEDOWN_SEARCH_MAX_LIMIT as usize);
    }

    /// The audit row is written BEFORE the deletion and carries what identifies the
    /// content after it is gone — that ordering is the requirement, not a detail.
    #[tokio::test]
    async fn takedown_audits_then_removes_row_and_object() {
        let (m, admin, store) = takedown_module();
        let s = seed_admin_score(&admin, &store, "s1", "u1", "Clair de Lune").await;

        m.admin_remove_user_score("admin-1", "s1", "  DMCA notice #42  ")
            .await
            .unwrap();

        let audit = admin.takedowns();
        assert_eq!(audit.len(), 1);
        assert_eq!(audit[0].user_score_id, "s1");
        assert_eq!(audit[0].owner_id, "u1");
        assert_eq!(audit[0].admin_id, "admin-1");
        assert_eq!(audit[0].sha256, s.sha256);
        assert_eq!(audit[0].title.as_deref(), Some("Clair de Lune"));
        assert_eq!(audit[0].reason, "DMCA notice #42", "the reason is trimmed");

        assert!(admin.scores().is_empty(), "the row is gone");
        assert!(!store.contains(&s.object_key), "the object is gone");
    }

    #[tokio::test]
    async fn takedown_refuses_without_a_reason_and_deletes_nothing() {
        let (m, admin, store) = takedown_module();
        let s = seed_admin_score(&admin, &store, "s1", "u1", "T").await;

        assert!(matches!(
            m.admin_remove_user_score("admin-1", "s1", "   ").await,
            Err(AppError::InvalidArgument(_))
        ));
        assert_eq!(admin.scores().len(), 1);
        assert!(store.contains(&s.object_key));
        assert!(
            admin.takedowns().is_empty(),
            "no audit for a refused removal"
        );
    }

    #[tokio::test]
    async fn takedown_of_an_unknown_score_is_not_found_and_writes_no_audit() {
        let (m, admin, _store) = takedown_module();
        assert!(matches!(
            m.admin_remove_user_score("admin-1", "ghost", "notice")
                .await,
            Err(AppError::NotFound(_))
        ));
        assert!(admin.takedowns().is_empty());
    }

    #[tokio::test]
    async fn takedown_refuses_when_the_admin_surface_is_unwired() {
        let (m, _repo, _store) = module(5, 7);
        assert!(matches!(
            m.admin_remove_user_score("a", "s", "r").await,
            Err(AppError::Config(_))
        ));
    }

    // --- catalog proposal (change: add-score-catalog-proposal) --------------

    /// A module with fresh user-scores + catalog + store fakes, all three exposed so a
    /// propose test can upload, seed catalog content matches, and assert both sides.
    fn propose_module() -> (
        ScoreModule,
        Arc<FakeUserScoreRepo>,
        Arc<FakeCatalogSearchRepo>,
        Arc<FakeStore>,
    ) {
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let catalog = Arc::new(FakeCatalogSearchRepo::default());
        let m = ScoreModule::new(
            repo.clone(),
            catalog.clone(),
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store.clone(),
            5,
            7,
            8 * 1024 * 1024,
        );
        (m, repo, catalog, store)
    }

    async fn upload_one(m: &ScoreModule, owner: &str) -> UserScore {
        m.upload(owner, input(VALID, "beginner", "own_work", true), false)
            .await
            .unwrap()
    }

    #[tokio::test]
    async fn propose_fresh_creates_pending_row_attributed_and_linked() {
        let (m, repo, catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;
        m.propose("u1", &rec.id, "CC-BY-4.0", true, None, false, false)
            .await
            .unwrap();
        // A catalog row now exists for this content, pending, attributed to u1.
        let (cid, status) = catalog.find_by_sha(&rec.sha256).await.unwrap().unwrap();
        assert_eq!(status, "pending");
        let hit = catalog.hit_by_id(&cid, true).await.unwrap().unwrap();
        assert_eq!(hit.proposed_by.as_deref(), Some("u1"));
        assert_eq!(hit.source, "user-proposal");
        // The private score is linked back to the catalog row.
        let linked = repo
            .rows()
            .into_iter()
            .find(|r| r.id == rec.id)
            .unwrap()
            .proposed_catalog_id;
        assert_eq!(linked.as_deref(), Some(cid.as_str()));
    }

    #[tokio::test]
    async fn propose_by_admin_is_auto_accepted() {
        let (m, _repo, catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;
        m.propose("u1", &rec.id, "CC-BY-4.0", true, None, true, false)
            .await
            .unwrap();
        let (_, status) = catalog.find_by_sha(&rec.sha256).await.unwrap().unwrap();
        assert_eq!(status, "accepted");
    }

    /// The personal-use guard (change: add-private-score-catalog). The proposal
    /// declares a permissive licence AND a valid attestation — everything the propose
    /// path normally needs — but the STORED basis wins, so nothing reaches the catalog:
    /// no row, no bytes copy, no moderation entry, no link back.
    #[tokio::test]
    async fn propose_refuses_a_private_use_score_despite_a_permissive_licence() {
        let (m, repo, catalog, store) = propose_module();
        let rec = m
            .upload(
                "u1",
                input(VALID, "beginner", PRIVATE_USE_BASIS, true),
                false,
            )
            .await
            .unwrap();
        let stored_objects = store.len();

        let err = m
            .propose("u1", &rec.id, "CC-BY-4.0", true, None, false, false)
            .await
            .unwrap_err();
        assert!(matches!(err, AppError::FailedPrecondition(_)), "{err:?}");

        // No catalog row for this content, and no second object written.
        assert!(catalog.find_by_sha(&rec.sha256).await.unwrap().is_none());
        assert_eq!(store.len(), stored_objects);
        // The private row is untouched — still unlinked.
        let row = repo.rows().into_iter().find(|r| r.id == rec.id).unwrap();
        assert!(row.proposed_catalog_id.is_none());
    }

    /// The guard is about the basis, not the caller: an admin proposing their own
    /// personal-use import is refused the same way (an admin proposal is
    /// auto-accepted, so a leak here would land straight in the public catalog).
    #[tokio::test]
    async fn propose_refuses_a_private_use_score_even_for_an_admin() {
        let (m, _repo, catalog, _store) = propose_module();
        let rec = m
            .upload(
                "u1",
                input(VALID, "beginner", PRIVATE_USE_BASIS, true),
                false,
            )
            .await
            .unwrap();
        assert!(matches!(
            m.propose("u1", &rec.id, "CC-BY-4.0", true, None, true, false)
                .await,
            Err(AppError::FailedPrecondition(_))
        ));
        assert!(catalog.find_by_sha(&rec.sha256).await.unwrap().is_none());
    }

    #[tokio::test]
    async fn propose_requires_licence_ack_and_ownership() {
        let (m, _repo, _catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;
        // Missing attestation.
        assert!(matches!(
            m.propose("u1", &rec.id, "CC-BY-4.0", false, None, false, false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        // Empty licence declaration.
        assert!(matches!(
            m.propose("u1", &rec.id, "  ", true, None, false, false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        // Not the owner / unknown score.
        assert!(matches!(
            m.propose("u2", &rec.id, "CC-BY-4.0", true, None, false, false)
                .await,
            Err(AppError::NotFound(_))
        ));
    }

    /// Uploading alone never bridges to the public corpus: absent an explicit `propose`,
    /// the private score is invisible to the hub search, to the moderator review queue and
    /// to the privileged all-statuses read, and no catalog row exists for its content —
    /// while it stays listed (un-proposed) in its owner's contributions.
    #[tokio::test]
    async fn un_proposed_score_is_absent_from_every_catalog_read_path() {
        let (m, _repo, catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;

        // No catalog row was materialised for the uploaded content.
        assert!(catalog.find_by_sha(&rec.sha256).await.unwrap().is_none());

        // Public hub search (accepted-only gate).
        let (hub, hub_total) = m
            .search_catalog(CatalogQuery {
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        assert!(hub.is_empty());
        assert_eq!(hub_total, 0);

        // Moderator review queue (pending + flagged).
        let (queue, queue_total) = m
            .search_catalog(CatalogQuery {
                review_queue: true,
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        assert!(queue.is_empty());
        assert_eq!(queue_total, 0);

        // Even the console's privileged all-statuses catalog table sees nothing.
        let (all, _) = m
            .search_catalog(CatalogQuery {
                all_statuses: true,
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        assert!(all.is_empty());

        // …and the owner still has it, reported as not proposed.
        let mine = m.list_contributions("u1").await.unwrap();
        assert_eq!(mine.len(), 1);
        assert_eq!(mine[0].0.id, rec.id);
        assert_eq!(mine[0].1, None);
    }

    #[tokio::test]
    async fn propose_of_non_rejected_content_is_a_duplicate() {
        let (m, _repo, catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;
        // Seed an already-accepted catalog row with the same content.
        catalog.set_rows(vec![
            FakeCatalogRow::new("existing", "T", "C", None)
                .with_sha(&rec.sha256)
                .with_moderation_status("accepted"),
        ]);
        let err = m
            .propose("u1", &rec.id, "CC-BY-4.0", true, None, false, false)
            .await
            .unwrap_err();
        assert!(matches!(err, AppError::AlreadyExists(_)));
    }

    #[tokio::test]
    async fn reproposing_a_rejected_score_reopens_it_and_needs_a_justification() {
        let (m, _repo, catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;
        // Its content is already in the catalog as a rejected row.
        catalog.set_rows(vec![
            FakeCatalogRow::new("rej", "T", "C", None)
                .with_sha(&rec.sha256)
                .with_moderation_status("rejected"),
        ]);
        // Without a justification → refused, still rejected.
        assert!(matches!(
            m.propose("u1", &rec.id, "CC-BY-4.0", true, None, false, false)
                .await,
            Err(AppError::InvalidArgument(_))
        ));
        assert_eq!(
            catalog.find_by_sha(&rec.sha256).await.unwrap().unwrap().1,
            "rejected"
        );
        // With a justification → the SAME row reopens to pending, re-attributed.
        m.propose(
            "u1",
            &rec.id,
            "CC-BY-4.0",
            true,
            Some("fixed the wrong key signature"),
            false,
            false,
        )
        .await
        .unwrap();
        let hit = catalog.hit_by_id("rej", true).await.unwrap().unwrap();
        assert_eq!(hit.moderation_status.as_deref(), Some("pending"));
        assert_eq!(hit.proposed_by.as_deref(), Some("u1"));
        assert_eq!(
            hit.resubmission_note.as_deref(),
            Some("fixed the wrong key signature")
        );
    }

    #[tokio::test]
    async fn list_contributions_reports_status_and_rejection_reason() {
        let (m, _repo, catalog, _s) = propose_module();
        let rec = upload_one(&m, "u1").await;
        m.propose("u1", &rec.id, "CC-BY-4.0", true, None, false, false)
            .await
            .unwrap();
        let (cid, _) = catalog.find_by_sha(&rec.sha256).await.unwrap().unwrap();
        // Pending right after proposing.
        let listed = m.list_contributions("u1").await.unwrap();
        assert_eq!(listed[0].1.as_deref(), Some("pending"));
        assert_eq!(listed[0].2, None);
        // A moderator rejects with a reason → surfaced to the proposer.
        m.set_moderation_status("mod-1", &cid, "rejected", Some("poor scan"))
            .await
            .unwrap();
        let listed = m.list_contributions("u1").await.unwrap();
        assert_eq!(listed[0].1.as_deref(), Some("rejected"));
        assert_eq!(listed[0].2.as_deref(), Some("poor scan"));
    }

    #[tokio::test]
    async fn attach_review_attribution_resolves_pseudo_and_public_credit_is_gated() {
        use cymbra_user_port::{Account, MockUserPort, PlayerProfile, Visibility};
        let (base, _repo, catalog, _s) = propose_module();
        let rec = upload_one(&base, "u1").await;
        base.propose("u1", &rec.id, "CC-BY-4.0", true, None, true, false) // admin → accepted
            .await
            .unwrap();
        let (cid, _) = catalog.find_by_sha(&rec.sha256).await.unwrap().unwrap();

        // Privileged read: get_account resolves the pseudo regardless of visibility.
        let mut acct_user = MockUserPort::new();
        acct_user.expect_get_account().returning(|uid| {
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
        let m = base.with_user(Arc::new(acct_user));
        let mut hits = vec![catalog.hit_by_id(&cid, true).await.unwrap().unwrap()];
        m.attach_review_attribution(&mut hits).await;
        assert_eq!(hits[0].proposer_display_name.as_deref(), Some("alice"));

        // Public read, PUBLIC profile → credit present, raw id + privileged fields stripped.
        let mut pub_user = MockUserPort::new();
        pub_user
            .expect_get_player_profile()
            .returning(|_, target, _| {
                Ok(PlayerProfile {
                    user_id: target.to_string(),
                    handle: Some("alice".into()),
                    display_name: Some("Alice".into()),
                    visibility: Visibility::Public,
                })
            });
        let mp = propose_public(catalog.clone(), Arc::new(pub_user));
        let mut hits = vec![catalog.hit_by_id(&cid, true).await.unwrap().unwrap()];
        mp.attach_public_credit(
            &mut hits,
            chrono::NaiveDate::from_ymd_opt(2026, 8, 3).unwrap(),
        )
        .await;
        assert_eq!(hits[0].contributor_credit.as_deref(), Some("alice"));
        assert!(hits[0].proposed_by.is_none());
        assert!(hits[0].review_reason.is_none());

        // Public read, PRIVATE profile (fail-closed NotFound) → no credit.
        let mut priv_user = MockUserPort::new();
        priv_user
            .expect_get_player_profile()
            .returning(|_, _, _| Err(cymbra_platform::AppError::NotFound("private".into())));
        let mp = propose_public(catalog.clone(), Arc::new(priv_user));
        let mut hits = vec![catalog.hit_by_id(&cid, true).await.unwrap().unwrap()];
        mp.attach_public_credit(
            &mut hits,
            chrono::NaiveDate::from_ymd_opt(2026, 8, 3).unwrap(),
        )
        .await;
        assert!(hits[0].contributor_credit.is_none());
    }

    #[tokio::test]
    async fn search_all_statuses_and_source_filter() {
        // moderated_module seeds accepted + rejected `pdmx` rows and a pending
        // `mutopia` one.
        let m = moderated_module().await;
        // `all_statuses` (privileged): every moderation status is returned.
        let (all, _) = m
            .search_catalog(CatalogQuery {
                all_statuses: true,
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        assert_eq!(all.len(), 3);
        // Source filter composes: `pdmx` keeps its two, `user-proposal` keeps none.
        let (pdmx, _) = m
            .search_catalog(CatalogQuery {
                all_statuses: true,
                source: Some("pdmx".into()),
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        assert_eq!(pdmx.len(), 2);
        let (proposals, _) = m
            .search_catalog(CatalogQuery {
                all_statuses: true,
                source: Some("user-proposal".into()),
                limit: 50,
                ..Default::default()
            })
            .await
            .unwrap();
        assert!(proposals.is_empty());
    }

    /// A bare module over an existing catalog fake + a wired user directory, for the
    /// read-enrichment (attribution/credit) assertions.
    fn propose_public(
        catalog: Arc<FakeCatalogSearchRepo>,
        user: Arc<dyn cymbra_user_port::UserPort>,
    ) -> ScoreModule {
        ScoreModule::new(
            Arc::new(FakeUserScoreRepo::default()),
            catalog,
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            Arc::new(FakeStore::default()),
            5,
            7,
            8 * 1024 * 1024,
        )
        .with_user(user)
    }

    // --- the drum gate (change: add-drums-access) --------------------------
    //
    // One test per gated path for the ineligible case: a predicate tested once
    // in isolation does not prove the call sites use it. Plus the carve-outs
    // (own uploads) and the no-regression invariant (`unknown` stays served).

    /// A minimal percussion score (valid once the gate counts unpitched notes):
    /// a declared snare (1-based `midi-unpitched` 39 → GM 38) and one note.
    const DRUM_XML: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0">
  <work><work-title>Basic Groove</work-title></work>
  <part-list><score-part id="P1">
    <score-instrument id="P1-I38"><instrument-name>Snare Drum</instrument-name></score-instrument>
    <midi-instrument id="P1-I38"><midi-unpitched>39</midi-unpitched></midi-instrument>
  </score-part></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions><clef><sign>percussion</sign><line>2</line></clef></attributes>
    <note><unpitched><display-step>C</display-step><display-octave>5</display-octave></unpitched><duration>4</duration><instrument id="P1-I38"/><voice>1</voice></note>
  </measure></part></score-partwise>"#;

    const DRUM_ID: &str = "99999999-9999-7999-8999-999999999999";
    const KEY_ID: &str = "88888888-8888-7888-8888-888888888888";
    const UNK_ID: &str = "77777777-7777-7777-8777-777777777777";

    /// A module over a catalog holding one percussion, one keyboard and one
    /// unclassified row, with each row's bytes in the store.
    async fn drum_module() -> (ScoreModule, Arc<FakeCatalogSearchRepo>) {
        let repo = Arc::new(FakeUserScoreRepo::default());
        let store = Arc::new(FakeStore::default());
        let drum = FakeCatalogRow::new(DRUM_ID, "Groove", "Anon", Some("beginner")).percussion();
        let key = FakeCatalogRow::new(KEY_ID, "Sonata", "Anon", Some("beginner")).piano();
        let unk = FakeCatalogRow::new(UNK_ID, "Mystery", "Anon", Some("beginner"));
        for r in [&drum, &key, &unk] {
            store
                .put(&r.object_key, DRUM_XML.as_bytes().to_vec())
                .await
                .unwrap();
        }
        let catalog = Arc::new(FakeCatalogSearchRepo::with(vec![drum, key, unk]));
        let m = ScoreModule::new(
            repo,
            catalog.clone(),
            Arc::new(FakeUserLibraryRepo::default()),
            Arc::new(FakeScoreRatingRepo::default()),
            store,
            5,
            7,
            8 * 1024 * 1024,
        );
        (m, catalog)
    }

    fn not_found(e: AppError) -> bool {
        matches!(e, AppError::NotFound(_))
    }

    #[tokio::test]
    async fn drum_gate_search_withholds_percussion_from_the_ineligible() {
        let (m, _c) = drum_module().await;
        let mut query = q("", None, None, 50);
        query.eligible_for_percussion = false;
        let (hits, total) = m.search_catalog(query).await.unwrap();
        let ids: Vec<&str> = hits.iter().map(|h| h.id.as_str()).collect();
        // The keyboard AND the unclassified row are served — withholding
        // `unknown` would hide the existing corpus (the no-regression
        // invariant) — the percussion one is not, and the paging total agrees.
        assert!(ids.contains(&KEY_ID) && ids.contains(&UNK_ID));
        assert!(!ids.contains(&DRUM_ID));
        assert_eq!(total, 2);

        let mut query = q("", None, None, 50);
        query.eligible_for_percussion = true;
        let (hits, _) = m.search_catalog(query).await.unwrap();
        assert!(hits.iter().any(|h| h.id == DRUM_ID));
    }

    #[tokio::test]
    async fn drum_gate_metadata_and_bytes_by_id_answer_as_unknown() {
        let (m, _c) = drum_module().await;
        // Full metadata by id (GetCatalogScore).
        assert!(not_found(
            m.get_catalog_hit(DRUM_ID, false, false).await.unwrap_err()
        ));
        assert!(m.get_catalog_hit(DRUM_ID, false, true).await.is_ok());
        assert!(m.get_catalog_hit(UNK_ID, false, false).await.is_ok());
        // Player bytes: same unknown-id answer for the ineligible…
        let ineligible = PlayerCaller::regular("u1");
        assert!(not_found(
            m.catalog_bytes_for_player(&ineligible, DRUM_ID, None)
                .await
                .unwrap_err()
        ));
        // …and a served open for the eligible. No daily-access state here because
        // no gate is wired in this module, NOT because the piece is percussion:
        // what a percussion open now costs is pinned with a wired gate by
        // `drum_open_consumes_a_day_slot_and_can_be_day_locked`.
        let mut eligible = PlayerCaller::regular("u2");
        eligible.eligible_for_percussion = true;
        let open = m
            .catalog_bytes_for_player(&eligible, DRUM_ID, None)
            .await
            .unwrap();
        assert!(!open.bytes.data.is_empty());
        assert!(open.access.is_none());
    }

    #[tokio::test]
    async fn drum_gate_saved_listing_hides_percussion_but_keeps_the_save() {
        let (m, _c) = drum_module().await;
        m.save_catalog_score("u1", DRUM_ID, true).await.unwrap();
        m.save_catalog_score("u1", KEY_ID, true).await.unwrap();
        // Eligibility lost (campaign closed): the percussion save is absent…
        let hits = m.list_saved_catalog_scores("u1", false).await.unwrap();
        assert!(hits.iter().all(|h| h.id != DRUM_ID));
        assert!(hits.iter().any(|h| h.id == KEY_ID));
        // …and comes back with the feature, because the save itself was kept.
        let hits = m.list_saved_catalog_scores("u1", true).await.unwrap();
        assert!(hits.iter().any(|h| h.id == DRUM_ID));
    }

    #[tokio::test]
    async fn drum_gate_filing_hides_percussion_but_keeps_it_filed() {
        let (m, _c) = drum_module().await;
        let m = m.with_collections(Arc::new(
            crate::user_collections::FakeUserCollectionRepo::default(),
        ));
        let c = m.create_collection("u1", "A").await.unwrap();
        assert!(not_found(
            m.file_catalog_score("u1", &c.id, DRUM_ID, false)
                .await
                .unwrap_err()
        ));
        m.file_catalog_score("u1", &c.id, DRUM_ID, true)
            .await
            .unwrap();
        for (eligible, shown) in [(false, 0), (true, 1)] {
            let (hits, _) = m.list_filed_catalog_scores("u1", eligible).await.unwrap();
            assert_eq!(hits.len(), shown);
        }
    }

    #[tokio::test]
    async fn drum_gate_oracles_answer_as_unknown() {
        let (m, _c) = drum_module().await;
        // Save, rate, unlock and the rating-preview bytes are existence
        // oracles: each answers exactly as for an unknown id.
        assert!(not_found(
            m.save_catalog_score("u1", DRUM_ID, false)
                .await
                .unwrap_err()
        ));
        assert!(not_found(
            m.submit_rating("u1", DRUM_ID, "like", None, false)
                .await
                .unwrap_err()
        ));
        assert!(not_found(
            m.rating_preview_bytes("u1", DRUM_ID, false)
                .await
                .unwrap_err()
        ));
        let ineligible = PlayerCaller::regular("u1");
        assert!(not_found(
            m.unlock_catalog_for_today(&ineligible, DRUM_ID)
                .await
                .unwrap_err()
        ));
        // Eligible: "nothing to unlock" because no gate is wired here — the
        // unlock of a percussion piece behind a WIRED gate is pinned by
        // `drum_open_consumes_a_day_slot_and_can_be_day_locked`.
        let mut eligible = PlayerCaller::regular("u2");
        eligible.eligible_for_percussion = true;
        assert_eq!(
            m.unlock_catalog_for_today(&eligible, DRUM_ID)
                .await
                .unwrap(),
            None
        );
    }

    /// The same catalog behind a module whose freemium daily-access gate is ON.
    /// The wiring matters: an unwired gate answers `None` whatever the
    /// instrument, so only this module can tell the lift from the interim.
    async fn drum_module_gated(
        free_quota: u32,
        day_slot_cost: i64,
    ) -> (ScoreModule, Arc<FakeCatalogDayAccessRepo>) {
        let (m, _c) = drum_module().await;
        let day_repo = Arc::new(FakeCatalogDayAccessRepo::default());
        let gate = CatalogDailyAccess::new(day_repo.clone()).with_config(DailyAccessConfig {
            enabled: true,
            free_quota,
            day_slot_cost,
        });
        (m.with_daily_access(Arc::new(gate)), day_repo)
    }

    #[tokio::test]
    async fn drum_open_consumes_a_day_slot_and_can_be_day_locked() {
        // The lift (change: add-drum-scoring): the freemium meter no longer
        // exempts percussion — an open consumes a slot, an over-quota percussion
        // piece is presented as locked (with the upsell state), and it buys back
        // like any other piece.
        let (m, day_repo) = drum_module_gated(1, 20).await;
        let mut player = PlayerCaller::regular("u1");
        player.eligible_for_percussion = true;

        // The drum open consumes the day's only free slot.
        let open = m
            .catalog_bytes_for_player(&player, DRUM_ID, None)
            .await
            .unwrap();
        assert!(!open.bytes.data.is_empty());
        let state = open.access.expect("the gate is wired and on");
        assert!(state.enabled);
        assert_eq!(state.free_used, 1);
        assert_eq!(state.opened_today, vec![DRUM_ID.to_string()]);

        // …so the next distinct piece is locked for the day, percussion or not.
        let locked = m
            .catalog_bytes_for_player(&player, KEY_ID, None)
            .await
            .unwrap();
        assert!(locked.locked());
        assert!(locked.bytes.data.is_empty());

        // And a percussion piece is itself day-lockable: a fresh player who spent
        // their slot elsewhere is refused the drum score.
        let mut other = PlayerCaller::regular("u2");
        other.eligible_for_percussion = true;
        m.catalog_bytes_for_player(&other, KEY_ID, None)
            .await
            .unwrap();
        let drum_locked = m
            .catalog_bytes_for_player(&other, DRUM_ID, None)
            .await
            .unwrap();
        assert!(drum_locked.locked(), "a percussion piece CAN be day-locked");
        let state = drum_locked.access.expect("locked pieces carry the state");
        assert!(state.upsell, "the upsell state travels with the lock");
        assert_eq!(state.day_slot_cost, 20);

        // Buying the day slot for the percussion piece works like any other.
        day_repo.seed_balance("u2", 100);
        let bought = m
            .unlock_catalog_for_today(&other, DRUM_ID)
            .await
            .unwrap()
            .expect("a wired gate answers with the post-purchase state");
        assert!(bought.paid_today.contains(&DRUM_ID.to_string()));
        assert_eq!(day_repo.debits().len(), 1);
        let served = m
            .catalog_bytes_for_player(&other, DRUM_ID, None)
            .await
            .unwrap();
        assert!(!served.locked());
        assert!(!served.bytes.data.is_empty());
    }

    #[tokio::test]
    async fn an_ineligible_caller_still_gets_the_unknown_id_answer_under_the_gate() {
        // The audience gate runs BEFORE the quota: an ineligible caller never
        // learns a percussion piece exists, and burns no slot finding out.
        let (m, day_repo) = drum_module_gated(1, 20).await;
        let ineligible = PlayerCaller::regular("u1");
        assert!(not_found(
            m.catalog_bytes_for_player(&ineligible, DRUM_ID, None)
                .await
                .unwrap_err()
        ));
        assert!(not_found(
            m.unlock_catalog_for_today(&ineligible, DRUM_ID)
                .await
                .unwrap_err()
        ));
        // Nothing was spent, and the keyboard piece still has its free slot.
        assert!(day_repo.debits().is_empty());
        let open = m
            .catalog_bytes_for_player(&ineligible, KEY_ID, None)
            .await
            .unwrap();
        assert!(!open.locked());
        assert_eq!(open.access.expect("gate wired").free_used, 1);
    }

    #[tokio::test]
    async fn drum_gate_upload_is_a_typed_refusal_and_own_uploads_are_exempt() {
        let (m, _c) = drum_module().await;
        // An ineligible percussion upload is a TYPED refusal (the caller holds
        // the file — not-found would be incoherent), with the stable code.
        let err = m
            .upload("u1", input(DRUM_XML, "beginner", "own_work", true), false)
            .await
            .unwrap_err();
        match err {
            AppError::PermissionDenied(msg) => {
                assert!(msg.starts_with("drums_not_available"), "{msg}")
            }
            other => panic!("expected PermissionDenied, got {other:?}"),
        }
        // An eligible upload stores the derived instrument…
        let rec = m
            .upload("u1", input(DRUM_XML, "beginner", "own_work", true), true)
            .await
            .unwrap();
        assert_eq!(rec.meta.instrument, crate::repo::Instrument::Percussion);
        // …and the own-uploads carve-out holds for a caller who later loses
        // the feature: listing, fetching and deleting their own drum score
        // all work (none of these paths takes an eligibility), while
        // proposing it is refused.
        let listed = m.list("u1").await.unwrap();
        assert!(listed.iter().any(|s| s.id == rec.id));
        assert!(m.get_bytes("u1", &rec.id, None).await.is_ok());
        let err = m
            .propose("u1", &rec.id, "CC-BY-4.0", true, None, false, false)
            .await
            .unwrap_err();
        match err {
            AppError::PermissionDenied(msg) => {
                assert!(msg.starts_with("drums_not_available"), "{msg}")
            }
            other => panic!("expected PermissionDenied, got {other:?}"),
        }
        m.delete("u1", &rec.id).await.unwrap();
    }

    #[tokio::test]
    async fn drum_gate_is_open_to_every_player_behind_a_kill_switch() {
        use cymbra_feature_flags::resolver::MockAdminScopeResolver;
        use cymbra_feature_flags::store::MockFlagStore;
        use cymbra_feature_flags::{
            FlagService, FlagValue, NoopBus, Registry, RolloutScope, StoredOverride, ValueType,
        };
        fn flags_with(overrides: Vec<StoredOverride>) -> Arc<FlagService> {
            let mut store = MockFlagStore::new();
            store
                .expect_load_all()
                .returning(move || Ok(overrides.clone()));
            Arc::new(FlagService::new(
                Registry::default(),
                Some(Arc::new(store)),
                Arc::new(NoopBus),
                Arc::new(MockAdminScopeResolver::new()),
            ))
        }
        fn drums(value: bool, rollout: RolloutScope) -> StoredOverride {
            StoredOverride {
                app: "music".into(),
                key: "drums.enabled".into(),
                value_type: ValueType::Bool,
                value: FlagValue::Bool(value),
                rollout,
                sensitive: false,
                updated_by: "test".into(),
                updated_at: chrono::Utc::now(),
            }
        }

        // The gate's default is the registry's: they cannot drift apart.
        assert_eq!(
            Registry::default()
                .get_by_key(cymbra_feature_flags::registry::DRUMS_ENABLED)
                .unwrap()
                .default,
            FlagValue::Bool(DRUMS_DEFAULT)
        );

        // Unwired flag service ⇒ closed for everyone, staff included.
        let (m, _c) = drum_module().await;
        assert!(!m.caller_may_see_percussion("u1", true).await);

        // No override (or an unreachable store before any load): every player,
        // with no membership and no plan seam at all.
        let (m, _c) = drum_module().await;
        let m = m.with_flags(flags_with(vec![]));
        assert!(m.caller_may_see_percussion("u1", false).await);

        // A plan snapshot that cannot be resolved changes nothing either.
        let mut plans = cymbra_plans::ports::MockPlanSource::new();
        plans
            .expect_snapshot()
            .returning(|_, _| Err(AppError::Internal(anyhow::anyhow!("plans down"))));
        let (m, _c) = drum_module().await;
        let m = m.with_flags(flags_with(vec![])).with_plans(Arc::new(plans));
        assert!(m.caller_may_see_percussion("u1", false).await);

        // A leftover `beta:midi-drums` override no longer restricts anyone:
        // outside its scope the default (on) applies — so closing the campaign
        // is a no-op.
        let f = flags_with(vec![drums(true, RolloutScope::Beta("midi-drums".into()))]);
        f.refresh().await.unwrap();
        let (m, _c) = drum_module().await;
        let m = m.with_flags(f);
        assert!(m.caller_may_see_percussion("u1", false).await);

        // The kill-switch: a global off override hides the drums from everyone.
        let f = flags_with(vec![drums(false, RolloutScope::Global)]);
        f.refresh().await.unwrap();
        let (m, _c) = drum_module().await;
        let m = m.with_flags(f);
        assert!(!m.caller_may_see_percussion("u1", false).await);
        assert!(!m.caller_may_see_percussion("staff-1", true).await);
    }
}
