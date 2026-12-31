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

//! The results of the piece steps against a real Postgres (change:
//! add-music-piece-lessons), as `music_svc`.
//! Requires the dev infra with the roles bootstrapped.
//!
//! Run: `cargo test -p cymbra-music --test course_progress_it -- --ignored`

use cymbra_music::{CourseProgressStore, PgCourseProgressStore};
use sqlx::PgPool;

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_piece_run_keeps_the_first_pass_and_the_best_and_completes_nothing() {
    let url =
        std::env::var("CYMBRA_MUSIC_DATABASE_URL").expect("CYMBRA_MUSIC_DATABASE_URL must be set");
    let pool = PgPool::connect(&url).await.expect("connect music");
    cymbra_music::MIGRATOR
        .run(&pool)
        .await
        .expect("migrate music");
    let store = PgCourseProgressStore::new(pool);
    let user = uuid::Uuid::now_v7().to_string();
    let run = async |passed, pct| {
        store
            .record_piece_result(&user, "u1-piece", passed, pct)
            .await
            .expect("record")
    };

    let missed = run(false, 48.0).await;
    assert!(!missed.newly_passed);
    let first = run(true, 84.0).await;
    assert!(first.newly_passed);
    let passed_at = store.list(&user).await.expect("list")[0].passed_at;
    assert!(passed_at.is_some());

    let lower = run(false, 30.0).await;
    assert!(!lower.newly_passed);
    assert_eq!(lower.best_sync_pct, 84.0);
    let again = run(true, 90.0).await;
    assert!(!again.newly_passed);

    let row = store.list(&user).await.expect("list").remove(0);
    assert_eq!(row.passed_at, passed_at);
    assert_eq!(row.best_sync_pct, Some(90.0));
    assert!(!row.completed);
    assert_eq!(row.play_count, 0);

    // The end of the lesson still counts as its first completion.
    let done = store
        .record_completion(&user, "u1-piece")
        .await
        .expect("complete");
    assert!(done.newly_completed);
    let row = store.list(&user).await.expect("list").remove(0);
    assert!(row.completed);
    assert_eq!(row.best_sync_pct, Some(90.0));
}
