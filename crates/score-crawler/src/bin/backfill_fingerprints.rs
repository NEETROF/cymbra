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

//! `backfill-fingerprints` — recompute stored content fingerprints.
//!
//! The fingerprint used to hash every percussion note as a rest, so drum rows
//! ingested before the fix hold a value no crawl will compute again. This pass
//! reads each row's stored score back and rewrites `content_fingerprint`.
//!
//! Only that column is ever written. User proposals (which store their sha256
//! there) are never read. Pitched rows are unaffected by the fix, so the sweep
//! covers `instrument = 'percussion'` unless `--all-instruments` is given, which
//! also reaches the rare pitched score carrying a stray percussion note at the
//! cost of fetching the whole corpus. Idempotent and resumable.
//!
//! Usage (dry run by default — prints what WOULD change, writes nothing):
//!     cargo run -p score-crawler --bin backfill-fingerprints
//!     cargo run -p score-crawler --bin backfill-fingerprints -- --apply

use anyhow::{Context, Result};
use clap::Parser;
use cymbra_music::PgFingerprintBackfillRepo;
use cymbra_platform::config::Config;
use score_crawler::backfill::{run_fingerprint_backfill, score_object_store};
use score_crawler::cli::init_tracing;

#[derive(Parser, Debug)]
#[command(about = "Recompute catalog content fingerprints from the stored scores")]
struct Cli {
    /// Rows per keyset page.
    #[arg(long, default_value_t = 500)]
    page_size: i64,
    /// Sweep every catalog row, not just the percussion ones.
    #[arg(long)]
    all_instruments: bool,
    /// Actually write the fingerprints (default: dry run).
    #[arg(long)]
    apply: bool,
    /// Verbose (debug) logging.
    #[arg(short, long)]
    verbose: bool,
}

#[tokio::main]
async fn main() -> Result<()> {
    let cli = Cli::parse();
    let _ = dotenvy::from_filename("backend/.env").or_else(|_| dotenvy::dotenv());
    init_tracing(cli.verbose);

    let cfg = Config::from_env()?;
    let storage = score_object_store(&cfg)?;
    let db_url = cfg
        .music_database_url
        .as_deref()
        .context("CYMBRA_MUSIC_DATABASE_URL is required for the fingerprint recompute")?;
    let pool = cymbra_music::connect(db_url, 4)
        .await
        .context("connecting to the music database")?;

    let r = run_fingerprint_backfill(
        &PgFingerprintBackfillRepo::new(pool),
        storage.as_ref(),
        !cli.all_instruments,
        cli.apply,
        cli.page_size,
    )
    .await?;
    let (mode, verb) = if cli.apply {
        ("APPLIED", "rewritten")
    } else {
        ("DRY RUN, nothing written", "would rewrite")
    };
    println!(
        "fingerprint recompute ({mode}) — scanned: {}, {verb}: {}, unchanged: {}, \
         unreadable (left as is): {}, errors: {}",
        r.scanned, r.updated, r.unchanged, r.unreadable, r.errors,
    );
    Ok(())
}
