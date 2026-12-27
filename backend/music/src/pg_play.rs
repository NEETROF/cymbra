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

//! Postgres-backed [`PlayRepo`] (change: add-play-activity-profile) — thin I/O
//! glue (excluded from the coverage gate; exercised by the integration tests).
//! Ingestion is idempotent by the client session id (`ON CONFLICT (id) DO
//! NOTHING`).

use async_trait::async_trait;
use cymbra_platform::{AppError, Result};
use sqlx::{PgPool, Row};

use crate::play::{
    PlayRepo, PlaySession, PlayedPieceRef, PracticePoint, PracticeSession, SessionPoint,
};

fn internal(e: sqlx::Error) -> AppError {
    AppError::Internal(anyhow::anyhow!("play db: {e}"))
}

fn parse_uuid(s: &str, what: &str) -> Result<uuid::Uuid> {
    uuid::Uuid::parse_str(s).map_err(|_| AppError::InvalidArgument(format!("invalid {what}")))
}

/// The pieces `$1` has played and can open now, `$3` at most; `$2` tells whether
/// percussion pieces are theirs to see (change: add-music-played-pieces).
///
/// A `score_id` is a catalogue id, an upload id, or the slug of an included piece; the
/// oldest ones are titles, which no branch keeps. A detail that was pruned, or that
/// names no hands, counts as a run of the whole piece.
const PLAYED_PIECES: &str = "\
    WITH runs AS ( \
        SELECT score_id, max(played_at) AS last_at, \
               max(overall_sync_pct) FILTER (WHERE session_result IS NULL \
                   OR coalesce(session_result->>'hands', 'both') = 'both') AS best \
        FROM music.play_sessions WHERE user_id = $1 AND score_id IS NOT NULL \
        GROUP BY score_id \
        UNION ALL \
        SELECT score_id, max(practiced_at), NULL \
        FROM music.practice_sessions WHERE user_id = $1 AND score_id IS NOT NULL \
        GROUP BY score_id \
    ), named AS ( \
        SELECT last_at, best, \
               CASE WHEN pg_input_is_valid(score_id, 'uuid') THEN score_id::uuid END AS id, \
               CASE WHEN NOT pg_input_is_valid(score_id, 'uuid') AND length(score_id) <= 64 \
                    AND score_id ~ '^[a-z0-9]+(-[a-z0-9]+)*$' THEN score_id END AS slug \
        FROM runs \
    ), resolved AS ( \
        SELECT n.last_at, n.best, n.slug, c.id AS catalog_id, u.id AS own_id, \
               coalesce(c.instrument, u.instrument) AS instrument \
        FROM named n \
        LEFT JOIN music.user_scores u ON u.id = n.id AND u.owner_id = $1 \
        LEFT JOIN music.catalog_scores c ON c.id = coalesce(u.proposed_catalog_id, n.id) \
             AND c.moderation_status = 'accepted' \
    ) \
    SELECT catalog_id, max(own_id::text) AS own_id, slug, max(best) AS best, \
           (extract(epoch FROM max(last_at)) * 1000)::bigint AS last_ms \
    FROM resolved \
    WHERE (catalog_id IS NOT NULL OR own_id IS NOT NULL OR slug IS NOT NULL) \
      AND ($2 OR instrument IS DISTINCT FROM 'percussion') \
    GROUP BY catalog_id, CASE WHEN catalog_id IS NULL THEN own_id END, slug \
    ORDER BY last_ms DESC LIMIT $3";

/// Postgres implementation over the `music_svc` pool (search_path = `music`).
pub struct PgPlayRepo {
    pool: PgPool,
}

impl PgPlayRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl PlayRepo for PgPlayRepo {
    async fn record(&self, s: &PlaySession) -> Result<()> {
        let id = parse_uuid(&s.session_id, "session id")?;
        let user_id = parse_uuid(&s.user_id, "user id")?;
        let played_at = chrono::DateTime::from_timestamp_millis(s.played_at_ms)
            .ok_or_else(|| AppError::InvalidArgument("invalid played_at".into()))?;
        // Empty detail ⇒ SQL NULL (no heavy tier to store/prune).
        let detail: Option<&str> = if s.session_result_json.is_empty() {
            None
        } else {
            Some(&s.session_result_json)
        };
        sqlx::query(
            "INSERT INTO music.play_sessions \
             (id, user_id, score_id, played_at, tz_offset_minutes, overall_sync_pct, session_result) \
             VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb) \
             ON CONFLICT (id) DO NOTHING",
        )
        .bind(id)
        .bind(user_id)
        .bind(&s.score_id)
        .bind(played_at)
        .bind(s.tz_offset_minutes)
        .bind(s.overall_sync_pct)
        .bind(detail)
        .execute(&self.pool)
        .await
        .map_err(internal)?;
        Ok(())
    }

    async fn session_points(&self, user_id: &str) -> Result<Vec<SessionPoint>> {
        let uid = parse_uuid(user_id, "user id")?;
        let rows = sqlx::query(
            "SELECT (extract(epoch FROM played_at) * 1000)::bigint AS played_at_ms, \
             tz_offset_minutes, overall_sync_pct \
             FROM music.play_sessions WHERE user_id = $1 ORDER BY played_at",
        )
        .bind(uid)
        .fetch_all(&self.pool)
        .await
        .map_err(internal)?;
        Ok(rows
            .into_iter()
            .map(|r| SessionPoint {
                played_at_ms: r.get::<i64, _>("played_at_ms"),
                tz_offset_minutes: r.get("tz_offset_minutes"),
                overall_sync_pct: r.get("overall_sync_pct"),
            })
            .collect())
    }

    async fn record_practice(&self, s: &PracticeSession) -> Result<()> {
        let id = parse_uuid(&s.session_id, "session id")?;
        let user_id = parse_uuid(&s.user_id, "user id")?;
        let practiced_at = chrono::DateTime::from_timestamp_millis(s.practiced_at_ms)
            .ok_or_else(|| AppError::InvalidArgument("invalid practiced_at".into()))?;
        sqlx::query(
            "INSERT INTO music.practice_sessions \
             (id, user_id, score_id, practiced_at, tz_offset_minutes) \
             VALUES ($1, $2, $3, $4, $5) \
             ON CONFLICT (id) DO NOTHING",
        )
        .bind(id)
        .bind(user_id)
        .bind(&s.score_id)
        .bind(practiced_at)
        .bind(s.tz_offset_minutes)
        .execute(&self.pool)
        .await
        .map_err(internal)?;
        Ok(())
    }

    async fn practice_points(&self, user_id: &str) -> Result<Vec<PracticePoint>> {
        let uid = parse_uuid(user_id, "user id")?;
        let rows = sqlx::query(
            "SELECT (extract(epoch FROM practiced_at) * 1000)::bigint AS practiced_at_ms, \
             tz_offset_minutes \
             FROM music.practice_sessions WHERE user_id = $1 ORDER BY practiced_at",
        )
        .bind(uid)
        .fetch_all(&self.pool)
        .await
        .map_err(internal)?;
        Ok(rows
            .into_iter()
            .map(|r| PracticePoint {
                practiced_at_ms: r.get::<i64, _>("practiced_at_ms"),
                tz_offset_minutes: r.get("tz_offset_minutes"),
            })
            .collect())
    }

    async fn played_pieces(
        &self,
        user_id: &str,
        eligible_for_percussion: bool,
        limit: i64,
    ) -> Result<Vec<PlayedPieceRef>> {
        let uid = parse_uuid(user_id, "user id")?;
        let rows = sqlx::query(PLAYED_PIECES)
            .bind(uid)
            .bind(eligible_for_percussion)
            .bind(limit)
            .fetch_all(&self.pool)
            .await
            .map_err(internal)?;
        Ok(rows
            .into_iter()
            .map(|r| PlayedPieceRef {
                catalog_id: r
                    .get::<Option<uuid::Uuid>, _>("catalog_id")
                    .map(|id| id.to_string()),
                own_score_id: r.get("own_id"),
                included_id: r.get("slug"),
                last_played_at_ms: r.get("last_ms"),
                best_sync_pct: r.get("best"),
            })
            .collect())
    }
}
