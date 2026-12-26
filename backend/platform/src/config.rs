//! Typed configuration with fail-fast validation (task 2.1).
//!
//! [`config_core`] is the pure, host-testable parser over a key/value map;
//! [`Config::from_env`] just collects the process environment into that map. A
//! missing or malformed required value fails fast with a clear [`AppError::Config`].

use crate::error::{AppError, Result};
use std::collections::HashMap;
use std::time::Duration;

/// Fully-resolved backend configuration.
#[derive(Debug, Clone)]
pub struct Config {
    pub grpc_addr: String,
    pub http_addr: String,
    pub auth_database_url: String,
    pub user_database_url: String,
    pub redis_url: String,
    /// App audiences a sign-in may target (one login per app).
    pub allowed_audiences: Vec<String>,
    pub token: TokenConfig,
    pub password_min_length: usize,
    /// Failed sign-ins for one (email, client address) before that pair is locked.
    pub signin_max_attempts: u32,
    pub signin_lockout: Duration,
    /// Failed sign-ins from one client address, across emails, per lockout window
    /// (change: fix-auth-lockout-dos).
    pub signin_addr_max_failures: u32,
    /// Failed sign-ins for one email, across addresses: the distributed-attack ceiling.
    pub signin_account_max_failures: u32,
    pub signin_account_window: Duration,
    pub smtp_url: String,
    /// `From` for transactional mail; accepts a display-name form, e.g.
    /// `"Cymbra ID <no-reply@cymbra.app>"` (change: template-backend-emails).
    pub smtp_from: String,
    /// Hosted neutral "Cymbra ID" logo URL shown in branded email headers. `None`
    /// (the default) ships the text wordmark alone until the asset exists.
    pub email_logo_url: Option<String>,
    /// Max verification/reset emails per window, per (email, client address).
    pub email_max: u32,
    pub email_window: Duration,
    /// Emails (sign-up, verification, reset) from one client address, across emails
    /// (change: fix-auth-lockout-dos).
    pub email_addr_max: u32,
    pub email_addr_window: Duration,
    /// Verification/reset emails for one email, across client addresses.
    pub email_account_max: u32,
    pub email_account_window: Duration,
    pub verify_ttl: Duration,
    pub reset_ttl: Duration,
    /// Trusted OIDC providers (Google/Apple) — empty entries omitted.
    pub oidc_providers: Vec<OidcProvider>,
    pub otlp_endpoint: Option<String>,
    pub otlp_enabled: bool,
    /// S3-compatible object store for user-uploaded scores. `None` disables the
    /// score-upload feature (backend ships inert until configured); a *partial*
    /// S3 config is a hard error (fail-fast), not a silent disable.
    pub score_storage: Option<ScoreStorageConfig>,
    /// Dedicated private object store for served SoundFonts (change: add-soundfont-
    /// delivery). `None` (bucket unset) disables the SoundFont delivery route; a
    /// *partial* config is a hard error, like `score_storage`.
    pub soundfont_storage: Option<SoundfontStorageConfig>,
    /// Postgres URL for the `music` schema (role `music_svc`). Required to wire the
    /// score-upload service; `None` leaves it unwired (the feature stays inert).
    pub music_database_url: Option<String>,
    /// Postgres URL for the `lingua` schema (role `lingua_svc`; change:
    /// add-lingua-backend). `None` leaves the Cymbra Lingua sync services unwired
    /// (deployable inert — the server starts and serves other modules normally).
    pub lingua_database_url: Option<String>,
    /// Postgres URL for the `feature_flags` schema (role `flags_svc`; change:
    /// add-runtime-feature-flags). `None` runs the flag service in defaults-only
    /// mode (every key resolves to its code default, admin edits refused) — a valid
    /// fail-safe posture, so the feature is never a hard dependency.
    pub flags_database_url: Option<String>,
    /// Postgres URL for the `analytics` schema (role `analytics_svc`; change:
    /// add-feature-usage-analytics). `None` leaves the `UsageService` unwired (the
    /// telemetry ingestion + reporting feature stays inert until configured).
    pub analytics_database_url: Option<String>,
    /// Postgres URL for the `app_updates` schema (role `updates_svc`; change:
    /// add-desktop-auto-update). `None` leaves the desktop update feed unwired —
    /// `/updates/desktop` then answers `204` for every caller, which is exactly
    /// the pre-feature behaviour (no update is ever offered).
    pub updates_database_url: Option<String>,
    /// Trusted desktop-update signing keys, `key_id=<base64 32-byte public key>`
    /// separated by commas (change: add-desktop-auto-update). A **set**, so a key
    /// rotation can overlap. Empty ⇒ every ingest fails closed; the backend only
    /// ever verifies, it never signs.
    pub update_trusted_keys: Option<String>,
    /// Shared secret the CI release job presents to `POST /updates/desktop`
    /// (change: add-desktop-auto-update). `None` leaves ingest closed. It carries
    /// little authority on its own: ingest re-verifies the CI signature, so a
    /// stolen credential still cannot inject a manifest.
    pub update_ingest_secret: Option<String>,
    /// Postgres URL for the `plans` schema (role `plans_svc`; change:
    /// add-premium-subscription). `None` leaves `PlanService` unwired: every
    /// plan-aware seam answers `free`, exactly the pre-plan behaviour.
    pub plans_database_url: Option<String>,
    /// Postgres URL for the back-office Jobs console (role `jobs_admin_svc`; change:
    /// add-admin-jobs-console). That role can only EXECUTE the `jobs.admin_*`
    /// functions — never read a job payload. `None` leaves `JobsAdminService` unwired
    /// (the console stays inert; the worker is unaffected).
    pub jobs_admin_database_url: Option<String>,
    /// Master secret for the period-salted pseudonymous analytics `user_bucket`
    /// (design D2, Option A): `salt(month) = HMAC(secret, "YYYY-MM")`. Required to
    /// wire the `UsageService`; `None` leaves it unwired even if the DB is set (a
    /// missing secret must never silently fall back to an empty/guessable key).
    pub analytics_bucket_secret: Option<String>,
    /// Local warm-cache root the score reads serve from (crawler corpus + pulled
    /// uploads); the S3 fallback populates it on a miss.
    pub score_local_root: String,
    /// Max contributed scores a user may create within `upload_quota_window`.
    pub upload_quota_max: u32,
    /// Rolling window (days) for `upload_quota_max`.
    pub upload_quota_window_days: u32,
    /// Hard per-upload size cap (bytes) enforced server-side before storage.
    pub upload_max_bytes: usize,
    /// Allowed browser origins for the gRPC-web back office (change: add-moderation-
    /// back-office). The `CorsLayer` permits only these; empty (the default) allows
    /// no cross-origin browser access, so the native gRPC app is unaffected and the
    /// browser surface stays closed until an operator opts in an origin. Each entry
    /// is a full origin, e.g. `https://bo.cymbra.app`. Also used as the credentialed
    /// allow-list for the web-auth cookie surface (change: add-web-auth-cookies).
    pub back_office_origins: Vec<String>,
    /// Allowed browser origins for the **web-auth cookie surface and the site's
    /// plan JSON routes** (change: add-site-account-pages): the public site
    /// (`https://cymbra.app`) plus the back office. `CYMBRA_WEB_ORIGINS`; when
    /// unset it defaults to `back_office_origins` (the pre-site behaviour). The
    /// gRPC-web layer keeps using `back_office_origins` only.
    pub web_origins: Vec<String>,
    /// Extra browser origins allowed on the **gRPC-web** transport only (change:
    /// add-lingua-backend). Kept separate from `back_office_origins` so a gRPC-web
    /// client (e.g. the lingua extension, `chrome-extension://<id>`) can reach the
    /// backend without joining the credentialed back-office CORS/cookie allow-list.
    /// The gRPC-web `CorsLayer` serves the UNION of `back_office_origins` and this list.
    /// `CYMBRA_ALLOWED_WEB_ORIGINS`; empty (the default) ⇒ back-office only.
    pub allowed_web_origins: Vec<String>,
    /// `Domain` attribute for the web-auth refresh cookie. `None` (the default)
    /// scopes the cookie to the exact API host; set it to the shared registrable
    /// parent (e.g. `cymbra.app`) so `api.` and `bo.` share the first-party cookie.
    pub web_auth_cookie_domain: Option<String>,
    /// `Secure` attribute for the web-auth refresh cookie. Defaults to `true`
    /// (fail-closed for prod); set `false` only for plain-HTTP `localhost` dev.
    pub web_auth_cookie_secure: bool,
    /// Days the heavy per-session play detail (the full session-result JSONB) is
    /// retained before the worker prunes it, keeping the lightweight summary +
    /// per-day aggregate (change: add-play-activity-profile, D7). Default 90.
    pub play_detail_retention_days: u32,
    /// Minimum age required to make a profile public (change: add-play-activity-
    /// profile, D6). A single global threshold — 16 is the strictest EU digital-
    /// consent age, so compliant EU-wide without per-country detection. Default 16.
    pub min_public_sharing_age: u32,
    /// Per-user catalog access limits (change: add-catalog-access-limits) guarding
    /// `ScoreService` browse/search/download egress against token-driven scraping.
    pub catalog_limits: CatalogLimitsConfig,
}

/// Thresholds for the per-user catalog access guardrail (change: add-catalog-access-
/// limits). A short-window download **burst** cap (pure rate) plus a **play-aware
/// volume** allowance (`min(hard_ceiling, base_floor + per_play * plays_in_window)`)
/// on raw-bytes egress, and a request-rate **enumeration** cap on browse/search.
/// `enabled` is the kill-switch; every value defaults to a permissive, human-safe
/// number so egress is never unlimited when unset. A `music`-scope admin (or the
/// `global` break-glass) is exempt at the enforcement layer.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CatalogLimitsConfig {
    /// Kill-switch: when false, no catalog access limit is enforced.
    pub enabled: bool,
    /// Max raw-bytes downloads per `download_burst_window` (pure rate).
    pub download_burst_max: u32,
    pub download_burst_window: Duration,
    /// Rolling window over which the play-aware volume allowance is counted.
    pub volume_window: Duration,
    /// Downloads always allowed in the window regardless of engagement (the floor).
    pub volume_base_floor: u32,
    /// Extra download headroom earned per in-window engagement event — a play
    /// session **or** a score rating (`k`).
    pub volume_per_engagement: u32,
    /// Absolute ceiling on the volume allowance, whatever the play count.
    pub volume_hard_ceiling: u32,
    /// Max enumeration requests (search/browse/deck) per `enum_window`.
    pub enum_max: u32,
    pub enum_window: Duration,
}

/// S3-compatible object-store connection for user scores. Maps to
/// `cymbra_storage::S3Params` in the composition root.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScoreStorageConfig {
    pub bucket: String,
    pub endpoint: String,
    pub region: String,
    pub access_key: String,
    pub secret_key: String,
    /// Allow plain HTTP (local MinIO in dev); keep false in prod.
    pub allow_http: bool,
}

/// S3-compatible object-store connection for the **SoundFont** delivery bucket
/// (change: add-soundfont-delivery) — a dedicated PRIVATE bucket, separate from the
/// scores bucket. Endpoint/region/credentials may reuse the OVH account but the
/// bucket + local warm-cache root are distinct. `None` (bucket unset) disables the
/// SoundFont delivery route.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SoundfontStorageConfig {
    pub bucket: String,
    pub endpoint: String,
    pub region: String,
    pub access_key: String,
    pub secret_key: String,
    pub allow_http: bool,
    /// Local warm-cache root for served SoundFonts (separate from the scores cache).
    pub local_root: String,
}

/// A trusted external OIDC provider.
#[derive(Debug, Clone)]
pub struct OidcProvider {
    pub provider: String,
    pub issuer: String,
    /// Accepted `aud` values — a token matching **any** is trusted. Google needs
    /// more than one when several client types sign in (web/Android/iOS +
    /// desktop-loopback each mint a token with their own client id as `aud`).
    pub audiences: Vec<String>,
    pub jwks_uri: String,
}

/// Internal-token signing parameters (asymmetric; public key served via JWKS).
#[derive(Debug, Clone)]
pub struct TokenConfig {
    /// Ed25519 private key (PKCS#8 PEM) used to sign access tokens.
    pub signing_key_pem: String,
    /// Ed25519 public key (SPKI PEM) advertised at the JWKS endpoint.
    pub public_key_pem: String,
    /// Key id advertised in the token header and the JWKS.
    pub kid: String,
    pub access_ttl: Duration,
    pub refresh_ttl: Duration,
    /// How long a token that has just been replaced is still accepted, so a client killed
    /// before it could store the rotated one is not mistaken for a thief (change:
    /// fix-interrupted-refresh-signouts). Outside it, reuse detection is unchanged.
    pub refresh_reuse_grace: Duration,
}

impl Config {
    /// Collect the process environment and parse it.
    pub fn from_env() -> Result<Self> {
        let map: HashMap<String, String> = std::env::vars().collect();
        config_core::parse(&map)
    }
}

/// Pure, host-testable parsing/validation over a key/value map.
pub mod config_core {
    use super::{
        AppError, CatalogLimitsConfig, Config, Duration, HashMap, OidcProvider, Result,
        ScoreStorageConfig, SoundfontStorageConfig, TokenConfig,
    };

    pub fn parse(m: &HashMap<String, String>) -> Result<Config> {
        Ok(Config {
            grpc_addr: opt(m, "CYMBRA_GRPC_ADDR", "0.0.0.0:50051"),
            http_addr: opt(m, "CYMBRA_HTTP_ADDR", "0.0.0.0:8081"),
            auth_database_url: req(m, "CYMBRA_AUTH_DATABASE_URL")?,
            user_database_url: req(m, "CYMBRA_USER_DATABASE_URL")?,
            redis_url: req(m, "CYMBRA_REDIS_URL")?,
            allowed_audiences: list(m, "CYMBRA_ALLOWED_AUDIENCES")?,
            token: TokenConfig {
                signing_key_pem: req(m, "CYMBRA_TOKEN_SIGNING_KEY_PEM")?,
                public_key_pem: req(m, "CYMBRA_TOKEN_PUBLIC_KEY_PEM")?,
                kid: opt(m, "CYMBRA_TOKEN_SIGNING_KID", "k1"),
                access_ttl: dur(m, "CYMBRA_ACCESS_TOKEN_TTL", "15m")?,
                refresh_ttl: dur(m, "CYMBRA_REFRESH_TOKEN_TTL", "30d")?,
                refresh_reuse_grace: dur(m, "CYMBRA_REFRESH_REUSE_GRACE", "60s")?,
            },
            password_min_length: num(m, "CYMBRA_PASSWORD_MIN_LENGTH", 12)?,
            signin_max_attempts: num(m, "CYMBRA_SIGNIN_MAX_ATTEMPTS", 5)?,
            signin_lockout: dur(m, "CYMBRA_SIGNIN_LOCKOUT", "15m")?,
            signin_addr_max_failures: num(m, "CYMBRA_SIGNIN_ADDR_MAX_FAILURES", 30)?,
            signin_account_max_failures: rate(m, "CYMBRA_SIGNIN_ACCOUNT_FAILURE_RATE", "200/1h")?.0,
            signin_account_window: rate(m, "CYMBRA_SIGNIN_ACCOUNT_FAILURE_RATE", "200/1h")?.1,
            smtp_url: req(m, "CYMBRA_SMTP_URL")?,
            smtp_from: opt(m, "CYMBRA_SMTP_FROM", "Cymbra ID <no-reply@cymbra.dev>"),
            email_logo_url: m
                .get("CYMBRA_EMAIL_LOGO_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            email_max: rate(m, "CYMBRA_EMAIL_SEND_RATE", "3/1h")?.0,
            email_window: rate(m, "CYMBRA_EMAIL_SEND_RATE", "3/1h")?.1,
            email_addr_max: rate(m, "CYMBRA_EMAIL_ADDR_SEND_RATE", "20/1h")?.0,
            email_addr_window: rate(m, "CYMBRA_EMAIL_ADDR_SEND_RATE", "20/1h")?.1,
            email_account_max: rate(m, "CYMBRA_EMAIL_ACCOUNT_SEND_RATE", "10/1h")?.0,
            email_account_window: rate(m, "CYMBRA_EMAIL_ACCOUNT_SEND_RATE", "10/1h")?.1,
            verify_ttl: dur(m, "CYMBRA_VERIFY_TOKEN_TTL", "24h")?,
            reset_ttl: dur(m, "CYMBRA_RESET_TOKEN_TTL", "1h")?,
            oidc_providers: oidc_providers(m),
            otlp_endpoint: m.get("CYMBRA_OTLP_ENDPOINT").cloned(),
            otlp_enabled: flag(m, "CYMBRA_OTLP_ENABLED", false),
            score_storage: score_storage(m)?,
            soundfont_storage: soundfont_storage(m)?,
            music_database_url: m
                .get("CYMBRA_MUSIC_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            lingua_database_url: m
                .get("CYMBRA_LINGUA_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            flags_database_url: m
                .get("CYMBRA_FLAGS_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            analytics_database_url: m
                .get("CYMBRA_ANALYTICS_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            plans_database_url: m
                .get("CYMBRA_PLANS_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            jobs_admin_database_url: m
                .get("CYMBRA_JOBS_ADMIN_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            updates_database_url: m
                .get("CYMBRA_UPDATES_DATABASE_URL")
                .filter(|v| !v.is_empty())
                .cloned(),
            update_trusted_keys: m
                .get("CYMBRA_UPDATE_TRUSTED_KEYS")
                .filter(|v| !v.is_empty())
                .cloned(),
            update_ingest_secret: m
                .get("CYMBRA_UPDATE_INGEST_SECRET")
                .filter(|v| !v.is_empty())
                .cloned(),
            analytics_bucket_secret: m
                .get("CYMBRA_ANALYTICS_BUCKET_SECRET")
                .filter(|v| !v.is_empty())
                .cloned(),
            score_local_root: opt(m, "CYMBRA_SCORE_LOCAL_ROOT", "/srv/cymbra/scores"),
            upload_quota_max: num(m, "CYMBRA_SCORE_UPLOAD_QUOTA_MAX", 50)?,
            upload_quota_window_days: num(m, "CYMBRA_SCORE_UPLOAD_QUOTA_WINDOW_DAYS", 7)?,
            upload_max_bytes: num(m, "CYMBRA_SCORE_UPLOAD_MAX_BYTES", 8 * 1024 * 1024)?,
            // Optional; absent = no cross-origin browser access (gRPC-web stays closed).
            back_office_origins: csv(m, "CYMBRA_BACK_OFFICE_ORIGINS"),
            // Site + back office; unset ⇒ the back-office list (superset by construction).
            web_origins: {
                let v = csv(m, "CYMBRA_WEB_ORIGINS");
                if v.is_empty() {
                    csv(m, "CYMBRA_BACK_OFFICE_ORIGINS")
                } else {
                    v
                }
            },
            // Extra gRPC-web CORS origins, UNIONed with back_office_origins; empty ⇒ none.
            allowed_web_origins: csv(m, "CYMBRA_ALLOWED_WEB_ORIGINS"),
            web_auth_cookie_domain: m
                .get("CYMBRA_WEB_AUTH_COOKIE_DOMAIN")
                .filter(|v| !v.is_empty())
                .cloned(),
            // Fail-closed: default Secure=true; a dev override sets it false for http localhost.
            web_auth_cookie_secure: flag(m, "CYMBRA_WEB_AUTH_COOKIE_SECURE", true),
            play_detail_retention_days: num(m, "CYMBRA_PLAY_DETAIL_RETENTION_DAYS", 90)?,
            min_public_sharing_age: num(m, "CYMBRA_MIN_PUBLIC_SHARING_AGE", 16)?,
            catalog_limits: catalog_limits(m)?,
        })
    }

    /// Parse the per-user catalog access limits (change: add-catalog-access-limits).
    /// Every knob has a permissive, human-safe default so egress is bounded even when
    /// unset; `CYMBRA_CATALOG_LIMIT_ENABLED=false` is the operator kill-switch.
    fn catalog_limits(m: &HashMap<String, String>) -> Result<CatalogLimitsConfig> {
        Ok(CatalogLimitsConfig {
            enabled: flag(m, "CYMBRA_CATALOG_LIMIT_ENABLED", true),
            download_burst_max: num(m, "CYMBRA_CATALOG_DL_BURST_MAX", 20)?,
            download_burst_window: dur(m, "CYMBRA_CATALOG_DL_BURST_WINDOW", "1m")?,
            volume_window: dur(m, "CYMBRA_CATALOG_DL_VOLUME_WINDOW", "24h")?,
            volume_base_floor: num(m, "CYMBRA_CATALOG_DL_BASE_FLOOR", 30)?,
            volume_per_engagement: num(m, "CYMBRA_CATALOG_DL_PER_ENGAGEMENT", 3)?,
            volume_hard_ceiling: num(m, "CYMBRA_CATALOG_DL_HARD_CEILING", 500)?,
            enum_max: num(m, "CYMBRA_CATALOG_ENUM_MAX", 60)?,
            enum_window: dur(m, "CYMBRA_CATALOG_ENUM_WINDOW", "1m")?,
        })
    }

    /// Build the score object-store config. Enabled when `CYMBRA_SCORE_S3_BUCKET`
    /// is set; then every other S3 key is required (a partial config fails fast).
    /// Absent bucket ⇒ `None` (the score-upload feature stays inert).
    fn score_storage(m: &HashMap<String, String>) -> Result<Option<ScoreStorageConfig>> {
        if m.get("CYMBRA_SCORE_S3_BUCKET")
            .filter(|v| !v.is_empty())
            .is_none()
        {
            return Ok(None);
        }
        Ok(Some(ScoreStorageConfig {
            bucket: req(m, "CYMBRA_SCORE_S3_BUCKET")?,
            endpoint: req(m, "CYMBRA_SCORE_S3_ENDPOINT")?,
            region: req(m, "CYMBRA_SCORE_S3_REGION")?,
            access_key: req(m, "CYMBRA_SCORE_S3_ACCESS_KEY")?,
            secret_key: req(m, "CYMBRA_SCORE_S3_SECRET_KEY")?,
            allow_http: flag(m, "CYMBRA_SCORE_S3_ALLOW_HTTP", false),
        }))
    }

    /// Build the SoundFont object-store config (change: add-soundfont-delivery).
    /// Enabled when `CYMBRA_SOUNDFONT_S3_BUCKET` is set; then every other S3 key is
    /// required (a partial config fails fast). Absent bucket ⇒ `None` (the delivery
    /// route stays disabled). Endpoint/region/keys may reuse the OVH account, but the
    /// bucket and local cache root are distinct from the scores store.
    fn soundfont_storage(m: &HashMap<String, String>) -> Result<Option<SoundfontStorageConfig>> {
        if m.get("CYMBRA_SOUNDFONT_S3_BUCKET")
            .filter(|v| !v.is_empty())
            .is_none()
        {
            return Ok(None);
        }
        Ok(Some(SoundfontStorageConfig {
            bucket: req(m, "CYMBRA_SOUNDFONT_S3_BUCKET")?,
            endpoint: req(m, "CYMBRA_SOUNDFONT_S3_ENDPOINT")?,
            region: req(m, "CYMBRA_SOUNDFONT_S3_REGION")?,
            access_key: req(m, "CYMBRA_SOUNDFONT_S3_ACCESS_KEY")?,
            secret_key: req(m, "CYMBRA_SOUNDFONT_S3_SECRET_KEY")?,
            allow_http: flag(m, "CYMBRA_SOUNDFONT_S3_ALLOW_HTTP", false),
            local_root: opt(m, "CYMBRA_SOUNDFONT_LOCAL_ROOT", "/srv/cymbra/soundfonts"),
        }))
    }

    /// Parse a rate of the form `N/<duration>` (e.g. `3/1h`) from `key`, else `default`
    /// (`CYMBRA_EMAIL_SEND_RATE` and the limits of change fix-auth-lockout-dos).
    fn rate(m: &HashMap<String, String>, key: &str, default: &str) -> Result<(u32, Duration)> {
        let raw = opt(m, key, default);
        let (n, win) = raw
            .split_once('/')
            .ok_or_else(|| AppError::Config(format!("{key} invalid: {raw:?}")))?;
        let max = n
            .trim()
            .parse::<u32>()
            .map_err(|_| AppError::Config(format!("{key} count invalid: {n:?}")))?;
        let window = humantime::parse_duration(win.trim())
            .map_err(|e| AppError::Config(format!("{key} window invalid: {e}")))?;
        Ok((max, window))
    }

    /// Build the trusted OIDC provider list from Google/Apple env. Each audience
    /// var is a comma-separated set (`CYMBRA_GOOGLE_AUDIENCE=web-id,desktop-id`);
    /// a provider with no non-empty audience is omitted.
    fn oidc_providers(m: &HashMap<String, String>) -> Vec<OidcProvider> {
        let mut v = Vec::new();
        let google = csv(m, "CYMBRA_GOOGLE_AUDIENCE");
        if !google.is_empty() {
            v.push(OidcProvider {
                provider: "google".into(),
                issuer: opt(m, "CYMBRA_GOOGLE_ISSUER", "https://accounts.google.com"),
                audiences: google,
                jwks_uri: "https://www.googleapis.com/oauth2/v3/certs".into(),
            });
        }
        let apple = csv(m, "CYMBRA_APPLE_AUDIENCE");
        if !apple.is_empty() {
            v.push(OidcProvider {
                provider: "apple".into(),
                issuer: opt(m, "CYMBRA_APPLE_ISSUER", "https://appleid.apple.com"),
                audiences: apple,
                jwks_uri: "https://appleid.apple.com/auth/keys".into(),
            });
        }
        v
    }

    fn req(m: &HashMap<String, String>, k: &str) -> Result<String> {
        m.get(k)
            .filter(|v| !v.is_empty())
            .cloned()
            .ok_or_else(|| AppError::Config(format!("missing required key {k}")))
    }

    fn opt(m: &HashMap<String, String>, k: &str, default: &str) -> String {
        m.get(k)
            .filter(|v| !v.is_empty())
            .cloned()
            .unwrap_or_else(|| default.to_string())
    }

    /// Optional comma-separated list (trimmed, empties dropped); `[]` when unset.
    /// Unlike `list`, an absent/empty key is not an error.
    fn csv(m: &HashMap<String, String>, k: &str) -> Vec<String> {
        m.get(k)
            .map(|raw| {
                raw.split(',')
                    .map(|s| s.trim().to_string())
                    .filter(|s| !s.is_empty())
                    .collect()
            })
            .unwrap_or_default()
    }

    /// Required comma-separated list: `csv` plus a non-empty guard (the key must
    /// be present and yield at least one value).
    fn list(m: &HashMap<String, String>, k: &str) -> Result<Vec<String>> {
        req(m, k)?; // presence check (distinct "missing key" error)
        let items = csv(m, k);
        if items.is_empty() {
            return Err(AppError::Config(format!(
                "{k} must list at least one value"
            )));
        }
        Ok(items)
    }

    fn dur(m: &HashMap<String, String>, k: &str, default: &str) -> Result<Duration> {
        let raw = opt(m, k, default);
        humantime::parse_duration(&raw)
            .map_err(|e| AppError::Config(format!("{k} is not a duration ({raw:?}): {e}")))
    }

    fn num<T: std::str::FromStr>(m: &HashMap<String, String>, k: &str, default: T) -> Result<T> {
        match m.get(k).filter(|v| !v.is_empty()) {
            None => Ok(default),
            Some(v) => v
                .parse::<T>()
                .map_err(|_| AppError::Config(format!("{k} is not a valid number ({v:?})"))),
        }
    }

    fn flag(m: &HashMap<String, String>, k: &str, default: bool) -> bool {
        m.get(k)
            .map(|v| matches!(v.as_str(), "1" | "true" | "TRUE" | "yes"))
            .unwrap_or(default)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn base() -> HashMap<String, String> {
        [
            ("CYMBRA_AUTH_DATABASE_URL", "postgres://a"),
            ("CYMBRA_USER_DATABASE_URL", "postgres://u"),
            ("CYMBRA_REDIS_URL", "redis://r"),
            ("CYMBRA_ALLOWED_AUDIENCES", "music, live"),
            ("CYMBRA_TOKEN_SIGNING_KEY_PEM", "PEM"),
            ("CYMBRA_TOKEN_PUBLIC_KEY_PEM", "PUBPEM"),
            ("CYMBRA_SMTP_URL", "smtp://s"),
        ]
        .iter()
        .map(|(k, v)| (k.to_string(), v.to_string()))
        .collect()
    }

    #[test]
    fn parses_with_defaults() {
        let c = config_core::parse(&base()).unwrap();
        assert_eq!(c.allowed_audiences, vec!["music", "live"]);
        assert_eq!(c.token.access_ttl, Duration::from_secs(15 * 60));
        assert_eq!(c.token.refresh_ttl, Duration::from_secs(30 * 24 * 3600));
        assert_eq!(c.token.refresh_reuse_grace, Duration::from_secs(60));
        assert_eq!(c.password_min_length, 12);
        assert!(!c.otlp_enabled);
        // Web-auth cookie: no Domain by default, Secure fail-closed to true.
        assert!(c.web_auth_cookie_domain.is_none());
        assert!(c.web_auth_cookie_secure);
    }

    #[test]
    fn auth_limits_default_and_override() {
        // Change fix-auth-lockout-dos: per-address and per-email ceilings, with defaults.
        let c = config_core::parse(&base()).unwrap();
        assert_eq!(c.signin_addr_max_failures, 30);
        assert_eq!(
            (c.signin_account_max_failures, c.signin_account_window),
            (200, Duration::from_secs(3600))
        );
        assert_eq!(
            (c.email_addr_max, c.email_addr_window),
            (20, Duration::from_secs(3600))
        );
        assert_eq!(
            (c.email_account_max, c.email_account_window),
            (10, Duration::from_secs(3600))
        );

        let mut m = base();
        m.insert("CYMBRA_SIGNIN_ADDR_MAX_FAILURES".into(), "12".into());
        m.insert("CYMBRA_SIGNIN_ACCOUNT_FAILURE_RATE".into(), "50/30m".into());
        m.insert("CYMBRA_EMAIL_ADDR_SEND_RATE".into(), "7/2h".into());
        let c = config_core::parse(&m).unwrap();
        assert_eq!(c.signin_addr_max_failures, 12);
        assert_eq!(
            (c.signin_account_max_failures, c.signin_account_window),
            (50, Duration::from_secs(1800))
        );
        assert_eq!(
            (c.email_addr_max, c.email_addr_window),
            (7, Duration::from_secs(7200))
        );

        m.insert("CYMBRA_EMAIL_ACCOUNT_SEND_RATE".into(), "ten/1h".into());
        assert!(config_core::parse(&m).is_err());
    }

    #[test]
    fn web_origins_default_to_the_back_office_list_and_override_it() {
        let mut m = base();
        m.insert(
            "CYMBRA_BACK_OFFICE_ORIGINS".into(),
            "https://bo.cymbra.app".into(),
        );
        let c = config_core::parse(&m).unwrap();
        assert_eq!(c.web_origins, vec!["https://bo.cymbra.app"]);
        m.insert(
            "CYMBRA_WEB_ORIGINS".into(),
            "https://cymbra.app, https://bo.cymbra.app".into(),
        );
        let c = config_core::parse(&m).unwrap();
        assert_eq!(
            c.web_origins,
            vec!["https://cymbra.app", "https://bo.cymbra.app"]
        );
        // The gRPC-web list is untouched by the site origin.
        assert_eq!(c.back_office_origins, vec!["https://bo.cymbra.app"]);
    }

    #[test]
    fn allowed_web_origins_default_empty_and_parse_a_csv() {
        // Empty by default (change: add-lingua-backend) ⇒ no extra gRPC-web origin.
        let c = config_core::parse(&base()).unwrap();
        assert!(c.allowed_web_origins.is_empty());
        // A CSV widens only this list; the back-office gRPC-web list stays as configured.
        let mut m = base();
        m.insert(
            "CYMBRA_BACK_OFFICE_ORIGINS".into(),
            "https://bo.cymbra.app".into(),
        );
        m.insert(
            "CYMBRA_ALLOWED_WEB_ORIGINS".into(),
            "chrome-extension://abc, https://read.example".into(),
        );
        let c = config_core::parse(&m).unwrap();
        assert_eq!(
            c.allowed_web_origins,
            vec!["chrome-extension://abc", "https://read.example"]
        );
        assert_eq!(c.back_office_origins, vec!["https://bo.cymbra.app"]);
    }

    #[test]
    fn lingua_database_url_is_optional_and_absent_by_default() {
        // Inert without its URL (the module logs "lingua services disabled").
        let c = config_core::parse(&base()).unwrap();
        assert!(c.lingua_database_url.is_none());
        let mut m = base();
        m.insert(
            "CYMBRA_LINGUA_DATABASE_URL".into(),
            "postgres://lingua".into(),
        );
        let c = config_core::parse(&m).unwrap();
        assert_eq!(c.lingua_database_url.as_deref(), Some("postgres://lingua"));
    }

    #[test]
    fn jobs_admin_database_url_is_optional_and_blank_means_unset() {
        // Inert without its URL (the server logs "jobs console disabled").
        let c = config_core::parse(&base()).unwrap();
        assert!(c.jobs_admin_database_url.is_none());
        let mut m = base();
        m.insert("CYMBRA_JOBS_ADMIN_DATABASE_URL".into(), String::new());
        assert!(
            config_core::parse(&m)
                .unwrap()
                .jobs_admin_database_url
                .is_none()
        );
        m.insert(
            "CYMBRA_JOBS_ADMIN_DATABASE_URL".into(),
            "postgres://jobs_admin".into(),
        );
        let c = config_core::parse(&m).unwrap();
        assert_eq!(
            c.jobs_admin_database_url.as_deref(),
            Some("postgres://jobs_admin")
        );
    }

    #[test]
    fn web_auth_cookie_overrides_parse() {
        let mut m = base();
        m.insert("CYMBRA_WEB_AUTH_COOKIE_DOMAIN".into(), "cymbra.app".into());
        m.insert("CYMBRA_WEB_AUTH_COOKIE_SECURE".into(), "false".into());
        let c = config_core::parse(&m).unwrap();
        assert_eq!(c.web_auth_cookie_domain.as_deref(), Some("cymbra.app"));
        assert!(!c.web_auth_cookie_secure);
    }

    #[test]
    fn missing_required_key_fails() {
        let mut m = base();
        m.remove("CYMBRA_REDIS_URL");
        let err = config_core::parse(&m).unwrap_err();
        assert!(matches!(err, AppError::Config(msg) if msg.contains("CYMBRA_REDIS_URL")));
    }

    #[test]
    fn bad_duration_fails() {
        let mut m = base();
        m.insert("CYMBRA_ACCESS_TOKEN_TTL".into(), "soon".into());
        assert!(matches!(config_core::parse(&m), Err(AppError::Config(_))));
    }

    #[test]
    fn empty_audience_list_fails() {
        let mut m = base();
        m.insert("CYMBRA_ALLOWED_AUDIENCES".into(), " , ".into());
        assert!(matches!(config_core::parse(&m), Err(AppError::Config(_))));
    }

    #[test]
    fn no_oidc_audience_yields_no_provider() {
        let c = config_core::parse(&base()).unwrap();
        assert!(c.oidc_providers.is_empty());
    }

    #[test]
    fn google_audience_accepts_a_comma_separated_set() {
        let mut m = base();
        // web client + desktop-loopback client both trusted for Google.
        m.insert(
            "CYMBRA_GOOGLE_AUDIENCE".into(),
            "web-client.example, desktop-client.example".into(),
        );
        let c = config_core::parse(&m).unwrap();
        let google = c
            .oidc_providers
            .iter()
            .find(|p| p.provider == "google")
            .expect("google provider present");
        assert_eq!(
            google.audiences,
            vec!["web-client.example", "desktop-client.example"],
        );
    }

    #[test]
    fn single_google_audience_still_works() {
        let mut m = base();
        m.insert("CYMBRA_GOOGLE_AUDIENCE".into(), "only-web.example".into());
        let c = config_core::parse(&m).unwrap();
        let google = c
            .oidc_providers
            .iter()
            .find(|p| p.provider == "google")
            .unwrap();
        assert_eq!(google.audiences, vec!["only-web.example"]);
    }

    #[test]
    fn score_storage_absent_disables_uploads_with_sane_defaults() {
        let c = config_core::parse(&base()).unwrap();
        assert!(c.score_storage.is_none());
        assert_eq!(c.score_local_root, "/srv/cymbra/scores");
        assert_eq!(c.upload_quota_max, 50);
        assert_eq!(c.upload_quota_window_days, 7);
        assert_eq!(c.upload_max_bytes, 8 * 1024 * 1024);
    }

    #[test]
    fn play_activity_defaults_and_overrides() {
        // Defaults (change: add-play-activity-profile): 90-day detail retention,
        // minimum public-sharing age 16.
        let c = config_core::parse(&base()).unwrap();
        assert_eq!(c.play_detail_retention_days, 90);
        assert_eq!(c.min_public_sharing_age, 16);

        let mut m = base();
        m.insert("CYMBRA_PLAY_DETAIL_RETENTION_DAYS".into(), "30".into());
        m.insert("CYMBRA_MIN_PUBLIC_SHARING_AGE".into(), "18".into());
        let c = config_core::parse(&m).unwrap();
        assert_eq!(c.play_detail_retention_days, 30);
        assert_eq!(c.min_public_sharing_age, 18);
    }

    #[test]
    fn catalog_limits_defaults_and_overrides() {
        // Defaults (change: add-catalog-access-limits): enabled, permissive numbers.
        let c = config_core::parse(&base()).unwrap();
        let cl = &c.catalog_limits;
        assert!(cl.enabled);
        assert_eq!(cl.download_burst_max, 20);
        assert_eq!(cl.download_burst_window, Duration::from_secs(60));
        assert_eq!(cl.volume_window, Duration::from_secs(24 * 3600));
        assert_eq!(cl.volume_base_floor, 30);
        assert_eq!(cl.volume_per_engagement, 3);
        assert_eq!(cl.volume_hard_ceiling, 500);
        assert_eq!(cl.enum_max, 60);
        assert_eq!(cl.enum_window, Duration::from_secs(60));

        let mut m = base();
        m.insert("CYMBRA_CATALOG_LIMIT_ENABLED".into(), "false".into());
        m.insert("CYMBRA_CATALOG_DL_BASE_FLOOR".into(), "10".into());
        m.insert("CYMBRA_CATALOG_DL_PER_ENGAGEMENT".into(), "5".into());
        m.insert("CYMBRA_CATALOG_DL_HARD_CEILING".into(), "1000".into());
        m.insert("CYMBRA_CATALOG_DL_VOLUME_WINDOW".into(), "12h".into());
        let cl = config_core::parse(&m).unwrap().catalog_limits;
        assert!(!cl.enabled);
        assert_eq!(cl.volume_base_floor, 10);
        assert_eq!(cl.volume_per_engagement, 5);
        assert_eq!(cl.volume_hard_ceiling, 1000);
        assert_eq!(cl.volume_window, Duration::from_secs(12 * 3600));
    }

    #[test]
    fn score_storage_present_parses_full_config() {
        let mut m = base();
        for (k, v) in [
            ("CYMBRA_SCORE_S3_BUCKET", "cymbra-scores"),
            ("CYMBRA_SCORE_S3_ENDPOINT", "http://minio:9000"),
            ("CYMBRA_SCORE_S3_REGION", "us-east-1"),
            ("CYMBRA_SCORE_S3_ACCESS_KEY", "ak"),
            ("CYMBRA_SCORE_S3_SECRET_KEY", "sk"),
            ("CYMBRA_SCORE_S3_ALLOW_HTTP", "true"),
            ("CYMBRA_SCORE_UPLOAD_QUOTA_WINDOW_DAYS", "14"),
        ] {
            m.insert(k.into(), v.into());
        }
        let c = config_core::parse(&m).unwrap();
        let s = c.score_storage.expect("storage configured");
        assert_eq!(s.bucket, "cymbra-scores");
        assert_eq!(s.endpoint, "http://minio:9000");
        assert!(s.allow_http);
        assert_eq!(c.upload_quota_window_days, 14);
    }

    #[test]
    fn partial_score_storage_fails_fast() {
        let mut m = base();
        // Bucket set but credentials missing → hard error, not a silent disable.
        m.insert("CYMBRA_SCORE_S3_BUCKET".into(), "cymbra-scores".into());
        let err = config_core::parse(&m).unwrap_err();
        assert!(matches!(err, AppError::Config(msg) if msg.contains("CYMBRA_SCORE_S3_ENDPOINT")));
    }

    #[test]
    fn soundfont_storage_absent_disables_delivery() {
        let c = config_core::parse(&base()).unwrap();
        assert!(c.soundfont_storage.is_none());
    }

    #[test]
    fn soundfont_storage_present_parses_with_own_root() {
        let mut m = base();
        for (k, v) in [
            ("CYMBRA_SOUNDFONT_S3_BUCKET", "cymbra-soundfonts"),
            (
                "CYMBRA_SOUNDFONT_S3_ENDPOINT",
                "https://s3.gra.io.cloud.ovh.net",
            ),
            ("CYMBRA_SOUNDFONT_S3_REGION", "gra"),
            ("CYMBRA_SOUNDFONT_S3_ACCESS_KEY", "ak"),
            ("CYMBRA_SOUNDFONT_S3_SECRET_KEY", "sk"),
            ("CYMBRA_SOUNDFONT_LOCAL_ROOT", "/data/soundfonts"),
        ] {
            m.insert(k.into(), v.into());
        }
        let s = config_core::parse(&m)
            .unwrap()
            .soundfont_storage
            .expect("configured");
        assert_eq!(s.bucket, "cymbra-soundfonts");
        assert_eq!(s.region, "gra");
        assert_eq!(s.local_root, "/data/soundfonts");
        assert!(!s.allow_http); // defaults false (prod-safe)
    }

    #[test]
    fn soundfont_local_root_defaults_and_is_distinct_from_scores() {
        let mut m = base();
        for (k, v) in [
            ("CYMBRA_SOUNDFONT_S3_BUCKET", "cymbra-soundfonts"),
            (
                "CYMBRA_SOUNDFONT_S3_ENDPOINT",
                "https://s3.gra.io.cloud.ovh.net",
            ),
            ("CYMBRA_SOUNDFONT_S3_REGION", "gra"),
            ("CYMBRA_SOUNDFONT_S3_ACCESS_KEY", "ak"),
            ("CYMBRA_SOUNDFONT_S3_SECRET_KEY", "sk"),
        ] {
            m.insert(k.into(), v.into());
        }
        let c = config_core::parse(&m).unwrap();
        let s = c.soundfont_storage.expect("configured");
        assert_eq!(s.local_root, "/srv/cymbra/soundfonts");
        assert_ne!(s.local_root, c.score_local_root); // separate warm caches
    }

    #[test]
    fn partial_soundfont_storage_fails_fast() {
        let mut m = base();
        m.insert(
            "CYMBRA_SOUNDFONT_S3_BUCKET".into(),
            "cymbra-soundfonts".into(),
        );
        let err = config_core::parse(&m).unwrap_err();
        assert!(
            matches!(err, AppError::Config(msg) if msg.contains("CYMBRA_SOUNDFONT_S3_ENDPOINT"))
        );
    }
}
