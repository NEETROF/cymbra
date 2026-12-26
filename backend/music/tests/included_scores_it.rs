//! The scores shipped in the app against a real Postgres (change:
//! include-catalogue-scores-in-music): what the table itself refuses, the audit log,
//! and what the maintenance passes leave alone.
//!
//! Run: `cargo test -p cymbra-music --test included_scores_it -- --ignored`

use cymbra_music::backfill::{
    AddedFacets, DifficultyBackfillRepo, FacetBackfillRepo, ScoreTable, TitleBackfillRepo,
};
use cymbra_music::catalog_search::CatalogSearchRepo;
use cymbra_music::pg::PgReconcileRepo;
use cymbra_music::reconcile::ReconcileRepo;
use cymbra_music::{
    PgAddedFacetsRepo, PgCatalogSearchRepo, PgDifficultyBackfillRepo, PgTitleBackfillRepo,
};
use sqlx::PgPool;

const ADMIN: &str = "66666666-6666-7666-8666-666666666666";

async fn connect() -> PgPool {
    let url =
        std::env::var("CYMBRA_MUSIC_DATABASE_URL").expect("CYMBRA_MUSIC_DATABASE_URL must be set");
    let pool = PgPool::connect(&url).await.expect("connect music");
    cymbra_music::MIGRATOR
        .run(&pool)
        .await
        .expect("migrate music");
    pool
}

/// An accepted percussion score with a guessed level: every pass would pick it up.
async fn seed(pool: &PgPool) -> uuid::Uuid {
    let id = uuid::Uuid::now_v7();
    sqlx::query(
        "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
            confidence, sha256, origin_format, conversion_status, object_key, work_key, \
            moderation_status, title, instrument, level, level_source) \
         VALUES ($1, 'included-it', 'https://example.test', $2, 'CC0-1.0', 'verified', $2, \
            'mxl', 'converted', $2, '::', 'accepted', 'T', 'percussion', 'beginner', 'heuristic')",
    )
    .bind(id)
    .bind(id.to_string())
    .execute(pool)
    .await
    .expect("seed");
    id
}

/// Run `sql` (which takes the id as `$1`) and return the refusal, if any.
async fn refusal(pool: &PgPool, sql: &str, id: uuid::Uuid) -> Option<String> {
    let result = sqlx::query(sql).bind(id).execute(pool).await;
    result.err().map(|e| e.to_string())
}

const DELETE: &str = "DELETE FROM music.catalog_scores WHERE id = $1";

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_table_protects_a_marked_score_until_the_mark_is_lifted() {
    let pool = connect().await;
    let repo = PgCatalogSearchRepo::new(pool.clone());
    let id = seed(&pool).await;
    let key = id.to_string();

    assert!(repo.set_included(&key, ADMIN, true, None).await.unwrap());
    assert!(!repo.set_included(&key, ADMIN, true, None).await.unwrap());
    let hit = repo.hit_by_id(&key, false).await.unwrap().expect("visible");
    assert!(hit.included);

    for (sql, why) in [
        (DELETE, "included_in_app"),
        (
            "UPDATE music.catalog_scores SET sha256 = sha256 || 'x' WHERE id = $1",
            "included_in_app",
        ),
        (
            "UPDATE music.catalog_scores SET object_key = 'other', included_at = NULL WHERE id = $1",
            "included_in_app",
        ),
        (
            "UPDATE music.catalog_scores SET moderation_status = 'rejected' WHERE id = $1",
            "catalog_scores_included_accepted_check",
        ),
    ] {
        let refused = refusal(&pool, sql, id).await.unwrap_or_default();
        assert!(refused.contains(why), "{sql}: {refused:?}");
    }
    // `$1` is unused by a TRUNCATE, so it is run without the helper. Refused, it
    // changes nothing; it would otherwise empty the test database.
    let truncate = sqlx::raw_sql("TRUNCATE music.catalog_scores CASCADE")
        .execute(&pool)
        .await;
    assert!(
        truncate
            .unwrap_err()
            .to_string()
            .contains("included_in_app")
    );

    // Names, level and derived columns stay editable.
    let edit = "UPDATE music.catalog_scores SET title = 'U', level = 'advanced', \
                opening_notes = '1', preview_rendered_at = now() WHERE id = $1";
    assert_eq!(refusal(&pool, edit, id).await, None);

    assert!(
        repo.set_included(&key, ADMIN, false, Some("rights claim"))
            .await
            .unwrap()
    );
    assert!(
        repo.set_moderation_status(&key, "rejected", ADMIN, Some("claim"))
            .await
            .unwrap()
    );
    assert_eq!(refusal(&pool, DELETE, id).await, None);

    // The log outlives the row it describes.
    let log: Vec<(String, Option<String>)> = sqlx::query_as(
        "SELECT action, reason FROM music.catalog_score_log WHERE catalog_score_id = $1 ORDER BY id",
    )
    .bind(id)
    .fetch_all(&pool)
    .await
    .unwrap();
    let entry = |a: &str, r: Option<&str>| (a.to_string(), r.map(str::to_string));
    assert_eq!(
        log,
        [
            entry("included", None),
            entry("released", Some("rights claim")),
            entry("rejected", Some("claim")),
        ]
    );
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_maintenance_passes_leave_a_marked_score_alone() {
    let pool = connect().await;
    let id = seed(&pool).await;
    let key = id.to_string();
    // The page that starts right before the row holds it, whatever else is stored.
    let before = uuid::Uuid::from_u128(id.as_u128() - 1).to_string();

    let titles = PgTitleBackfillRepo::new(pool.clone());
    let levels = PgDifficultyBackfillRepo::new(pool.clone());
    let picked = async || {
        let t = titles.page(&before, None, 1).await.unwrap();
        let l = levels.page_percussion_heuristic(&before, 1).await.unwrap();
        (t.iter().any(|r| r.id == key), l.iter().any(|r| r.id == key))
    };
    assert_eq!(picked().await, (true, true));

    let repo = PgCatalogSearchRepo::new(pool.clone());
    repo.set_included(&key, ADMIN, true, None).await.unwrap();
    assert_eq!(picked().await, (false, false));

    // Completing a derived column stays possible, and the file stays referenced, so
    // the reconciliation never takes it for an orphan.
    let facets = PgAddedFacetsRepo::new(pool.clone());
    let page = facets.page(ScoreTable::Catalog, &before, 1).await.unwrap();
    assert!(page.iter().any(|r| r.id == key));
    let found = AddedFacets {
        opening_notes: Some("1 x".to_string()),
        ..AddedFacets::default()
    };
    facets
        .update(ScoreTable::Catalog, &key, Some(found))
        .await
        .unwrap();
    let keys = PgReconcileRepo::new(pool.clone())
        .page_object_keys(&before, 1)
        .await
        .unwrap();
    assert!(keys.iter().any(|(_, k)| *k == key));

    repo.set_included(&key, ADMIN, false, Some("end of the test"))
        .await
        .unwrap();
    assert_eq!(refusal(&pool, DELETE, id).await, None);
}
