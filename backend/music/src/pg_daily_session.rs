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

//! Postgres adapter of today's session (change: add-music-daily-session). Exercised by
//! the database test in `tests/`.

use async_trait::async_trait;
use chrono::{DateTime, NaiveDate, Utc};
use cymbra_platform::{AppError, Result};
use sqlx::{PgPool, Row};
use uuid::Uuid;

use crate::daily_session::{
    ActivityKind, DailyGoal, DailySessionRepo, DayState, DoneActivity, PathPlacement,
};

/// [`DailySessionRepo`] over the music pool.
pub struct PgDailySessionRepo {
    pool: PgPool,
}

impl PgDailySessionRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

fn internal(e: impl Into<anyhow::Error>) -> AppError {
    AppError::Internal(e.into())
}

fn time(ms: i64) -> Result<DateTime<Utc>> {
    DateTime::from_timestamp_millis(ms)
        .ok_or_else(|| AppError::InvalidArgument("time out of range".into()))
}

#[async_trait]
impl DailySessionRepo for PgDailySessionRepo {
    async fn sync(&self, user: &str, day: NaiveDate, news: DayState) -> Result<DayState> {
        let user = Uuid::parse_str(user)
            .map_err(|_| AppError::InvalidArgument("user id is not a uuid".into()))?;
        let mut tx = self.pool.begin().await.map_err(internal)?;
        for a in &news.done {
            sqlx::query(
                "INSERT INTO music.daily_activities (user_id, local_day, kind, item_id, done_at) \
                 VALUES ($1, $2, $3, $4, $5) \
                 ON CONFLICT (user_id, local_day, kind, item_id) DO UPDATE SET \
                   done_at = LEAST(music.daily_activities.done_at, excluded.done_at)",
            )
            .bind(user)
            .bind(a.local_day)
            .bind(a.kind.as_str())
            .bind(&a.item_id)
            .bind(time(a.done_at_ms)?)
            .execute(&mut *tx)
            .await
            .map_err(internal)?;
        }
        if let Some(goal) = news.goal {
            sqlx::query(
                "INSERT INTO music.daily_goals (user_id, activities, changed_at) \
                 VALUES ($1, $2, $3) \
                 ON CONFLICT (user_id) DO UPDATE SET \
                   activities = excluded.activities, changed_at = excluded.changed_at \
                 WHERE excluded.changed_at > music.daily_goals.changed_at",
            )
            .bind(user)
            .bind(goal.activities as i16)
            .bind(time(goal.changed_at_ms)?)
            .execute(&mut *tx)
            .await
            .map_err(internal)?;
        }
        if let Some(placement) = news.placement {
            sqlx::query(
                "INSERT INTO music.path_placements (user_id, lesson_id, placed_at) \
                 VALUES ($1, $2, $3) \
                 ON CONFLICT (user_id) DO UPDATE SET \
                   lesson_id = excluded.lesson_id, placed_at = excluded.placed_at \
                 WHERE excluded.placed_at > music.path_placements.placed_at",
            )
            .bind(user)
            .bind(&placement.lesson_id)
            .bind(time(placement.placed_at_ms)?)
            .execute(&mut *tx)
            .await
            .map_err(internal)?;
        }
        let rows = sqlx::query(
            "SELECT kind, item_id, done_at FROM music.daily_activities \
             WHERE user_id = $1 AND local_day = $2 ORDER BY done_at, kind, item_id",
        )
        .bind(user)
        .bind(day)
        .fetch_all(&mut *tx)
        .await
        .map_err(internal)?;
        let goal =
            sqlx::query("SELECT activities, changed_at FROM music.daily_goals WHERE user_id = $1")
                .bind(user)
                .fetch_optional(&mut *tx)
                .await
                .map_err(internal)?;
        let placement = sqlx::query(
            "SELECT lesson_id, placed_at FROM music.path_placements WHERE user_id = $1",
        )
        .bind(user)
        .fetch_optional(&mut *tx)
        .await
        .map_err(internal)?;
        tx.commit().await.map_err(internal)?;
        Ok(DayState {
            done: rows
                .iter()
                .filter_map(|r| {
                    Some(DoneActivity {
                        kind: ActivityKind::parse(r.get("kind"))?,
                        item_id: r.get("item_id"),
                        local_day: day,
                        done_at_ms: r.get::<DateTime<Utc>, _>("done_at").timestamp_millis(),
                    })
                })
                .collect(),
            goal: goal.map(|r| DailyGoal {
                activities: r.get::<i16, _>("activities").into(),
                changed_at_ms: r.get::<DateTime<Utc>, _>("changed_at").timestamp_millis(),
            }),
            placement: placement.map(|r| PathPlacement {
                lesson_id: r.get("lesson_id"),
                placed_at_ms: r.get::<DateTime<Utc>, _>("placed_at").timestamp_millis(),
            }),
        })
    }
}
