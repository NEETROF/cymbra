//! The details the lists carry (change: extend-music-list-details) against a real
//! Postgres: the points ledger, the collections of a score, the measures of a hit.
//! The unit tests cover the rules through the in-memory doubles; this checks the SQL.
//!
//! Needs `CYMBRA_MUSIC_DATABASE_URL`.
//! Run: `cargo test -p cymbra-music --test list_details_it -- --ignored`

use cymbra_music::catalog_search::CatalogSearchRepo;
use cymbra_music::curation_rewards::CurationRewardsRepo;
use cymbra_music::curation_rewards_core::AwardKind;
use cymbra_music::pg::PgCatalogSearchRepo;
use cymbra_music::user_collections::{Collection, UserCollectionRepo};
use cymbra_music::{PgCurationRewardsRepo, PgUserCollectionRepo};
use sqlx::PgPool;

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

fn new_id() -> String {
    uuid::Uuid::now_v7().to_string()
}

async fn delete(pool: &PgPool, sql: &str, id: &str) {
    sqlx::query(sql)
        .bind(id)
        .execute(pool)
        .await
        .expect("clean up");
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_ledger_keeps_the_piece_and_the_score() {
    let pool = connect().await;
    let repo = PgCurationRewardsRepo::new(pool.clone());
    let user = new_id();
    for (kind, piece, key, score) in [
        (
            AwardKind::Performance,
            Some("p1"),
            "performance:1",
            Some(94.5),
        ),
        (AwardKind::Practice, Some("p2"), "practice:1", None),
        (AwardKind::Practice, None, "practice:0", None),
    ] {
        assert!(
            repo.append_play_award(&user, kind, 3, piece, key, score)
                .await
                .unwrap()
        );
    }
    let recent = repo.recent_awards(&user, 10).await.unwrap();
    let seen: Vec<_> = recent.iter().map(|e| (e.piece(), e.score_pct)).collect();
    assert_eq!(
        seen,
        [(None, None), (Some("p2"), None), (Some("p1"), Some(94.5))]
    );
    // A practised piece never counts as a paid run of it.
    assert_eq!(
        repo.performance_count_for_piece(&user, "p2").await.unwrap(),
        0
    );
    delete(
        &pool,
        "DELETE FROM music.curation_points WHERE user_id = $1::uuid",
        &user,
    )
    .await;
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn memberships_are_the_owners_and_newest_collection_first() {
    let pool = connect().await;
    let repo = PgUserCollectionRepo::new(pool.clone());
    let (mine, theirs) = (new_id(), new_id());
    let mut scores = Vec::new();
    for owner in [&mine, &theirs] {
        let id = new_id();
        sqlx::query(
            "INSERT INTO music.user_scores (id, owner_id, level, rights_basis, rights_ack, \
                sha256, size_bytes, object_key, work_key) \
             VALUES ($1::uuid, $2::uuid, 'beginner', 'own_work', true, $1, 1, $1, '::')",
        )
        .bind(&id)
        .bind(owner)
        .execute(&pool)
        .await
        .expect("seed own score");
        scores.push(id);
    }
    let mut collections = Vec::new();
    for (owner, created_at) in [(&mine, 1), (&mine, 2), (&theirs, 3)] {
        let id = new_id();
        repo.create(&Collection {
            id: id.clone(),
            owner_id: owner.clone(),
            name: format!("c{created_at}"),
            created_at,
        })
        .await
        .unwrap();
        collections.push(id);
    }
    // Filed in the newest first, so the order cannot come from the filing.
    for (c, s, owner) in [(1, 0, &mine), (0, 0, &mine), (2, 1, &theirs)] {
        repo.add_item(&collections[c], &scores[s], owner)
            .await
            .unwrap();
    }
    let pair = |s: usize, c: usize| (scores[s].clone(), collections[c].clone());
    assert_eq!(
        repo.list_memberships(&mine).await.unwrap(),
        [pair(0, 1), pair(0, 0)]
    );
    assert_eq!(repo.list_memberships(&theirs).await.unwrap(), [pair(1, 2)]);
    for owner in [&mine, &theirs] {
        for table in ["user_score_collections", "user_scores"] {
            delete(
                &pool,
                &format!("DELETE FROM music.{table} WHERE owner_id = $1::uuid"),
                owner,
            )
            .await;
        }
    }
}

/// Seeds an accepted catalogue piece of eight measures.
async fn seed_piece(pool: &PgPool) -> String {
    let id = new_id();
    sqlx::query(
        "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
            confidence, sha256, origin_format, conversion_status, object_key, work_key, \
            moderation_status, title, measure_count) \
         VALUES ($1::uuid, 'it-measures', 'https://example.test', $1, 'CC0-1.0', 'verified', $1, \
            'mxl', 'converted', $1, '::', 'accepted', 'Eight bars', 8)",
    )
    .bind(&id)
    .execute(pool)
    .await
    .expect("seed catalog piece");
    id
}

/// Catalogue pieces filed in collections (change: restyle-music-app).
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn filed_catalogue_pieces_follow_their_collection_and_their_piece() {
    let pool = connect().await;
    let repo = PgUserCollectionRepo::new(pool.clone());
    let (mine, theirs) = (new_id(), new_id());
    let (a, b) = (seed_piece(&pool).await, seed_piece(&pool).await);
    let (old, new) = (new_id(), new_id());
    for (id, created_at) in [(&old, 1), (&new, 2)] {
        repo.create(&Collection {
            id: id.clone(),
            owner_id: mine.clone(),
            name: format!("c{created_at}"),
            created_at,
        })
        .await
        .unwrap();
    }
    for (c, piece) in [(&new, &a), (&old, &a), (&old, &a), (&old, &b)] {
        repo.add_catalog_item(c, piece, &mine).await.unwrap();
    }
    let pair = |p: &String, c: &String| (p.clone(), c.clone());
    // The last filed first, then the newest collection first.
    assert_eq!(
        repo.list_catalog_memberships(&mine).await.unwrap(),
        [pair(&b, &old), pair(&a, &new), pair(&a, &old)]
    );
    // Not someone else's collection, nor a piece that does not exist.
    assert!(repo.add_catalog_item(&old, &a, &theirs).await.is_err());
    assert!(
        repo.add_catalog_item(&old, &new_id(), &mine)
            .await
            .is_err_and(|e| matches!(e, cymbra_platform::AppError::NotFound(_)))
    );
    for _ in 0..2 {
        repo.remove_catalog_item(&new, &a, &mine).await.unwrap();
    }
    // A piece withdrawn from the catalogue, then a deleted collection.
    let drop_piece = "DELETE FROM music.catalog_scores WHERE id = $1::uuid";
    delete(&pool, drop_piece, &b).await;
    assert_eq!(
        repo.list_catalog_memberships(&mine).await.unwrap(),
        [pair(&a, &old)]
    );
    repo.delete(&old, &mine).await.unwrap();
    assert!(
        repo.list_catalog_memberships(&mine)
            .await
            .unwrap()
            .is_empty()
    );
    repo.delete(&new, &mine).await.unwrap();
    delete(&pool, drop_piece, &a).await;
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_hit_reads_its_stored_measures() {
    let pool = connect().await;
    let id = seed_piece(&pool).await;
    let repo = PgCatalogSearchRepo::new(pool.clone());
    let hit = repo.hit_by_id(&id, false).await.unwrap().unwrap();
    let many = repo.hits_by_ids(std::slice::from_ref(&id)).await.unwrap();
    delete(
        &pool,
        "DELETE FROM music.catalog_scores WHERE id = $1::uuid",
        &id,
    )
    .await;
    assert_eq!(hit.measure_count, 8);
    assert_eq!(many[0].measure_count, 8);
}
