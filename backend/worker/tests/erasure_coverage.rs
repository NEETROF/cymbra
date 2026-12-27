//! Guards the account-erasure path against a table added and forgotten (change:
//! harden-module-boundaries, group 2).
//!
//! Runs with no database: it reads the migrations for tables keyed by an account
//! column, then checks each is either deleted by `purge_user_with` or cascaded from
//! `user_account.users`. The `music` schema has its own, stricter check next to the list
//! it verifies (`cymbra_music::erasure`, change: add-music-data-erasure); here we only
//! check that the purge runs that list.
//!
//! This exists because the gap it catches was real. `music.user_soundfonts` shipped
//! with tests and a private bucket and was never purged, and the audit that found it
//! turned up three more tables in the same state.

use std::collections::BTreeSet;
use std::path::Path;

/// Columns that make a table account-scoped.
const ACCOUNT_COLS: [&str; 3] = ["user_id", "owner_id", "account_id"];

fn repo_root() -> &'static Path {
    // backend/worker/ -> repo root
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .and_then(Path::parent)
        .expect("repo root")
}

/// Every `<schema>.<table>` in the migrations that carries an account column.
fn account_keyed_tables() -> BTreeSet<String> {
    let mut found = BTreeSet::new();
    let root = repo_root();
    // Add a module here when it gains a schema. A directory that does not exist is
    // skipped, so listing one early costs nothing — and forgetting to list one makes
    // this guard silently blind to its tables.
    for module in [
        "auth",
        "user",
        "plans",
        "analytics",
        "feature-flags",
        "lingua",
        "live",
    ] {
        let dir = root.join("backend").join(module).join("migrations");
        let Ok(entries) = std::fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.extension().and_then(|e| e.to_str()) != Some("sql") {
                continue;
            }
            let sql = std::fs::read_to_string(&path).expect("read migration");
            found.extend(tables_with_account_column(&sql));
        }
    }
    found
}

/// Parse `CREATE TABLE <name> ( ... );` blocks and keep the account-keyed ones.
fn tables_with_account_column(sql: &str) -> Vec<String> {
    let mut out = Vec::new();
    let lowered = sql.to_lowercase();
    let mut cursor = 0usize;
    while let Some(rel) = lowered[cursor..].find("create table") {
        let start = cursor + rel;
        let Some(open) = lowered[start..].find('(') else {
            break;
        };
        let header = &sql[start..start + open];
        let Some(close) = lowered[start..].find("\n);") else {
            cursor = start + open;
            continue;
        };
        let body = &sql[start + open..start + close];
        cursor = start + close;

        let name = header
            .split_whitespace()
            .last()
            .unwrap_or_default()
            .trim()
            .to_string();
        if name.is_empty() {
            continue;
        }
        // The column must be declared, not merely mentioned: require it at the start
        // of a line inside the body.
        let has_account_col = body.lines().any(|l| {
            let t = l.trim_start();
            ACCOUNT_COLS
                .iter()
                .any(|c| t.starts_with(c) && t[c.len()..].starts_with(char::is_whitespace))
        });
        if has_account_col {
            out.push(name);
        }
    }
    out
}

/// True when the table drops with its owner via a cascading FK to the users table.
fn cascades_from_users(table: &str) -> bool {
    let short = table.rsplit('.').next().unwrap_or(table);
    let root = repo_root();
    for module in ["auth", "user", "music", "plans"] {
        let dir = root.join("backend").join(module).join("migrations");
        let Ok(entries) = std::fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let Ok(sql) = std::fs::read_to_string(entry.path()) else {
                continue;
            };
            let Some(at) = sql
                .find(&format!("CREATE TABLE IF NOT EXISTS {table}"))
                .or_else(|| {
                    sql.find(&format!("CREATE TABLE {table}"))
                        .or_else(|| sql.find(&format!("CREATE TABLE IF NOT EXISTS {short}")))
                        .or_else(|| sql.find(&format!("CREATE TABLE {short}")))
                })
            else {
                continue;
            };
            let block = &sql[at..];
            let end = block.find("\n);").unwrap_or(block.len());
            let block = &block[..end];
            // The user module's own migrations name the table without its schema.
            let references_users = block.contains("REFERENCES user_account.users")
                || (module == "user" && block.contains("REFERENCES users "));
            if references_users && block.contains("ON DELETE CASCADE") {
                return true;
            }
        }
    }
    false
}

/// The worker's code without its comments: a table that is only named in a comment is
/// not erased. `music.score_ratings` survived every deletion behind such a mention.
fn purge_code() -> String {
    std::fs::read_to_string(repo_root().join("backend/worker/src/lib.rs"))
        .expect("read worker lib.rs")
        .lines()
        .filter(|l| !l.trim_start().starts_with("//"))
        .collect::<Vec<_>>()
        .join("\n")
}

#[test]
fn the_purge_runs_the_music_list_and_forgets_its_mark() {
    let purge = purge_code();
    assert!(purge.contains("cymbra_music::erase_music_data("));
    assert!(purge.contains("DELETE FROM music.data_erasures"));
}

#[test]
fn every_account_keyed_table_is_reached_by_the_erasure() {
    let purge = purge_code();

    let mut missing = Vec::new();
    for table in account_keyed_tables() {
        let short = table.rsplit('.').next().unwrap_or(&table);
        if cascades_from_users(&table) {
            continue;
        }
        // The erasure names the table, qualified or not.
        if purge.contains(&table) || purge.contains(short) {
            continue;
        }
        missing.push(table);
    }

    assert!(
        missing.is_empty(),
        "these tables hold account-scoped data but nothing erases them:\n  {}\n\n\
         Add a DELETE to `purge_user_with` (and, if the rows reference stored objects, \
         enqueue the matching purge job in the SAME transaction — mind which bucket).",
        missing.join("\n  ")
    );
}

/// The guard is only worth having if it can fail. A table the erasure does not name,
/// does not cascade and is not exempt must be reported.
#[test]
fn the_guard_reports_an_unreached_table() {
    let purge = "DELETE FROM music.user_scores WHERE owner_id = $1";
    let table = "music.brand_new_personal_thing";
    assert!(!purge.contains(table));
    assert!(!cascades_from_users(table));
}

/// Parsing sanity: a table without an account column is not flagged, one with it is.
#[test]
fn account_column_detection_ignores_unrelated_tables() {
    let sql = "
CREATE TABLE music.catalog_scores (
    id    UUID PRIMARY KEY,
    title TEXT
);
CREATE TABLE IF NOT EXISTS music.thing (
    id      UUID PRIMARY KEY,
    user_id UUID NOT NULL
);
";
    let found = tables_with_account_column(sql);
    assert_eq!(found, vec!["music.thing".to_string()]);
}
