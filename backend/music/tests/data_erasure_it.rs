//! The Music-only erasure against a real Postgres (change: add-music-data-erasure), as
//! `music_svc`: every listed table is emptied for the caller alone, the files are queued
//! on the right store, and the rest stays. Requires the dev infra with the roles
//! bootstrapped; runs the `jobs` and `music` migrations.
//!
//! Run: `cargo test -p cymbra-music --test data_erasure_it -- --ignored`

use cymbra_music::erasure::{Treatment, USER_COLUMNS};
use cymbra_music::{MusicDataRepo, PgMusicDataRepo};
use sqlx::PgPool;
use uuid::Uuid;

async fn pool(var: &str) -> PgPool {
    let url = std::env::var(var).unwrap_or_else(|_| panic!("{var} must be set"));
    PgPool::connect(&url)
        .await
        .unwrap_or_else(|e| panic!("connect {var}: {e}"))
}

/// Migrated `(worker_svc, music_svc)` pools.
async fn pools() -> (PgPool, PgPool) {
    let worker = pool("CYMBRA_WORKER_DATABASE_URL").await;
    cymbra_jobs::MIGRATOR.run(&worker).await.expect("jobs");
    let music = pool("CYMBRA_MUSIC_DATABASE_URL").await;
    cymbra_music::MIGRATOR.run(&music).await.expect("music");
    (worker, music)
}

/// One row for `$1` in every table that names a user; `$2` is a published piece they
/// proposed.
const SEED: &[&str] = &[
    "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
        confidence, sha256, origin_format, conversion_status, object_key, work_key, \
        moderation_status, title, proposed_by, reviewed_by, edited_by) \
     VALUES ($2, 'erase-it', 'https://example.test', $2::text, 'CC0-1.0', 'verified', \
        $2::text, 'mxl', 'converted', $2::text, '::', 'accepted', 'T', $1, $1, $1)",
    "INSERT INTO music.catalog_edits (catalog_score_id, editor, field) VALUES ($2, $1, 'title')",
    "INSERT INTO music.catalog_score_log (catalog_score_id, actor, action) \
     VALUES ($2, $1, 'included')",
    "INSERT INTO music.soundfonts (id, label, license, object_key, uploaded_by, reviewed_by) \
     VALUES ($2::text, 'F', 'CC0-1.0', $2::text || '.sf2', $1, $1)",
    "INSERT INTO music.user_scores (id, owner_id, level, rights_basis, rights_ack, sha256, \
        object_key) VALUES ($2, $1, 'beginner', 'own_work', true, $1::text, \
        'user-scores/' || $1::text)",
    "INSERT INTO music.user_soundfonts (id, user_id, label, object_key, content_sha256, \
        size_bytes) VALUES ($2, $1, 'S', 'user/' || $1::text, $1::text, 1)",
    "INSERT INTO music.user_library (owner_id, catalog_id) VALUES ($1, $2)",
    "INSERT INTO music.user_score_collections (id, owner_id, name) VALUES ($2, $1, 'C')",
    "INSERT INTO music.user_score_collection_items (collection_id, user_score_id) \
     SELECT $2, $2 WHERE $1::uuid IS NOT NULL",
    "INSERT INTO music.user_collection_catalog_items (collection_id, catalog_id) \
     SELECT $2, $2 WHERE $1::uuid IS NOT NULL",
    "INSERT INTO music.play_sessions (id, user_id, played_at, overall_sync_pct) \
     VALUES ($2, $1, now(), 80)",
    "INSERT INTO music.practice_sessions (id, user_id, practiced_at) VALUES ($2, $1, now())",
    "INSERT INTO music.piece_runs (session_id, user_id, score_id, played_at, score, way) \
     VALUES ($2, $1, 's', now(), 80, 'whole')",
    "INSERT INTO music.practice_places (user_id, score_id, held, changed_at) \
     VALUES ($1, $2::text, true, now())",
    "INSERT INTO music.daily_activities (user_id, local_day, kind, item_id, done_at) \
     VALUES ($1, current_date, 'lesson', $2::text, now())",
    "INSERT INTO music.daily_goals (user_id, activities, changed_at) \
     SELECT $1, 3, now() WHERE $2::uuid IS NOT NULL",
    "INSERT INTO music.path_placements (user_id, lesson_id, placed_at) VALUES ($1, $2::text, now())",
    "INSERT INTO music.practice_streaks (user_id) SELECT $1 WHERE $2::uuid IS NOT NULL",
    "INSERT INTO music.course_progress (user_id, course_id) VALUES ($1, $2::text)",
    "INSERT INTO music.leaderboard_bests (user_id, catalog_score_id, mode, best_subscore, \
        tiebreak_metric, achieved_at) VALUES ($1, $2, 'tempo', 1, 1, now())",
    "INSERT INTO music.global_season_bests (user_id, season_id, catalog_score_id, mode, \
        best_subscore, achieved_at) VALUES ($1, 's', $2, 'tempo', 1, now())",
    "INSERT INTO music.global_season_snapshots (season_id, mode, user_id, global_score, \
        contributing_pieces, reached_at) VALUES ($2::text, 'tempo', $1, 1, 1, now())",
    "INSERT INTO music.curation_points (user_id, award_kind, amount, catalog_score_id) \
     VALUES ($1, 'coverage', 5, $2)",
    "INSERT INTO music.curation_grants (user_id, grant_kind, key) VALUES ($1, 'badge', $2::text)",
    "INSERT INTO music.score_engagements (user_id, catalog_score_id) VALUES ($1, $2)",
    "INSERT INTO music.score_ratings (user_id, catalog_score_id, verdict) VALUES ($1, $2, 'like')",
    "INSERT INTO music.catalog_day_access (user_id, catalog_id, day) \
     VALUES ($1, $2, current_date)",
    "INSERT INTO music.offline_cache_secrets (user_id, secret) \
     SELECT $1, 'x'::bytea WHERE $2::uuid IS NOT NULL",
    "INSERT INTO music.content_reports (id, target_kind, target_id, reporter_id, reason, \
        reviewed_by) VALUES ($2, 'catalog_score', $2::text, $1, 'other', $1)",
    "INSERT INTO music.user_score_takedowns (id, user_score_id, owner_id, admin_id, sha256, \
        reason) VALUES ($2, $2, $1, $1, $1::text, 'rights')",
];

/// Returns the seeded piece.
async fn seed(music: &PgPool, user: Uuid) -> Uuid {
    let piece = Uuid::now_v7();
    for sql in SEED {
        sqlx::query(sql)
            .bind(user)
            .bind(piece)
            .execute(music)
            .await
            .unwrap_or_else(|e| panic!("{sql}: {e}"));
    }
    piece
}

async fn rows(music: &PgPool, table: &str, column: &str, user: Uuid) -> i64 {
    sqlx::query_scalar(&format!("SELECT count(*) FROM {table} WHERE {column} = $1"))
        .bind(user)
        .fetch_one(music)
        .await
        .unwrap()
}

/// How many `job` messages name the file `key`.
async fn queued(worker: &PgPool, job: &str, key: &str) -> i64 {
    sqlx::query_scalar(
        "SELECT count(*) FROM jobs.mq_payloads \
         WHERE name = $1 AND payload_json->>'object_key' = $2",
    )
    .bind(job)
    .bind(key)
    .fetch_one(worker)
    .await
    .unwrap()
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn erases_the_caller_everywhere_and_nobody_else() {
    let (worker, music) = pools().await;
    let repo = PgMusicDataRepo::new(music.clone());
    let (player, other) = (Uuid::now_v7(), Uuid::now_v7());
    let piece = seed(&music, player).await;
    seed(&music, other).await;
    for c in USER_COLUMNS {
        if c.table != "music.data_erasures" {
            let seeded = rows(&music, c.table, c.column, player).await;
            assert_eq!(seeded, 1, "seed {}.{}", c.table, c.column);
        }
    }

    assert_eq!(repo.erased_at(&player.to_string()).await.unwrap(), 0);
    assert_eq!(repo.erase(&player.to_string(), 5_000).await.unwrap(), 5_000);

    for c in USER_COLUMNS {
        let left = rows(&music, c.table, c.column, player).await;
        let kept = matches!(c.treatment, Treatment::Keep(_));
        assert_eq!(left, i64::from(kept), "{}.{}", c.table, c.column);
        if c.table != "music.data_erasures" {
            let others = rows(&music, c.table, c.column, other).await;
            assert_eq!(others, 1, "another player's {}.{}", c.table, c.column);
        }
    }
    // The report is still there, without its author; the piece is still published.
    assert_eq!(rows(&music, "music.content_reports", "id", piece).await, 1);
    let status: String =
        sqlx::query_scalar("SELECT moderation_status FROM music.catalog_scores WHERE id = $1")
            .bind(piece)
            .fetch_one(&music)
            .await
            .unwrap();
    assert_eq!(status, "accepted");

    // Each file goes to the job of its own store, once.
    let (score, sound) = (format!("user-scores/{player}"), format!("user/{player}"));
    assert_eq!(queued(&worker, "purge_score_object", &score).await, 1);
    assert_eq!(queued(&worker, "purge_soundfont_object", &sound).await, 1);
    assert_eq!(queued(&worker, "purge_score_object", &sound).await, 0);
    assert_eq!(queued(&worker, "purge_soundfont_object", &score).await, 0);

    // Again, with a clock behind: nothing more is queued and the mark stays.
    assert_eq!(repo.erase(&player.to_string(), 4_000).await.unwrap(), 5_000);
    assert_eq!(repo.erased_at(&player.to_string()).await.unwrap(), 5_000);
    assert_eq!(repo.erased_at(&other.to_string()).await.unwrap(), 0);
    assert_eq!(queued(&worker, "purge_score_object", &score).await, 1);
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_failure_part_way_erases_nothing() {
    let (_worker, music) = pools().await;
    let player = Uuid::now_v7();
    seed(&music, player).await;
    let mut tx = music.begin().await.unwrap();
    cymbra_music::erase_music_data(&mut tx, player)
        .await
        .unwrap();
    tx.rollback().await.unwrap();
    assert_eq!(
        rows(&music, "music.play_sessions", "user_id", player).await,
        1
    );
    assert_eq!(
        rows(&music, "music.user_scores", "owner_id", player).await,
        1
    );
}
