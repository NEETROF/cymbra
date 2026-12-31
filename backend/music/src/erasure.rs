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

//! What an erasure does to each Music table that names a user (change:
//! add-music-data-erasure). ONE list, read by the Music-only erasure and by the
//! account purge, so the two cannot drift apart. The SQL runs in
//! [`pg_data`](crate::pg_data); this module holds the decisions and the pure rules.

use std::sync::Arc;

use async_trait::async_trait;
use cymbra_jobs::registry::{PURGE_SCORE_OBJECT, PURGE_SOUNDFONT_OBJECT};
use cymbra_platform::Result;

/// How an erasure treats the rows that name the user.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Treatment {
    /// The rows are deleted.
    Delete,
    /// The rows are deleted and each stored file is queued for removal by this job. The
    /// job is stated per table because scores and sounds live in different stores: the
    /// wrong one would report success and leave the file behind.
    DeleteWithFiles(&'static str),
    /// The row stays, without the user.
    Unname,
    /// The row stays as it is, for this reason.
    Keep(&'static str),
}

/// One column of the `music` schema that names a user.
#[derive(Debug, Clone, Copy)]
pub struct UserColumn {
    pub table: &'static str,
    pub column: &'static str,
    pub treatment: Treatment,
}

const fn col(table: &'static str, column: &'static str, treatment: Treatment) -> UserColumn {
    UserColumn {
        table,
        column,
        treatment,
    }
}

const PUBLISHED: Treatment =
    Treatment::Keep("Published in the catalogue: stays online, attributed as before.");
const MODERATION: Treatment = Treatment::Keep(
    "Record of moderation work on public content, not the player's own use of Music.",
);
const TAKEDOWN: Treatment = Treatment::Keep(
    "Recognises a removed file by its fingerprint. Erasing it would let content removed \
     for a rights holder come back.",
);

/// Every column of the `music` schema that names a user, with what an erasure does to it.
/// A new one must be added here: a test reads the migrations and fails otherwise.
pub const USER_COLUMNS: &[UserColumn] = &[
    col(
        "music.user_scores",
        "owner_id",
        Treatment::DeleteWithFiles(PURGE_SCORE_OBJECT),
    ),
    col(
        "music.user_soundfonts",
        "user_id",
        Treatment::DeleteWithFiles(PURGE_SOUNDFONT_OBJECT),
    ),
    col("music.user_library", "owner_id", Treatment::Delete),
    // The items of a collection go with it (ON DELETE CASCADE).
    col(
        "music.user_score_collections",
        "owner_id",
        Treatment::Delete,
    ),
    col("music.play_sessions", "user_id", Treatment::Delete),
    col("music.practice_sessions", "user_id", Treatment::Delete),
    col("music.practice_streaks", "user_id", Treatment::Delete),
    col("music.course_progress", "user_id", Treatment::Delete),
    col("music.leaderboard_bests", "user_id", Treatment::Delete),
    col("music.global_season_bests", "user_id", Treatment::Delete),
    // Past seasons are not exempt: an erased player leaves no trace on them either.
    col(
        "music.global_season_snapshots",
        "user_id",
        Treatment::Delete,
    ),
    // Points, then redeemed rewards and earned badges.
    col("music.curation_points", "user_id", Treatment::Delete),
    col("music.curation_grants", "user_id", Treatment::Delete),
    col("music.score_engagements", "user_id", Treatment::Delete),
    col("music.score_ratings", "user_id", Treatment::Delete),
    col("music.catalog_day_access", "user_id", Treatment::Delete),
    // Without the secret, encrypted scores left on an old device cannot be read.
    col("music.offline_cache_secrets", "user_id", Treatment::Delete),
    col("music.piece_runs", "user_id", Treatment::Delete),
    col("music.practice_places", "user_id", Treatment::Delete),
    col("music.daily_activities", "user_id", Treatment::Delete),
    col("music.daily_goals", "user_id", Treatment::Delete),
    col("music.path_placements", "user_id", Treatment::Delete),
    // The moderators still need the report, not who made it.
    col("music.content_reports", "reporter_id", Treatment::Unname),
    col("music.content_reports", "reviewed_by", MODERATION),
    col("music.catalog_scores", "proposed_by", PUBLISHED),
    col("music.catalog_scores", "reviewed_by", MODERATION),
    col("music.catalog_scores", "edited_by", MODERATION),
    col("music.catalog_edits", "editor", MODERATION),
    col("music.catalog_score_log", "actor", MODERATION),
    col("music.soundfonts", "uploaded_by", PUBLISHED),
    col("music.soundfonts", "reviewed_by", MODERATION),
    col("music.user_score_takedowns", "owner_id", TAKEDOWN),
    col("music.user_score_takedowns", "admin_id", MODERATION),
    col(
        "music.data_erasures",
        "user_id",
        Treatment::Keep(
            "The mark itself: it stops an old device from sending erased data back. The \
             account deletion removes it, since no device can sign in any more.",
        ),
    ),
];

impl UserColumn {
    /// The statement that erases this column's rows for `$1`, `None` when they are kept.
    /// For [`Treatment::DeleteWithFiles`] it returns the file keys.
    pub fn erase_sql(&self) -> Option<String> {
        let (table, column) = (self.table, self.column);
        match self.treatment {
            Treatment::Delete => Some(format!("DELETE FROM {table} WHERE {column} = $1")),
            Treatment::DeleteWithFiles(_) => Some(format!(
                "DELETE FROM {table} WHERE {column} = $1 RETURNING object_key"
            )),
            Treatment::Unname => Some(format!(
                "UPDATE {table} SET {column} = NULL WHERE {column} = $1"
            )),
            Treatment::Keep(_) => None,
        }
    }
}

/// Whether something dated `at_ms` was made before the erasure, and must not be stored.
pub fn predates_erasure(at_ms: i64, erased_at: i64) -> bool {
    erased_at > 0 && at_ms <= erased_at
}

/// Whether a device that last saw the mark `known` has missed the erasure at `erased_at`.
/// Used for data that carries no date of its own.
pub fn missed_erasure(known: i64, erased_at: i64) -> bool {
    erased_at > 0 && known < erased_at
}

/// Storage port of the erasure.
#[cfg_attr(test, mockall::automock)]
#[async_trait]
pub trait MusicDataRepo: Send + Sync {
    /// Erase the user's Music data and record `now` as their mark, all or nothing.
    /// Returns the stored mark, which never moves back.
    async fn erase(&self, user: &str, now: i64) -> Result<i64>;
    /// The user's mark (server epoch millis), 0 when they never erased.
    async fn erased_at(&self, user: &str) -> Result<i64>;
}

/// Reads the mark where late data arrives (play ingest, course completions).
#[derive(Clone, Default)]
pub struct ErasureMarks(Option<Arc<dyn MusicDataRepo>>);

impl ErasureMarks {
    pub fn new(repo: Arc<dyn MusicDataRepo>) -> Self {
        Self(Some(repo))
    }

    /// The user's mark; 0 when they never erased, or where nothing is wired.
    pub async fn erased_at(&self, user: &str) -> Result<i64> {
        match &self.0 {
            Some(repo) => repo.erased_at(user).await,
            None => Ok(0),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeSet;

    /// UUID columns that name something other than a user.
    const NOT_A_USER: [&str; 7] = [
        "id",
        "session_id",
        "catalog_score_id",
        "catalog_id",
        "user_score_id",
        "collection_id",
        "proposed_catalog_id",
    ];

    /// Every `(table, column)` of one migration that can name a user: any UUID column not
    /// known to be something else, and any column named like a user whatever its type.
    fn user_columns(sql: &str) -> Vec<(String, String)> {
        let mut table = String::new();
        let mut found = Vec::new();
        for line in sql.lines() {
            let line = line.split("--").next().unwrap_or_default().to_lowercase();
            let mut words: Vec<&str> = line
                .split(|c: char| c.is_whitespace() || c == '(' || c == ',')
                .filter(|w| !w.is_empty() && !["if", "not", "exists", "only"].contains(w))
                .collect();
            if matches!(words.as_slice(), ["create" | "alter", "table", ..]) {
                table = words.get(2).unwrap_or(&"").trim_matches(';').to_string();
                words.drain(..3.min(words.len()));
            }
            if words.first() == Some(&"add") {
                words.remove(0);
                if words.first() == Some(&"column") {
                    words.remove(0);
                }
            }
            let [name, kind, ..] = words.as_slice() else {
                continue;
            };
            let is_type = ["uuid", "text", "varchar", "bigint"].contains(&kind.trim_matches(';'));
            let user_name = ["user_id", "owner_id", "account_id", "_by"]
                .iter()
                .any(|end| name.ends_with(end));
            let uuid = kind.trim_matches(';') == "uuid";
            if is_type && !NOT_A_USER.contains(name) && (uuid || user_name) {
                found.push((table.clone(), name.to_string()));
            }
        }
        found
    }

    fn migrated() -> BTreeSet<(String, String)> {
        let dir = concat!(env!("CARGO_MANIFEST_DIR"), "/migrations");
        std::fs::read_dir(dir)
            .expect("migrations")
            .flat_map(|f| {
                user_columns(&std::fs::read_to_string(f.unwrap().path()).expect("migration"))
            })
            .collect()
    }

    fn listed() -> BTreeSet<(String, String)> {
        USER_COLUMNS
            .iter()
            .map(|c| (c.table.to_string(), c.column.to_string()))
            .collect()
    }

    #[test]
    fn every_music_column_that_names_a_user_has_a_treatment() {
        let (migrated, listed) = (migrated(), listed());
        let forgotten: Vec<_> = migrated.difference(&listed).collect();
        assert!(
            forgotten.is_empty(),
            "these columns name a user and no erasure decision was made: {forgotten:?}. \
             Add them to USER_COLUMNS: erased, or kept with a reason."
        );
        let unknown: Vec<_> = listed.difference(&migrated).collect();
        assert!(
            unknown.is_empty(),
            "listed but not in the migrations: {unknown:?}"
        );
        assert_eq!(USER_COLUMNS.len(), listed.len(), "a column is listed twice");
    }

    #[test]
    fn the_check_sees_a_forgotten_table_and_a_forgotten_column() {
        let sql = "
CREATE TABLE IF NOT EXISTS music.new_thing (
    id        UUID PRIMARY KEY,
    player    UUID NOT NULL, -- owner
    title     TEXT
);
ALTER TABLE music.courses
    ADD COLUMN IF NOT EXISTS starts INT,
    ADD COLUMN IF NOT EXISTS written_by TEXT;
ALTER TABLE music.courses ADD COLUMN reader UUID;
";
        let found = user_columns(sql);
        let expected = [
            ("music.new_thing", "player"),
            ("music.courses", "written_by"),
            ("music.courses", "reader"),
        ]
        .map(|(t, c)| (t.to_string(), c.to_string()));
        assert_eq!(found, expected);
        assert!(found.iter().all(|c| !listed().contains(c)));
    }

    #[test]
    fn every_table_with_stored_files_removes_them() {
        let dir = concat!(env!("CARGO_MANIFEST_DIR"), "/migrations");
        for c in USER_COLUMNS {
            let Treatment::Delete = c.treatment else {
                continue;
            };
            for f in std::fs::read_dir(dir).unwrap() {
                let sql = std::fs::read_to_string(f.unwrap().path()).unwrap();
                let Some(at) = sql.find(&format!("EXISTS {} (", c.table)) else {
                    continue;
                };
                let end = sql[at..].find("\n);").unwrap_or(sql.len() - at);
                assert!(
                    !sql[at..at + end].contains("object_key"),
                    "{} holds stored files: use DeleteWithFiles",
                    c.table
                );
            }
        }
    }

    #[test]
    fn each_treatment_has_its_statement() {
        let sql = |t| col("music.t", "who", t).erase_sql();
        assert_eq!(
            sql(Treatment::Delete).unwrap(),
            "DELETE FROM music.t WHERE who = $1"
        );
        assert_eq!(
            sql(Treatment::DeleteWithFiles("job")).unwrap(),
            "DELETE FROM music.t WHERE who = $1 RETURNING object_key"
        );
        assert_eq!(
            sql(Treatment::Unname).unwrap(),
            "UPDATE music.t SET who = NULL WHERE who = $1"
        );
        assert_eq!(sql(Treatment::Keep("why")), None);
    }

    #[test]
    fn only_what_was_made_before_the_mark_is_ignored() {
        assert!(predates_erasure(999, 1_000));
        assert!(predates_erasure(1_000, 1_000));
        assert!(!predates_erasure(1_001, 1_000));
        assert!(!predates_erasure(-5, 0), "never erased");
    }

    #[test]
    fn a_device_misses_an_erasure_until_it_has_seen_the_mark() {
        assert!(missed_erasure(0, 1_000));
        assert!(!missed_erasure(1_000, 1_000));
        assert!(!missed_erasure(0, 0), "never erased");
    }

    #[tokio::test]
    async fn an_unwired_mark_reads_as_never_erased() {
        assert_eq!(ErasureMarks::default().erased_at("u1").await.unwrap(), 0);
        let mut repo = MockMusicDataRepo::new();
        repo.expect_erased_at().returning(|_| Ok(7));
        let marks = ErasureMarks::new(Arc::new(repo));
        assert_eq!(marks.erased_at("u1").await.unwrap(), 7);
    }
}
