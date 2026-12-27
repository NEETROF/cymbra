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

//! Postgres adapter of the Music erasure (change: add-music-data-erasure): runs the
//! list of [`erasure`](crate::erasure). Exercised by the database tests in `tests/`.

use anyhow::Context;
use async_trait::async_trait;
use cymbra_platform::{AppError, Result};
use sqlx::{PgConnection, PgPool};
use uuid::Uuid;

use crate::erasure::{MusicDataRepo, Treatment, USER_COLUMNS};

/// Erase everything the `music` schema keeps about `user`, inside the caller's
/// transaction, and queue the removal of their stored files in that same transaction.
/// Leaves the erasure mark alone. A repeat finds nothing to delete and queues nothing.
pub async fn erase_music_data(conn: &mut PgConnection, user: Uuid) -> anyhow::Result<()> {
    for c in USER_COLUMNS {
        let Some(sql) = c.erase_sql() else { continue };
        if let Treatment::DeleteWithFiles(job) = c.treatment {
            let keys: Vec<String> = sqlx::query_scalar(&sql)
                .bind(user)
                .fetch_all(&mut *conn)
                .await
                .with_context(|| format!("erase {}", c.table))?;
            let spec =
                cymbra_jobs::registry::spec(job).with_context(|| format!("{job} spec missing"))?;
            for key in keys {
                let payload = serde_json::json!({ "object_key": key });
                let req = cymbra_jobs::EnqueueRequest::for_job(&spec, &payload, None)?;
                cymbra_jobs::transactional_enqueue(&mut *conn, &req).await?;
            }
        } else {
            sqlx::query(&sql)
                .bind(user)
                .execute(&mut *conn)
                .await
                .with_context(|| format!("erase {}.{}", c.table, c.column))?;
        }
    }
    Ok(())
}

/// [`MusicDataRepo`] over the music pool.
pub struct PgMusicDataRepo {
    pool: PgPool,
}

impl PgMusicDataRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

fn internal(e: impl Into<anyhow::Error>) -> AppError {
    AppError::Internal(e.into())
}

fn uid(user: &str) -> Result<Uuid> {
    Uuid::parse_str(user).map_err(|_| AppError::InvalidArgument("user id is not a uuid".into()))
}

#[async_trait]
impl MusicDataRepo for PgMusicDataRepo {
    async fn erase(&self, user: &str, now: i64) -> Result<i64> {
        let user = uid(user)?;
        let mut tx = self.pool.begin().await.map_err(internal)?;
        // The mark first: its row lock makes two erasures of the same player wait for
        // each other.
        let mark: i64 = sqlx::query_scalar(
            "INSERT INTO music.data_erasures (user_id, erased_at) VALUES ($1, $2) \
             ON CONFLICT (user_id) DO UPDATE SET \
               erased_at = GREATEST(music.data_erasures.erased_at, excluded.erased_at) \
             RETURNING erased_at",
        )
        .bind(user)
        .bind(now)
        .fetch_one(&mut *tx)
        .await
        .map_err(internal)?;
        erase_music_data(&mut tx, user).await.map_err(internal)?;
        tx.commit().await.map_err(internal)?;
        Ok(mark)
    }

    async fn erased_at(&self, user: &str) -> Result<i64> {
        let mark: Option<i64> =
            sqlx::query_scalar("SELECT erased_at FROM music.data_erasures WHERE user_id = $1")
                .bind(uid(user)?)
                .fetch_optional(&self.pool)
                .await
                .map_err(internal)?;
        Ok(mark.unwrap_or(0))
    }
}
