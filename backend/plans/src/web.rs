//! Transport-agnostic **user-facing plan operations** shared by the gRPC surface
//! (`grpc.rs`, app + console) and the browser JSON routes of the public site
//! (`cymbra-server::web_plans`, change: add-site-account-pages).
//!
//! One implementation of the rules — the redeem audience check and throttle, the
//! portal lookup, the plan view, the refusal of any purchase — so the two transports
//! cannot drift. Everything here returns [`AppError`]; each transport maps it to
//! its own status.

use std::sync::Arc;
use std::time::Duration;

use chrono::{DateTime, Utc};
use cymbra_platform::cache::Cache;
use cymbra_platform::{AppError, Result, ratelimit};
use serde::Serialize;

use crate::model::{PREMIUM_UNLOCKS, PlanSnapshot, Source};
use crate::ports::{Channel, WebBillingProvider};
use crate::service::PlanService;

/// Redemption throttle: attempts per account and per address per window.
pub const REDEEM_MAX_PER_USER: u32 = 10;
pub const REDEEM_MAX_PER_ADDR: u32 = 30;
pub const REDEEM_WINDOW: Duration = Duration::from_secs(600);

/// The store-build audience: never offered the web channel or the redeem field
/// (Apple 3.1.1). Every other audience (`web`, `back-office`, `live`) may redeem.
pub const APP_AUDIENCE: &str = "music";

/// One beta membership as shown to the user.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct BetaView {
    pub campaign_key: String,
    pub campaign_name: String,
    pub kind: String,
    pub joined_at: String,
    pub ends_at: Option<String>,
}

/// The plan answer for one caller on one platform — the same fields (and names)
/// as `GetMyPlanResponse`; the browser routes serialize it as-is.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct PlanView {
    pub plan: String,
    pub source: Option<String>,
    pub ends_at: Option<String>,
    pub ends_without_renewal: bool,
    pub trial_campaign_key: Option<String>,
    pub trial_campaign_name: Option<String>,
    pub trial_ends_at: Option<String>,
    pub betas: Vec<BetaView>,
    /// Channel the governing paid row is managed on (`apple` / `google` / `web`),
    /// `None` when there is none.
    pub managed_on: Option<String>,
    /// Always `false`: nothing is for sale (change: make-music-free). Kept, with the
    /// two fields below, for the installed apps that read it.
    pub can_purchase_here: bool,
    /// Always `None`.
    pub purchase_channel: Option<String>,
    /// Always empty.
    pub products: Vec<String>,
    /// Premium unlock keys the snapshot grants.
    pub unlocks: Vec<String>,
}

/// Outcome of a redemption as shown to the user.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct RedeemView {
    pub campaign_key: String,
    pub campaign_name: String,
    pub kind: String,
    pub ends_at: Option<String>,
}

pub fn rfc3339(t: DateTime<Utc>) -> String {
    t.to_rfc3339()
}

/// Wire name of a channel (also the `Source` name of its paid rows).
pub fn channel_key(c: Channel) -> &'static str {
    match c {
        Channel::Apple => "apple",
        Channel::Google => "google",
        Channel::Web => "web",
    }
}

/// Build the user-facing plan answer from a snapshot.
pub fn plan_view(snapshot: &PlanSnapshot) -> PlanView {
    // The paid row, not the governing one: a trial may outlast a subscription.
    let managed_on = snapshot.paid_source.and_then(Channel::from_source);
    PlanView {
        plan: snapshot.plan.as_str().to_string(),
        source: snapshot.source.map(|s| s.as_str().to_string()),
        ends_at: snapshot.ends_at.map(rfc3339),
        ends_without_renewal: snapshot.ends_without_renewal,
        trial_campaign_key: snapshot.trial.as_ref().map(|t| t.campaign_key.clone()),
        trial_campaign_name: snapshot.trial.as_ref().map(|t| t.campaign_name.clone()),
        trial_ends_at: snapshot.trial.as_ref().map(|t| rfc3339(t.ends_at)),
        betas: snapshot
            .betas
            .iter()
            .map(|b| BetaView {
                campaign_key: b.campaign_key.clone(),
                campaign_name: b.campaign_name.clone(),
                kind: b.kind.as_str().to_string(),
                joined_at: rfc3339(b.joined_at),
                ends_at: b.ends_at.map(rfc3339),
            })
            .collect(),
        managed_on: managed_on.map(|c| channel_key(c).to_string()),
        can_purchase_here: false,
        purchase_channel: None,
        products: Vec::new(),
        unlocks: PREMIUM_UNLOCKS
            .iter()
            .filter(|u| snapshot.grants(**u))
            .map(|u| u.key().to_string())
            .collect(),
    }
}

/// `GetMyPlan` for `user_id`.
pub async fn my_plan(svc: &PlanService, user_id: &str) -> Result<PlanView> {
    // The app's and the site's "my plan" are Music surfaces.
    let snapshot = svc.snapshot(user_id, cymbra_platform::MUSIC_SCOPE).await?;
    Ok(plan_view(&snapshot))
}

/// Redeem an access code for `user_id`: refused for the store-build audience,
/// throttled per account and per address **before any lookup**, then delegated to
/// the service (neutral refusals, one per campaign, one active trial).
pub async fn redeem(
    svc: &PlanService,
    cache: &dyn Cache,
    user_id: &str,
    audience: &str,
    addr: &str,
    code: &str,
) -> Result<RedeemView> {
    if audience == APP_AUDIENCE {
        return Err(AppError::FailedPrecondition(
            "codes are redeemed on the web".into(),
        ));
    }
    ratelimit::check(
        cache,
        "redeem_code_user",
        user_id,
        REDEEM_MAX_PER_USER,
        REDEEM_WINDOW,
    )
    .await?;
    ratelimit::check(
        cache,
        "redeem_code_addr",
        addr,
        REDEEM_MAX_PER_ADDR,
        REDEEM_WINDOW,
    )
    .await?;
    let out = svc.redeem(user_id, code).await?;
    Ok(RedeemView {
        campaign_key: out.campaign_key,
        campaign_name: out.campaign_name,
        kind: out.kind.as_str().to_string(),
        ends_at: out.ends_at.map(rfc3339),
    })
}

/// The answer to every checkout request: refused, whatever the settings say
/// (change: make-music-free). The RPC and the web route stay for the installed apps
/// and open pages that still call them.
pub fn checkout_refused() -> AppError {
    AppError::FailedPrecondition("nothing is for sale".into())
}

/// The provider-hosted portal URL for the caller's **active web** subscription,
/// fetched at request time; refused when the plan is not governed by a web row
/// (store rows are managed on the store).
pub async fn portal_url(
    svc: &PlanService,
    web: Option<&Arc<dyn WebBillingProvider>>,
    user_id: &str,
) -> Result<String> {
    let web = web.ok_or_else(|| AppError::Config("web billing not configured".into()))?;
    let ap = svc.account_plan(user_id).await?;
    if ap.snapshot.paid_source != Some(Source::Web) {
        return Err(AppError::FailedPrecondition(
            "subscription is not managed on the web".into(),
        ));
    }
    let row = crate::core::active_paid_row(&ap.rows, svc.now(), svc.grace())
        .map(|g| g.row)
        .filter(|r| r.source == Source::Web)
        .ok_or_else(|| AppError::FailedPrecondition("no active web subscription".into()))?;
    web.portal_url(&row.provider_ref).await
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{Campaign, CampaignKind, EntitlementRow, EntitlementStatus, Plan};
    use crate::ports::{
        MockAccessCodeRepo, MockAuditRepo, MockBillingEventRepo, MockCampaignRepo, MockClock,
        MockEntitlementRepo, MockMembershipRepo, MockPlanConfigSource, MockWebBillingProvider,
        PlanConfig,
    };
    use crate::service::PlanDeps;
    use chrono::TimeZone;
    use cymbra_platform::cache::FakeCache;
    use uuid::Uuid;

    fn t(day: u32) -> DateTime<Utc> {
        Utc.with_ymd_and_hms(2026, 3, day, 12, 0, 0).unwrap()
    }

    fn row(source: Source, ends: Option<DateTime<Utc>>) -> EntitlementRow {
        EntitlementRow {
            id: Uuid::new_v4(),
            user_id: "u1".into(),
            source,
            provider_ref: format!("{}-ref", source.as_str()),
            campaign_id: None,
            starts_at: t(1),
            ends_at: ends,
            status: EntitlementStatus::Active,
            revoked_at: None,
            withdrawn_at: None,
            product: cymbra_platform::MUSIC_SCOPE.to_string(),
        }
    }

    /// A service over mocks: `rows` for `u1`, no memberships, no codes.
    fn service(enabled: bool, rows: Vec<EntitlementRow>) -> PlanService {
        let mut config = MockPlanConfigSource::new();
        config.expect_plan_config().returning(move || PlanConfig {
            enabled,
            grace_days: 3,
        });
        let mut clock = MockClock::new();
        clock.expect_now().returning(|| t(5));
        let mut audit = MockAuditRepo::new();
        audit.expect_record().returning(|_| Ok(()));
        let mut entitlements = MockEntitlementRepo::new();
        entitlements
            .expect_list_for_user()
            .returning(move |_| Ok(rows.clone()));
        let mut memberships = MockMembershipRepo::new();
        memberships
            .expect_list_for_user()
            .returning(|_| Ok(Vec::new()));
        let mut codes = MockAccessCodeRepo::new();
        codes.expect_find_by_hash().returning(|_| Ok(None));
        let mut campaigns = MockCampaignRepo::new();
        campaigns.expect_get().returning(|_| Ok(None));
        PlanService::new(PlanDeps {
            entitlements: Arc::new(entitlements),
            campaigns: Arc::new(campaigns),
            memberships: Arc::new(memberships),
            codes: Arc::new(codes),
            billing_events: Arc::new(MockBillingEventRepo::new()),
            audit: Arc::new(audit),
            config: Arc::new(config),
            clock: Arc::new(clock),
            sandbox_accounts: None,
        })
    }

    /// change: make-music-free — an installed older app asks for the plan and is told
    /// nothing can be bought; its checkout request is refused.
    #[test]
    fn nothing_is_for_sale() {
        let v = plan_view(&PlanSnapshot::free());
        assert_eq!(v.plan, "free");
        assert!(!v.can_purchase_here);
        assert_eq!(v.purchase_channel, None);
        assert!(v.products.is_empty());
        assert!(v.unlocks.is_empty());
        assert_eq!(v.managed_on, None);
        // JSON field names are the proto names, still answered.
        let json = serde_json::to_value(&v).unwrap();
        assert_eq!(json["can_purchase_here"], false);
        assert!(json.get("products").is_some());
        assert!(json.get("ends_without_renewal").is_some());
        assert!(matches!(
            checkout_refused(),
            AppError::FailedPrecondition(_)
        ));
    }

    #[test]
    fn plan_view_says_where_a_running_subscription_is_managed() {
        let snapshot = PlanSnapshot {
            plan: Plan::Premium,
            source: Some(Source::Apple),
            paid_source: Some(Source::Apple),
            ends_at: Some(t(20)),
            ..PlanSnapshot::free()
        };
        let v = plan_view(&snapshot);
        assert_eq!(v.managed_on.as_deref(), Some("apple"));
        assert!(!v.can_purchase_here);
        assert!(v.products.is_empty());
        assert!(v.unlocks.contains(&"offline.cache".to_string()));
    }

    #[tokio::test]
    async fn my_plan_reads_the_snapshot() {
        let svc = service(true, vec![row(Source::Web, Some(t(30)))]);
        let v = my_plan(&svc, "u1").await.unwrap();
        assert_eq!(v.plan, "premium");
        assert_eq!(v.managed_on.as_deref(), Some("web"));
    }

    #[tokio::test]
    async fn redeem_refuses_the_store_audience_before_any_work() {
        let svc = service(true, vec![]);
        let cache = FakeCache::default();
        let err = redeem(&svc, &cache, "u1", APP_AUDIENCE, "1.2.3.4", "ABCD")
            .await
            .unwrap_err();
        assert!(matches!(err, AppError::FailedPrecondition(_)));
    }

    #[tokio::test]
    async fn redeem_unknown_code_is_a_neutral_refusal_and_throttles_past_the_limit() {
        let svc = service(true, vec![]);
        let cache = FakeCache::default();
        let err = redeem(&svc, &cache, "u1", "web", "1.2.3.4", "ABCD")
            .await
            .unwrap_err();
        assert!(!matches!(err, AppError::ResourceExhausted(_)));
        for _ in 1..REDEEM_MAX_PER_USER {
            let _ = redeem(&svc, &cache, "u1", "web", "1.2.3.4", "ABCD").await;
        }
        let err = redeem(&svc, &cache, "u1", "web", "1.2.3.4", "ABCD")
            .await
            .unwrap_err();
        assert!(matches!(err, AppError::ResourceExhausted(_)));
    }

    #[tokio::test]
    async fn a_trial_outlasting_the_subscription_still_says_managed_on_the_store() {
        // Task 11.9: trial (code) row ends after the Apple row → the trial governs
        // the end date, but the answer says "managed on Apple".
        let svc = service(
            true,
            vec![
                row(Source::Apple, Some(t(20))),
                row(Source::Code, Some(t(28))),
            ],
        );
        let v = my_plan(&svc, "u1").await.unwrap();
        assert_eq!(v.plan, "premium");
        assert_eq!(v.source.as_deref(), Some("code"));
        assert_eq!(v.managed_on.as_deref(), Some("apple"));
        assert!(!v.can_purchase_here);
        assert!(v.products.is_empty());
    }

    #[tokio::test]
    async fn portal_works_when_a_trial_outlasts_the_web_subscription() {
        let mut web = MockWebBillingProvider::new();
        web.expect_portal_url()
            .withf(|r| r == "web-ref")
            .returning(|_| Ok("https://portal.example/session".into()));
        let web: Arc<dyn WebBillingProvider> = Arc::new(web);
        let svc = service(
            true,
            vec![
                row(Source::Web, Some(t(20))),
                row(Source::Code, Some(t(28))),
            ],
        );
        assert!(portal_url(&svc, Some(&web), "u1").await.is_ok());
    }

    #[tokio::test]
    async fn portal_only_for_the_active_web_row() {
        let mut web = MockWebBillingProvider::new();
        web.expect_portal_url()
            .withf(|r| r == "web-ref")
            .returning(|_| Ok("https://portal.example/session".into()));
        let web: Arc<dyn WebBillingProvider> = Arc::new(web);

        let svc = service(true, vec![row(Source::Web, Some(t(30)))]);
        let url = portal_url(&svc, Some(&web), "u1").await.unwrap();
        assert!(url.starts_with("https://portal.example"));

        // Store row → refused, provider not called.
        let svc = service(true, vec![row(Source::Apple, Some(t(30)))]);
        let err = portal_url(&svc, Some(&web), "u1").await.unwrap_err();
        assert!(matches!(err, AppError::FailedPrecondition(_)));

        // Free → refused.
        let svc = service(true, vec![]);
        let err = portal_url(&svc, Some(&web), "u1").await.unwrap_err();
        assert!(matches!(err, AppError::FailedPrecondition(_)));

        // Not configured.
        let svc = service(true, vec![row(Source::Web, Some(t(30)))]);
        let err = portal_url(&svc, None, "u1").await.unwrap_err();
        assert!(matches!(err, AppError::Config(_)));
    }

    #[test]
    fn channel_keys_match_sources() {
        assert_eq!(channel_key(Channel::Apple), Source::Apple.as_str());
        assert_eq!(channel_key(Channel::Google), Source::Google.as_str());
        assert_eq!(channel_key(Channel::Web), Source::Web.as_str());
        let _ = Campaign {
            id: Uuid::nil(),
            key: "k".into(),
            name: "n".into(),
            kind: CampaignKind::Feature,
            enrollment_closes_at: None,
            closed_at: None,
            created_by: "a".into(),
            created_at: t(1),
            product: cymbra_platform::MUSIC_SCOPE.to_string(),
        };
    }
}
