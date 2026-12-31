//! Account-purge integration tests (task group 5, change: complete-account-deletion).
//! Drives the real `cymbra_worker::purge_user` erasure against live Postgres as
//! `admin_svc`, seeding across the `user_account` and `auth` schemas.
//!
//! Requires the dev infra with per-module roles bootstrapped (`db/init/00-roles.sh`)
//! and reachable via the `CYMBRA_*_DATABASE_URL` env vars.
//! Run: `cargo test -p cymbra-worker --test purge_user_it -- --ignored`

use sqlx::postgres::PgPoolOptions;
use sqlx::{PgPool, Row};

async fn connect(var: &str) -> PgPool {
    let url = std::env::var(var).unwrap_or_else(|_| panic!("{var} must be set"));
    PgPoolOptions::new()
        .max_connections(2)
        .connect(&url)
        .await
        .unwrap_or_else(|e| panic!("connect {var}: {e}"))
}

/// Ensure the tables every purge reaches exist (idempotent), the job queue included.
/// Migrations run as their owning module roles — `admin_svc` holds DML only, not DDL.
async fn migrate() {
    let user = connect("CYMBRA_USER_DATABASE_URL").await;
    cymbra_user::MIGRATOR.run(&user).await.unwrap();
    let auth = connect("CYMBRA_AUTH_DATABASE_URL").await;
    cymbra_auth::MIGRATOR.run(&auth).await.unwrap();
    let worker = connect("CYMBRA_WORKER_DATABASE_URL").await;
    cymbra_jobs::MIGRATOR.run(&worker).await.unwrap();
    let music = connect("CYMBRA_MUSIC_DATABASE_URL").await;
    cymbra_music::MIGRATOR.run(&music).await.unwrap();
}

/// Seed a user + one identity via `admin_svc` (crosses schemas in one place, which
/// is exactly what the purge does). Returns the new user id.
async fn seed_user(admin: &PgPool, provider: &str, subject: &str) -> uuid::Uuid {
    let uid = uuid::Uuid::now_v7();
    sqlx::query("INSERT INTO user_account.users (id) VALUES ($1)")
        .bind(uid)
        .execute(admin)
        .await
        .unwrap();
    sqlx::query(
        "INSERT INTO user_account.user_identities (id, user_id, provider, subject) \
         VALUES ($1, $2, $3, $4)",
    )
    .bind(uuid::Uuid::now_v7())
    .bind(uid)
    .bind(provider)
    .bind(subject)
    .execute(admin)
    .await
    .unwrap();
    sqlx::query(
        "INSERT INTO user_account.user_roles (user_id, scope, role) VALUES ($1, 'global', 'user')",
    )
    .bind(uid)
    .execute(admin)
    .await
    .unwrap();
    uid
}

async fn seed_local_credential(admin: &PgPool, email: &str) {
    sqlx::query("INSERT INTO auth.local_credentials (email, password_hash) VALUES ($1, $2)")
        .bind(email)
        .bind("argon2-hash")
        .execute(admin)
        .await
        .unwrap();
}

async fn seed_session(admin: &PgPool, user_id: &str) {
    sqlx::query(
        "INSERT INTO auth.sessions (id, user_id, audience, current_rt_hash, expires_at) \
         VALUES ($1, $2, 'music', $3, now() + interval '1 day')",
    )
    .bind(uuid::Uuid::now_v7())
    .bind(user_id)
    .bind(format!("hash-{user_id}"))
    .execute(admin)
    .await
    .unwrap();
}

async fn count(admin: &PgPool, sql: &str, bind: &str) -> i64 {
    sqlx::query(sql)
        .bind(bind)
        .fetch_one(admin)
        .await
        .unwrap()
        .get::<i64, _>(0)
}

async fn users_count(admin: &PgPool, uid: uuid::Uuid) -> i64 {
    sqlx::query("SELECT count(*) FROM user_account.users WHERE id = $1::uuid")
        .bind(uid)
        .fetch_one(admin)
        .await
        .unwrap()
        .get::<i64, _>(0)
}

/// 5.1 / 5.2 / 5.3 — a full local account is erased across both schemas; the email
/// is registrable again and the sessions (refresh tokens) are gone.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_local_account_erases_everything_and_frees_email() {
    migrate().await;
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let email = format!("purge-{}@x.dev", uuid::Uuid::now_v7());
    let uid = seed_user(&admin, "local", &email).await;
    seed_local_credential(&admin, &email).await;
    seed_session(&admin, &uid.to_string()).await;

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("purge should succeed");

    // user_account row + cascaded identities/roles gone.
    assert_eq!(users_count(&admin, uid).await, 0, "users row must be gone");
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM user_account.user_identities WHERE user_id = $1::uuid",
            &uid.to_string(),
        )
        .await,
        0,
        "identities must cascade-delete"
    );
    // auth.local_credentials gone → email free to register again (5.2).
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM auth.local_credentials WHERE email = $1",
            &email,
        )
        .await,
        0,
        "credential must be gone"
    );
    seed_local_credential(&admin, &email).await; // re-registration succeeds
    // auth.sessions gone → any refresh with those tokens is rejected (5.3).
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM auth.sessions WHERE user_id = $1",
            &uid.to_string(),
        )
        .await,
        0,
        "sessions must be gone"
    );

    // cleanup
    sqlx::query("DELETE FROM auth.local_credentials WHERE email = $1")
        .bind(&email)
        .execute(&admin)
        .await
        .unwrap();
}

/// 5.4 — an OIDC-only account (no local credential) purges cleanly; the missing
/// credential is not an error.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_oidc_only_account_succeeds() {
    migrate().await;
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let uid = seed_user(
        &admin,
        "google",
        &format!("google-sub-{}", uuid::Uuid::now_v7()),
    )
    .await;
    seed_session(&admin, &uid.to_string()).await; // OIDC users still have sessions

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("OIDC-only purge must succeed (no local credential to remove)");

    assert_eq!(users_count(&admin, uid).await, 0);
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM auth.sessions WHERE user_id = $1",
            &uid.to_string(),
        )
        .await,
        0
    );
}

/// 5.5 — running the purge twice for the same user is a successful no-op.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_is_idempotent() {
    migrate().await;
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let email = format!("idem-{}@x.dev", uuid::Uuid::now_v7());
    let uid = seed_user(&admin, "local", &email).await;
    seed_local_credential(&admin, &email).await;
    seed_session(&admin, &uid.to_string()).await;

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("first purge succeeds");
    // Second run: everything is already gone → still succeeds, deletes nothing.
    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("second purge is a no-op success");

    assert_eq!(users_count(&admin, uid).await, 0);
}

/// score-hub-search — the purge erases the user's saved-catalog library, while
/// the PUBLIC catalog entries they had saved remain untouched.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_erases_saved_catalog_library_but_not_the_catalog() {
    migrate().await;
    let music = connect("CYMBRA_MUSIC_DATABASE_URL").await;
    cymbra_music::MIGRATOR.run(&music).await.unwrap();
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let uid = seed_user(
        &admin,
        "local",
        &format!("lib-{}@x.dev", uuid::Uuid::now_v7()),
    )
    .await;
    let cid = uuid::Uuid::now_v7();
    // Seed a public catalog score, then have the user save it.
    sqlx::query(
        "INSERT INTO music.catalog_scores \
         (id, source, source_url, source_item_id, license, confidence, sha256, \
          origin_format, conversion_status, object_key, work_key) \
         VALUES ($1,'pdmx','u','1','CC-BY-4.0','verified',$2,'music_xml','converted','k','w')",
    )
    .bind(cid)
    .bind(format!("sha-{cid}"))
    .execute(&admin)
    .await
    .unwrap();
    sqlx::query("INSERT INTO music.user_library (owner_id, catalog_id) VALUES ($1, $2)")
        .bind(uid)
        .bind(cid)
        .execute(&admin)
        .await
        .unwrap();

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("purge should succeed");

    // The user's saves are gone…
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM music.user_library WHERE owner_id = $1::uuid",
            &uid.to_string(),
        )
        .await,
        0,
        "saved-library rows must be purged"
    );
    // …but the PUBLIC catalog entry it referenced remains.
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM music.catalog_scores WHERE id = $1::uuid",
            &cid.to_string(),
        )
        .await,
        1,
        "the public catalog entry must be untouched"
    );

    // cleanup the seeded catalog row.
    sqlx::query("DELETE FROM music.catalog_scores WHERE id = $1")
        .bind(cid)
        .execute(&admin)
        .await
        .unwrap();
}

/// harden-module-boundaries (group 2) — the private soundfont library is erased with
/// the account, AND a cleanup job is enqueued per stored object IN THE SAME
/// transaction. The job kind matters: these `.sf2` live in the private soundfont
/// bucket, not the score store, so the row must produce a `purge_soundfont_object`
/// and never a `purge_score_object` — the latter would delete from the wrong bucket,
/// report success, and leave the bytes behind.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_erases_private_soundfonts_and_enqueues_their_object_cleanup() {
    migrate().await;
    let music = connect("CYMBRA_MUSIC_DATABASE_URL").await;
    cymbra_music::MIGRATOR.run(&music).await.unwrap();
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let uid = seed_user(
        &admin,
        "local",
        &format!("sf-{}@x.dev", uuid::Uuid::now_v7()),
    )
    .await;
    // Named for what it is — a path in the object store, not a credential. Calling
    // it `key` tripped CodeQL's cleartext-logging heuristic, and the name was
    // genuinely misleading in a security-adjacent test.
    let sf2_path = format!("user-soundfonts/{uid}/{}.sf2", uuid::Uuid::now_v7());
    sqlx::query(
        "INSERT INTO music.user_soundfonts \
         (id, user_id, label, object_key, content_sha256, size_bytes) \
         VALUES ($1, $2, 'my font', $3, $4, 1024)",
    )
    .bind(uuid::Uuid::now_v7())
    .bind(uid)
    .bind(&sf2_path)
    .bind(format!("sha-{uid}"))
    .execute(&admin)
    .await
    .unwrap();

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("purge should succeed");

    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM music.user_soundfonts WHERE user_id = $1::uuid",
            &uid.to_string(),
        )
        .await,
        0,
        "private library rows must be purged"
    );

    // The object cleanup was enqueued in the same transaction, as the right kind.
    let queued: i64 = sqlx::query_scalar(
        "SELECT count(*) FROM jobs.mq_msgs m JOIN jobs.mq_payloads p ON p.id = m.id \
         WHERE p.name = 'purge_soundfont_object' \
           AND p.payload_json::text LIKE '%' || $1 || '%'",
    )
    .bind(&sf2_path)
    .fetch_one(&admin)
    .await
    .unwrap_or(-1);
    // The path is deliberately NOT interpolated here: it embeds the account uuid, and
    // CodeQL reads an assertion message as a log sink (rust/cleartext-logging). The
    // test name and the count say enough to diagnose a failure.
    assert_eq!(
        queued, 1,
        "exactly one purge_soundfont_object must be queued for the seeded font"
    );

    // …and NOT the score-object job, which targets the other bucket.
    let wrong: i64 = sqlx::query_scalar(
        "SELECT count(*) FROM jobs.mq_msgs m JOIN jobs.mq_payloads p ON p.id = m.id \
         WHERE p.name = 'purge_score_object' \
           AND p.payload_json::text LIKE '%' || $1 || '%'",
    )
    .bind(&sf2_path)
    .fetch_one(&admin)
    .await
    .unwrap_or(-1);
    assert_eq!(
        wrong, 0,
        "the soundfont object must not go to the score store job"
    );
}

/// add-global-leaderboard (task 3.3) — the purge erases the user's GLOBAL
/// leaderboard data: both the live per-season bests and the frozen end-of-season
/// standings. Neither has a cross-schema FK to the account row, so nothing
/// cascades: only the explicit deletes in `purge_user` keep a deleted player off
/// the hall of fame. The PUBLIC catalog piece they scored on stays untouched.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_erases_global_leaderboard_season_data() {
    migrate().await;
    let music = connect("CYMBRA_MUSIC_DATABASE_URL").await;
    cymbra_music::MIGRATOR.run(&music).await.unwrap();
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let uid = seed_user(
        &admin,
        "local",
        &format!("global-{}@x.dev", uuid::Uuid::now_v7()),
    )
    .await;
    let cid = uuid::Uuid::now_v7();
    sqlx::query(
        "INSERT INTO music.catalog_scores \
         (id, source, source_url, source_item_id, license, confidence, sha256, \
          origin_format, conversion_status, object_key, work_key) \
         VALUES ($1,'pdmx','u','1','CC-BY-4.0','verified',$2,'music_xml','converted','k','w')",
    )
    .bind(cid)
    .bind(format!("sha-{cid}"))
    .execute(&admin)
    .await
    .unwrap();
    // A live season best…
    sqlx::query(
        "INSERT INTO music.global_season_bests \
         (user_id, season_id, catalog_score_id, mode, best_subscore, achieved_at) \
         VALUES ($1, '2026-01-01', $2, 'tempo', 88.0, now())",
    )
    .bind(uid)
    .bind(cid)
    .execute(&admin)
    .await
    .unwrap();
    // …and frozen hall-of-fame standings from a closed season, one per instrument.
    sqlx::query(
        "INSERT INTO music.global_season_snapshots \
         (season_id, mode, user_id, global_score, contributing_pieces, reached_at, instrument) \
         SELECT '2026-01-01', 'tempo', $1, 12.5, 3, now(), i \
         FROM unnest(ARRAY['all', 'keyboard', 'percussion']) AS i",
    )
    .bind(uid)
    .execute(&admin)
    .await
    .unwrap();

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("purge should succeed");

    for table in ["global_season_bests", "global_season_snapshots"] {
        assert_eq!(
            count(
                &admin,
                &format!("SELECT count(*) FROM music.{table} WHERE user_id = $1::uuid"),
                &uid.to_string(),
            )
            .await,
            0,
            "{table} rows must be purged"
        );
    }
    // The PUBLIC catalog piece they scored on is untouched.
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM music.catalog_scores WHERE id = $1::uuid",
            &cid.to_string(),
        )
        .await,
        1,
        "the public catalog entry must be untouched"
    );

    sqlx::query("DELETE FROM music.catalog_scores WHERE id = $1")
        .bind(cid)
        .execute(&admin)
        .await
        .unwrap();
}

/// swap-store-billing-to-revenuecat 3.3 — with the `plans` schema deployed, the
/// account's store-aggregator customer is deleted BEFORE its plan rows are
/// erased; an aggregator failure fails the job (retried) and erases nothing.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_deletes_the_aggregator_customer_before_the_plan_rows() {
    use cymbra_plans::ports::MockStoreCustomerEraser;
    migrate().await;
    let plans = connect("CYMBRA_PLANS_DATABASE_URL").await;
    cymbra_plans::MIGRATOR.run(&plans).await.unwrap();
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let email = format!("purge-rc-{}@x.dev", uuid::Uuid::now_v7());
    let uid = seed_user(&admin, "local", &email).await;
    // One store row for the account (identifiers only).
    sqlx::query(
        "INSERT INTO plans.plan_entitlements \
           (id, user_id, source, provider_ref, starts_at, ends_at, status) \
         VALUES ($1, $2, 'apple', $3, now() - interval '1 day', now() + interval '29 days', 'active')",
    )
    .bind(uuid::Uuid::now_v7())
    .bind(uid)
    .bind(format!("otx-{uid}"))
    .execute(&plans)
    .await
    .unwrap();

    // 1) aggregator down ⇒ the job fails and the account is untouched
    let mut failing = MockStoreCustomerEraser::new();
    failing
        .expect_delete_customer()
        .returning(|_| Err(cymbra_platform::AppError::Internal(anyhow::anyhow!("down"))));
    let err = cymbra_worker::purge_user_with(&admin, &uid.to_string(), None, Some(&failing))
        .await
        .expect_err("aggregator failure must fail the job");
    assert!(err.to_string().contains("delete aggregator customer"));
    assert_eq!(
        users_count(&admin, uid).await,
        1,
        "nothing erased on failure"
    );
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM plans.plan_entitlements WHERE user_id = $1::uuid",
            &uid.to_string(),
        )
        .await,
        1
    );

    // 2) aggregator ok ⇒ customer deleted (exactly once, for this account) then rows erased
    let mut ok = MockStoreCustomerEraser::new();
    let expected = uid.to_string();
    ok.expect_delete_customer()
        .withf(move |u| u == expected)
        .times(1)
        .returning(|_| Ok(()));
    cymbra_worker::purge_user_with(&admin, &uid.to_string(), None, Some(&ok))
        .await
        .expect("purge should succeed");
    assert_eq!(users_count(&admin, uid).await, 0);
    assert_eq!(
        count(
            &admin,
            "SELECT count(*) FROM plans.plan_entitlements WHERE user_id = $1::uuid",
            &uid.to_string(),
        )
        .await,
        0,
        "plan rows must be gone"
    );
}

/// add-lingua-backend (task 4.2) — the purge erases the user's Lingua data across all
/// three tables (word statuses, cards, daily stats), is a replayed no-op, and succeeds
/// for an account that has the module deployed but no Lingua data. None has a
/// cross-schema FK, so only the explicit deletes in `purge_user` clear them.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_erases_lingua_data_and_is_idempotent() {
    migrate().await;
    // Migrations run as the owning role (admin holds DML, not DDL): create the lingua
    // schema tables as lingua_svc so the deployed-probe in the purge sees them.
    let lingua = connect("CYMBRA_LINGUA_DATABASE_URL").await;
    cymbra_lingua::MIGRATOR.run(&lingua).await.unwrap();
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;

    let uid = seed_user(
        &admin,
        "local",
        &format!("lingua-{}@x.dev", uuid::Uuid::now_v7()),
    )
    .await;

    // One row in each table, seeded via admin (pg_write_all_data + lingua on its path).
    sqlx::query(
        "INSERT INTO lingua.word_statuses \
         (user_id, language, lemma, status, provenance, updated_at, device_id, seq) \
         VALUES ($1::uuid, 'en', 'seldom', 'known', 'manual', 100, 'mac', \
                 nextval('lingua.change_seq'))",
    )
    .bind(uid.to_string())
    .execute(&admin)
    .await
    .unwrap();
    sqlx::query(
        "INSERT INTO lingua.cards \
         (user_id, client_id, lemma, source_sentence, updated_at, device_id, seq) \
         VALUES ($1::uuid, 'c1', 'seldom', 'They seldom ship.', 100, 'mac', \
                 nextval('lingua.change_seq'))",
    )
    .bind(uid.to_string())
    .execute(&admin)
    .await
    .unwrap();
    sqlx::query(
        "INSERT INTO lingua.daily_stats \
         (user_id, day, language, device_id, reviews_done) \
         VALUES ($1::uuid, 20000, 'en', 'mac', 12)",
    )
    .bind(uid.to_string())
    .execute(&admin)
    .await
    .unwrap();

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("purge should succeed");

    for table in ["word_statuses", "cards", "daily_stats"] {
        assert_eq!(
            count(
                &admin,
                &format!("SELECT count(*) FROM lingua.{table} WHERE user_id = $1::uuid"),
                &uid.to_string(),
            )
            .await,
            0,
            "lingua.{table} rows must be purged"
        );
    }

    // Replayed purge: everything already gone → still a success, deletes nothing.
    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("replayed lingua purge is a no-op success");

    // Deployed module, no data: purging a fresh account still succeeds.
    let empty = seed_user(
        &admin,
        "local",
        &format!("lingua-empty-{}@x.dev", uuid::Uuid::now_v7()),
    )
    .await;
    cymbra_worker::purge_user(&admin, &empty.to_string())
        .await
        .expect("purge with no lingua data must succeed");
}

/// The account deletion erases the ratings, unnames the reports and forgets an earlier
/// Music-only erasure (change: add-music-data-erasure). The first two survived it before.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn purge_erases_ratings_reporter_and_erasure_mark() {
    migrate().await;
    let music = connect("CYMBRA_MUSIC_DATABASE_URL").await;
    cymbra_music::MIGRATOR.run(&music).await.unwrap();
    let admin = connect("CYMBRA_ADMIN_DATABASE_URL").await;
    let (uid, piece) = (
        seed_user(
            &admin,
            "local",
            &format!("rt-{}@x.dev", uuid::Uuid::now_v7()),
        )
        .await,
        uuid::Uuid::now_v7(),
    );
    for sql in [
        "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
            confidence, sha256, origin_format, conversion_status, object_key, work_key, title, \
            proposed_by) \
         VALUES ($2, 'purge-it', 'https://example.test', $2::text, 'CC0-1.0', 'verified', \
            $2::text, 'mxl', 'converted', $2::text, '::', 'T', $1)",
        "INSERT INTO music.score_ratings (user_id, catalog_score_id, verdict) \
         VALUES ($1, $2, 'like')",
        "INSERT INTO music.content_reports (id, target_kind, target_id, reporter_id, reason) \
         VALUES ($2, 'catalog_score', $2::text, $1, 'other')",
        "INSERT INTO music.data_erasures (user_id, erased_at) \
         SELECT $1, 1 WHERE $2::uuid IS NOT NULL",
    ] {
        sqlx::query(sql)
            .bind(uid)
            .bind(piece)
            .execute(&admin)
            .await
            .unwrap();
    }

    cymbra_worker::purge_user(&admin, &uid.to_string())
        .await
        .expect("purge should succeed");

    for (sql, bind, left) in [
        (
            "SELECT count(*) FROM music.score_ratings WHERE user_id = $1::uuid",
            uid,
            0,
        ),
        (
            "SELECT count(*) FROM music.data_erasures WHERE user_id = $1::uuid",
            uid,
            0,
        ),
        (
            "SELECT count(*) FROM music.content_reports WHERE reporter_id = $1::uuid",
            uid,
            0,
        ),
        (
            "SELECT count(*) FROM music.content_reports WHERE id = $1::uuid",
            piece,
            1,
        ),
        (
            "SELECT count(*) FROM music.catalog_scores WHERE id = $1::uuid",
            piece,
            1,
        ),
    ] {
        assert_eq!(count(&admin, sql, &bind.to_string()).await, left, "{sql}");
    }
}
