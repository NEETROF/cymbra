//! The rating deck's Postgres query (change: restrict-rating-deck-unreviewed-sources).
//! Its WHERE mirrors `is_community_rateable`, which the unit tests only cover through
//! the in-memory double, so this checks the two agree.
//!
//! Needs `CYMBRA_MUSIC_DATABASE_URL`.
//! Run: `cargo test -p cymbra-music --test rating_deck_it -- --ignored`

use std::collections::HashSet;

use cymbra_music::catalog_search::{CatalogSearchRepo, is_community_rateable};
use cymbra_music::pg::PgCatalogSearchRepo;
use sqlx::PgPool;

async fn seed(music: &PgPool, source: &str, status: &str) -> String {
    let piece = uuid::Uuid::new_v4();
    sqlx::query(
        "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
            confidence, sha256, origin_format, conversion_status, object_key, work_key, \
            moderation_status, title) \
         VALUES ($1, $4, 'https://example.test', $2, 'CC0-1.0', 'verified', $2, 'mxl', \
            'converted', $2, $2, $3, 'Test piece')",
    )
    .bind(piece)
    .bind(piece.to_string())
    .bind(status)
    .bind(source)
    .execute(music)
    .await
    .expect("seed catalog piece");
    piece.to_string()
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn deck_query_agrees_with_the_shared_rule() {
    let url =
        std::env::var("CYMBRA_MUSIC_DATABASE_URL").expect("CYMBRA_MUSIC_DATABASE_URL must be set");
    let music = PgPool::connect(&url).await.expect("connect music");
    cymbra_music::MIGRATOR
        .run(&music)
        .await
        .expect("migrate music");

    let mut seeded = Vec::new();
    for source in ["pdmx", "mutopia", "user-proposal"] {
        for status in ["pending", "accepted", "rejected"] {
            seeded.push((source, status, seed(&music, source, status).await));
        }
    }

    let repo = PgCatalogSearchRepo::new(music.clone());
    let rater = uuid::Uuid::new_v4().to_string();
    let dealt: HashSet<String> = repo
        .rating_deck(&rater, 100_000, 0, false, None)
        .await
        .expect("deck query")
        .into_iter()
        .map(|h| h.id)
        .collect();

    for (source, status, id) in &seeded {
        assert_eq!(
            dealt.contains(id),
            is_community_rateable(status, source),
            "{status} {source}"
        );
    }

    for (_, _, id) in &seeded {
        sqlx::query("DELETE FROM music.catalog_scores WHERE id = $1::uuid")
            .bind(id)
            .execute(&music)
            .await
            .expect("clean up");
    }
}
