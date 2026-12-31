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

//! End-of-session play stats: the `play_sessions` data-access port (change:
//! add-play-activity-profile). gRPC-facing, so it returns the platform
//! [`Result`]/`AppError`. Ingestion is **idempotent by the client session id**
//! (a resent id is a no-op) so the client can retry-until-acked with no double
//! count; reads are **owner-scoped** at the data layer (the visibility gate lives
//! in [`crate::play_module`]).

use std::sync::Mutex;

use async_trait::async_trait;
use chrono::NaiveDate;
use cymbra_platform::Result;

use crate::piece_runs::{PieceProgress, PieceRun, PlaceChange};

/// One completed play session, as ingested. `session_id` is the client-generated
/// UUID v7 (the idempotency key); `session_result_json` is the full immutable
/// session-result record, stored as-is for future replay/leaderboards.
#[derive(Debug, Clone, PartialEq)]
pub struct PlaySession {
    pub session_id: String,
    pub user_id: String,
    pub score_id: Option<String>,
    /// When the session ended (unix epoch ms, client wall clock).
    pub played_at_ms: i64,
    /// Client UTC offset at `played_at_ms`, for local-day bucketing.
    pub tz_offset_minutes: i32,
    /// The success score 0..100 (summary tier; kept long-term).
    pub overall_sync_pct: f32,
    /// Full immutable record as JSON (heavy tier; pruned after retention). Empty
    /// string ⇒ stored as SQL NULL.
    pub session_result_json: String,
}

/// One completed **practice** session (a selective/measure-range run), as
/// ingested (change: add-measure-range-practice, D4). Deliberately carries no
/// score: it counts as activity, never as a scored session. `session_id` is the
/// client-generated UUID v7 (the idempotency key).
#[derive(Debug, Clone, PartialEq)]
pub struct PracticeSession {
    pub session_id: String,
    pub user_id: String,
    pub score_id: Option<String>,
    /// When the practice session ended (unix epoch ms, client wall clock).
    pub practiced_at_ms: i64,
    /// Client UTC offset at `practiced_at_ms`, for local-day bucketing.
    pub tz_offset_minutes: i32,
    /// What it counts for its piece when it was a run with part of the kit muted.
    pub run: Option<PieceRun>,
}

/// The minimal per-session data the heatmap aggregation needs (summary tier).
#[derive(Debug, Clone, PartialEq)]
pub struct SessionPoint {
    pub played_at_ms: i64,
    pub tz_offset_minutes: i32,
    pub overall_sync_pct: f32,
}

/// The minimal per-practice data the heatmap aggregation needs. No sync % —
/// practice drives a day's *count*, never its success colour.
#[derive(Debug, Clone, PartialEq)]
pub struct PracticePoint {
    pub practiced_at_ms: i64,
    pub tz_offset_minutes: i32,
}

/// One local day of activity (a heatmap cell): scored-play count + average
/// overall sync %, plus the day's practice count (scoreless, so it never enters
/// `avg_sync_pct`).
#[derive(Debug, Clone, PartialEq)]
pub struct DayActivity {
    pub day: NaiveDate,
    pub count: u32,
    pub avg_sync_pct: f32,
    pub practice_count: u32,
}

/// A user's per-day activity plus their songs-played and practice totals.
#[derive(Debug, Clone, PartialEq)]
pub struct PlayActivity {
    pub days: Vec<DayActivity>,
    pub total_sessions: u32,
    pub total_practices: u32,
}

/// A piece a player has played and can still open (change: add-music-played-pieces).
/// Both `catalog_id` and `own_score_id` are set when their upload was accepted into
/// the catalogue; `included_id` is the id of a piece shipped in the app.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct PlayedPieceRef {
    pub catalog_id: Option<String>,
    pub own_score_id: Option<String>,
    pub included_id: Option<String>,
    pub last_played_at_ms: i64,
    /// Best percentage of the runs not known to be partial.
    pub best_sync_pct: Option<f32>,
    pub progress: PieceProgress,
}

/// Storage surface for play sessions.
#[cfg_attr(test, mockall::automock)]
#[async_trait]
pub trait PlayRepo: Send + Sync {
    /// Persist a session, **idempotently** by `session_id` (`ON CONFLICT DO
    /// NOTHING`): a resent id is a no-op success, never a double-count. `run` is what
    /// it counts for its piece.
    async fn record(&self, session: &PlaySession, run: &PieceRun) -> Result<()>;

    /// A user's session points (summary tier), for on-demand aggregation.
    async fn session_points(&self, user_id: &str) -> Result<Vec<SessionPoint>>;

    /// Persist a **practice** session, idempotently by `session_id`. Stored apart
    /// from the scored sessions so practice can never be read as a play.
    async fn record_practice(&self, session: &PracticeSession) -> Result<()>;

    /// A user's practice points, for the per-day practice count.
    async fn practice_points(&self, user_id: &str) -> Result<Vec<PracticePoint>>;

    /// The last `limit` pieces a user has played, latest first, among those they can
    /// open now. Percussion pieces only when `eligible_for_percussion`.
    async fn played_pieces(
        &self,
        user_id: &str,
        eligible_for_percussion: bool,
        limit: i64,
    ) -> Result<Vec<PlayedPieceRef>>;

    /// Store the places taken and left, the latest change of each piece winning.
    async fn set_places(&self, user_id: &str, changes: &[PlaceChange]) -> Result<()>;
}

// --- In-memory fake (tests) -------------------------------------------------

/// In-memory [`PlayRepo`] for unit tests (no Postgres). Idempotent by session id.
#[derive(Default)]
pub struct FakePlayRepo {
    sessions: Mutex<Vec<PlaySession>>,
    practices: Mutex<Vec<PracticeSession>>,
}

#[async_trait]
impl PlayRepo for FakePlayRepo {
    async fn record(&self, session: &PlaySession, _: &PieceRun) -> Result<()> {
        let mut s = self.sessions.lock().unwrap();
        // Idempotent by session id: a resent id is dropped (mirrors ON CONFLICT).
        if s.iter().any(|e| e.session_id == session.session_id) {
            return Ok(());
        }
        s.push(session.clone());
        Ok(())
    }

    async fn session_points(&self, user_id: &str) -> Result<Vec<SessionPoint>> {
        let s = self.sessions.lock().unwrap();
        Ok(s.iter()
            .filter(|e| e.user_id == user_id)
            .map(|e| SessionPoint {
                played_at_ms: e.played_at_ms,
                tz_offset_minutes: e.tz_offset_minutes,
                overall_sync_pct: e.overall_sync_pct,
            })
            .collect())
    }

    async fn record_practice(&self, session: &PracticeSession) -> Result<()> {
        let mut p = self.practices.lock().unwrap();
        if p.iter().any(|e| e.session_id == session.session_id) {
            return Ok(());
        }
        p.push(session.clone());
        Ok(())
    }

    async fn practice_points(&self, user_id: &str) -> Result<Vec<PracticePoint>> {
        let p = self.practices.lock().unwrap();
        Ok(p.iter()
            .filter(|e| e.user_id == user_id)
            .map(|e| PracticePoint {
                practiced_at_ms: e.practiced_at_ms,
                tz_offset_minutes: e.tz_offset_minutes,
            })
            .collect())
    }

    /// Which pieces can be opened is known by the database alone: none here.
    async fn played_pieces(&self, _: &str, _: bool, _: i64) -> Result<Vec<PlayedPieceRef>> {
        Ok(Vec::new())
    }

    async fn set_places(&self, _: &str, _: &[PlaceChange]) -> Result<()> {
        Ok(())
    }
}

impl FakePlayRepo {
    /// Test helper: number of stored sessions for a user (to assert no double count).
    pub fn count_for(&self, user_id: &str) -> usize {
        self.sessions
            .lock()
            .unwrap()
            .iter()
            .filter(|e| e.user_id == user_id)
            .count()
    }

    /// Test helper: number of stored **practice** sessions for a user.
    pub fn practice_count_for(&self, user_id: &str) -> usize {
        self.practices
            .lock()
            .unwrap()
            .iter()
            .filter(|e| e.user_id == user_id)
            .count()
    }
}
