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

//! What a sound is, against a real Postgres (change: add-music-sound-models), as
//! `music_svc`. Requires the dev infra with the roles bootstrapped.
//!
//! Run: `cargo test -p cymbra-music --test soundfont_model_it -- --ignored`

use cymbra_music::{PgSoundFontRepo, SoundFontRepo};
use sqlx::PgPool;

const MIGRATION: &str = include_str!("../migrations/0045_soundfont_model.sql");

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_model_is_kept_changed_and_removed() {
    let url =
        std::env::var("CYMBRA_MUSIC_DATABASE_URL").expect("CYMBRA_MUSIC_DATABASE_URL must be set");
    let pool = PgPool::connect(&url).await.expect("connect music");
    cymbra_music::MIGRATOR
        .run(&pool)
        .await
        .expect("migrate music");
    let repo = PgSoundFontRepo::new(pool.clone());
    let id = "upright-piano-kw";
    let model = async || repo.lookup(id).await.unwrap().unwrap().model;

    // The sound every database is seeded with is one of those the migration names.
    sqlx::query("UPDATE music.soundfonts SET model = NULL WHERE id = $1")
        .bind(id)
        .execute(&pool)
        .await
        .unwrap();
    sqlx::raw_sql(MIGRATION).execute(&pool).await.unwrap();
    assert_eq!(model().await.as_deref(), Some("upright"));

    let edit = async |to: Option<Option<&str>>| {
        assert!(
            repo.update_meta(id, "Upright Piano KW", "CC0-1.0", None, to)
                .await
                .unwrap()
        );
    };
    edit(Some(Some("felt"))).await;
    edit(None).await;
    assert_eq!(model().await.as_deref(), Some("felt"));
    // A choice made in the back office is never overwritten by the migration.
    sqlx::raw_sql(MIGRATION).execute(&pool).await.unwrap();
    assert_eq!(model().await.as_deref(), Some("felt"));
    edit(Some(None)).await;
    assert_eq!(model().await, None);

    sqlx::raw_sql(MIGRATION).execute(&pool).await.unwrap();
}
