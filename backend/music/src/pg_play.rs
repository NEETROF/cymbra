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
use sqlx::{PgConnection, PgPool, Row};

use crate::piece_runs::{
    PartBest, PieceProgress, PieceRun, PlaceChange, PlaceState, PlayedWay, RunTry, TRIES_KEPT,
};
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
/// oldest ones are titles, which no branch keeps. A piece in progress that was only
/// chosen counts as well. `score_ids` are all the names the runs give to the piece.
const PLAYED_PIECES: &str = "\
    WITH runs AS ( \
        SELECT score_id, max(played_at) AS last_at, NULL::real AS best \
        FROM music.play_sessions WHERE user_id = $1 AND score_id IS NOT NULL \
        GROUP BY score_id \
        UNION ALL \
        SELECT score_id, max(practiced_at), NULL \
        FROM music.practice_sessions WHERE user_id = $1 AND score_id IS NOT NULL \
        GROUP BY score_id \
        UNION ALL \
        SELECT score_id, max(played_at), max(score) FILTER (WHERE way = 'whole') \
        FROM music.piece_runs WHERE user_id = $1 GROUP BY score_id \
        UNION ALL \
        SELECT score_id, coalesce(started_at, changed_at), NULL \
        FROM music.practice_places WHERE user_id = $1 AND (held OR started_at IS NOT NULL) \
    ), named AS ( \
        SELECT score_id, last_at, best, \
               CASE WHEN pg_input_is_valid(score_id, 'uuid') THEN score_id::uuid END AS id, \
               CASE WHEN NOT pg_input_is_valid(score_id, 'uuid') AND length(score_id) <= 64 \
                    AND score_id ~ '^[a-z0-9]+(-[a-z0-9]+)*$' THEN score_id END AS slug \
        FROM runs \
    ), resolved AS ( \
        SELECT n.score_id, n.last_at, n.best, n.slug, c.id AS catalog_id, u.id AS own_id, \
               coalesce(c.instrument, u.instrument) AS instrument \
        FROM named n \
        LEFT JOIN music.user_scores u ON u.id = n.id AND u.owner_id = $1 \
        LEFT JOIN music.catalog_scores c ON c.id = coalesce(u.proposed_catalog_id, n.id) \
             AND c.moderation_status = 'accepted' \
    ) \
    SELECT catalog_id, max(own_id::text) AS own_id, slug, max(best) AS best, \
           array_agg(DISTINCT score_id) AS score_ids, \
           (extract(epoch FROM max(last_at)) * 1000)::bigint AS last_ms \
    FROM resolved \
    WHERE (catalog_id IS NOT NULL OR own_id IS NOT NULL OR slug IS NOT NULL) \
      AND ($2 OR instrument IS DISTINCT FROM 'percussion') \
    GROUP BY catalog_id, CASE WHEN catalog_id IS NULL THEN own_id END, slug \
    ORDER BY last_ms DESC LIMIT $3";

/// The runs worth showing of the pieces `$2`, each named by its `$3`: the last `$4`,
/// and the best of each way.
const PIECE_RUNS: &str = "\
    WITH ids AS (SELECT * FROM unnest($2::int4[], $3::text[]) AS t(piece, score_id)), \
    ranked AS ( \
        SELECT i.piece, r.session_id, r.played_at, r.score, r.way, r.muted, \
               row_number() OVER (PARTITION BY i.piece \
                   ORDER BY r.played_at DESC, r.session_id DESC) AS latest, \
               row_number() OVER (PARTITION BY i.piece, r.way \
                   ORDER BY r.score DESC, r.played_at DESC) AS best_of_way, \
               count(*) OVER (PARTITION BY i.piece) AS run_count, \
               bool_or(r.one_handed) OVER (PARTITION BY i.piece) AS one_handed, \
               max(r.score) FILTER (WHERE r.way = 'whole' AND r.at_speed AND r.without_wait) \
                   OVER (PARTITION BY i.piece) AS mastering \
        FROM ids i JOIN music.piece_runs r ON r.score_id = i.score_id AND r.user_id = $1 \
    ) \
    SELECT piece, session_id, (extract(epoch FROM played_at) * 1000)::bigint AS played_ms, \
           score, way, muted, latest, best_of_way, run_count, one_handed, mastering \
    FROM ranked WHERE latest <= $4 OR best_of_way = 1 \
    ORDER BY piece, latest DESC";

/// What was last said of the place of the pieces `$2`, each named by its `$3`.
const PLACES: &str = "\
    SELECT DISTINCT ON (i.piece) i.piece, p.held, \
           (extract(epoch FROM p.changed_at) * 1000)::bigint AS changed_ms, \
           (extract(epoch FROM p.started_at) * 1000)::bigint AS started_ms \
    FROM unnest($2::int4[], $3::text[]) AS i(piece, score_id) \
    JOIN music.practice_places p ON p.score_id = i.score_id AND p.user_id = $1 \
    ORDER BY i.piece, p.changed_at DESC";

fn date(ms: i64, what: &str) -> Result<chrono::DateTime<chrono::Utc>> {
    chrono::DateTime::from_timestamp_millis(ms)
        .ok_or_else(|| AppError::InvalidArgument(format!("invalid {what}")))
}

/// Store what a run counts for its piece, once per session.
async fn insert_run(
    conn: &mut PgConnection,
    session: uuid::Uuid,
    user: uuid::Uuid,
    score_id: &str,
    played_at: chrono::DateTime<chrono::Utc>,
    run: &PieceRun,
) -> Result<()> {
    sqlx::query(
        "INSERT INTO music.piece_runs (session_id, user_id, score_id, played_at, score, way, \
            muted, at_speed, without_wait, one_handed) \
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) \
         ON CONFLICT (session_id) DO NOTHING",
    )
    .bind(session)
    .bind(user)
    .bind(score_id)
    .bind(played_at)
    .bind(run.score)
    .bind(run.way.as_str())
    .bind(&run.muted)
    .bind(run.at_speed)
    .bind(run.without_wait)
    .bind(run.one_handed)
    .execute(conn)
    .await
    .map_err(internal)?;
    Ok(())
}

/// Postgres implementation over the `music_svc` pool (search_path = `music`).
pub struct PgPlayRepo {
    pool: PgPool,
}

impl PgPlayRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }

    /// What the runs tell of each piece, `names` being the ids of each.
    async fn progress(
        &self,
        user: uuid::Uuid,
        names: &[Vec<String>],
    ) -> Result<Vec<PieceProgress>> {
        let mut progress = vec![PieceProgress::default(); names.len()];
        let (pieces, ids): (Vec<i32>, Vec<&str>) = names
            .iter()
            .enumerate()
            .flat_map(|(i, ids)| ids.iter().map(move |id| (i as i32, id.as_str())))
            .unzip();
        let runs = sqlx::query(PIECE_RUNS)
            .bind(user)
            .bind(&pieces)
            .bind(&ids)
            .bind(TRIES_KEPT)
            .fetch_all(&self.pool)
            .await
            .map_err(internal)?;
        for r in runs {
            let piece = &mut progress[r.get::<i32, _>("piece") as usize];
            piece.best_mastering_pct = r.get("mastering");
            piece.one_handed = r.get("one_handed");
            piece.run_count = r.get("run_count");
            let way = PlayedWay::from_stored(r.get("way"));
            if way != PlayedWay::Whole && r.get::<i64, _>("best_of_way") == 1 {
                piece.part_bests.push(PartBest {
                    way,
                    score: r.get("score"),
                    muted: r.get("muted"),
                });
            }
            if r.get::<i64, _>("latest") <= TRIES_KEPT {
                piece.tries.push(RunTry {
                    session_id: r.get::<uuid::Uuid, _>("session_id").to_string(),
                    played_at_ms: r.get("played_ms"),
                    score: r.get("score"),
                    way,
                    muted: r.get("muted"),
                });
            }
        }
        let places = sqlx::query(PLACES)
            .bind(user)
            .bind(&pieces)
            .bind(&ids)
            .fetch_all(&self.pool)
            .await
            .map_err(internal)?;
        for r in places {
            progress[r.get::<i32, _>("piece") as usize].place = Some(PlaceState {
                held: r.get("held"),
                changed_at_ms: r.get("changed_ms"),
                started_at_ms: r.get("started_ms"),
            });
        }
        Ok(progress)
    }
}

#[async_trait]
impl PlayRepo for PgPlayRepo {
    async fn record(&self, s: &PlaySession, run: &PieceRun) -> Result<()> {
        let id = parse_uuid(&s.session_id, "session id")?;
        let user_id = parse_uuid(&s.user_id, "user id")?;
        let played_at = date(s.played_at_ms, "played_at")?;
        // Empty detail ⇒ SQL NULL (no heavy tier to store/prune).
        let detail: Option<&str> = if s.session_result_json.is_empty() {
            None
        } else {
            Some(&s.session_result_json)
        };
        let mut tx = self.pool.begin().await.map_err(internal)?;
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
        .execute(&mut *tx)
        .await
        .map_err(internal)?;
        if let Some(score_id) = &s.score_id {
            insert_run(&mut tx, id, user_id, score_id, played_at, run).await?;
        }
        tx.commit().await.map_err(internal)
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
        let practiced_at = date(s.practiced_at_ms, "practiced_at")?;
        let mut tx = self.pool.begin().await.map_err(internal)?;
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
        .execute(&mut *tx)
        .await
        .map_err(internal)?;
        if let (Some(score_id), Some(run)) = (&s.score_id, &s.run) {
            insert_run(&mut tx, id, user_id, score_id, practiced_at, run).await?;
        }
        tx.commit().await.map_err(internal)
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
        let names: Vec<Vec<String>> = rows.iter().map(|r| r.get("score_ids")).collect();
        let progress = self.progress(uid, &names).await?;
        Ok(rows
            .into_iter()
            .zip(progress)
            .map(|(r, progress)| PlayedPieceRef {
                catalog_id: r
                    .get::<Option<uuid::Uuid>, _>("catalog_id")
                    .map(|id| id.to_string()),
                own_score_id: r.get("own_id"),
                included_id: r.get("slug"),
                last_played_at_ms: r.get("last_ms"),
                best_sync_pct: r.get("best"),
                progress,
            })
            .collect())
    }

    async fn set_places(&self, user_id: &str, changes: &[PlaceChange]) -> Result<()> {
        let uid = parse_uuid(user_id, "user id")?;
        let mut ids = Vec::new();
        let mut held = Vec::new();
        let mut changed = Vec::new();
        let mut started = Vec::new();
        for c in changes {
            ids.push(c.score_id.as_str());
            held.push(c.state.held);
            changed.push(date(c.state.changed_at_ms, "date of a place")?);
            started.push(
                c.state
                    .started_at_ms
                    .map(|at| date(at, "date of a place"))
                    .transpose()?,
            );
        }
        sqlx::query(
            "INSERT INTO music.practice_places (user_id, score_id, held, changed_at, started_at) \
             SELECT DISTINCT ON (score_id) $1, score_id, held, changed_at, started_at \
             FROM unnest($2::text[], $3::bool[], $4::timestamptz[], $5::timestamptz[]) \
                 AS t(score_id, held, changed_at, started_at) \
             ORDER BY score_id, changed_at DESC \
             ON CONFLICT (user_id, score_id) DO UPDATE SET \
                 held = excluded.held, changed_at = excluded.changed_at, \
                 started_at = coalesce(excluded.started_at, music.practice_places.started_at) \
             WHERE excluded.changed_at > music.practice_places.changed_at",
        )
        .bind(uid)
        .bind(&ids)
        .bind(&held)
        .bind(&changed)
        .bind(&started)
        .execute(&self.pool)
        .await
        .map_err(internal)?;
        Ok(())
    }
}
