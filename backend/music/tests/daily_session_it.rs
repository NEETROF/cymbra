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

//! Today's session against a real Postgres (change: add-music-daily-session), as
//! `music_svc`. Requires the dev infra with the roles bootstrapped.
//!
//! Run: `cargo test -p cymbra-music --test daily_session_it -- --ignored`

use cymbra_music::daily_session::{
    ActivityKind, DailyGoal, DailySessionRepo, DayState, DoneActivity, PathPlacement, parse_day,
};
use cymbra_music::{MusicDataRepo, PgDailySessionRepo, PgMusicDataRepo};
use sqlx::PgPool;

fn done(kind: ActivityKind, item: &str, day: &str, at: i64) -> DoneActivity {
    DoneActivity {
        kind,
        item_id: item.into(),
        local_day: parse_day(day).unwrap(),
        done_at_ms: at,
    }
}

fn goal(activities: i32, at: i64) -> Option<DailyGoal> {
    Some(DailyGoal {
        activities,
        changed_at_ms: at,
    })
}

fn placement(lesson: &str, at: i64) -> Option<PathPlacement> {
    Some(PathPlacement {
        lesson_id: lesson.into(),
        placed_at_ms: at,
    })
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn two_devices_share_the_day_and_the_goal() {
    let url =
        std::env::var("CYMBRA_MUSIC_DATABASE_URL").expect("CYMBRA_MUSIC_DATABASE_URL must be set");
    let pool = PgPool::connect(&url).await.expect("connect music");
    cymbra_music::MIGRATOR
        .run(&pool)
        .await
        .expect("migrate music");
    let repo = PgDailySessionRepo::new(pool.clone());
    let user = uuid::Uuid::now_v7().to_string();
    let other = uuid::Uuid::now_v7().to_string();
    let today = parse_day("2026-12-31").unwrap();
    let lesson = done(ActivityKind::Lesson, "l", "2026-12-31", 2_000);
    let review = done(ActivityKind::Review, "l", "2026-12-31", 1_000);
    let yesterday = done(ActivityKind::Piece, "p", "2026-12-30", 500);

    let phone = DayState {
        done: vec![lesson.clone(), yesterday],
        goal: goal(3, 2_000),
        placement: placement("", 1_000),
    };
    let known = repo.sync(&user, today, phone.clone()).await.unwrap();
    assert_eq!(known.done, std::slice::from_ref(&lesson));
    assert_eq!(known.goal, goal(3, 2_000));

    // The tablet did the lesson again later, and changed the goal earlier.
    let tablet = DayState {
        done: vec![
            done(ActivityKind::Lesson, "l", "2026-12-31", 9_000),
            review.clone(),
        ],
        goal: goal(1, 1_000),
        placement: placement("u4", 3_000),
    };
    let known = repo.sync(&user, today, tablet).await.unwrap();
    assert_eq!(known.done, [review, lesson]);
    assert_eq!(known.goal, goal(3, 2_000));
    assert_eq!(known.placement, placement("u4", 3_000));

    // Sent again, nothing changes; somebody else sees nothing.
    assert_eq!(repo.sync(&user, today, phone).await.unwrap(), known);
    let theirs = repo.sync(&other, today, DayState::default()).await.unwrap();
    assert_eq!(theirs, DayState::default());

    PgMusicDataRepo::new(pool)
        .erase(&user, 10_000)
        .await
        .unwrap();
    let left = repo.sync(&user, today, DayState::default()).await.unwrap();
    assert_eq!(left, DayState::default());
}
