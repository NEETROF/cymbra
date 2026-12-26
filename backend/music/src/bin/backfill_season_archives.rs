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

//! `backfill-season-archives` — give the seasons already closed their piano and
//! drum archives (change: split-music-season-leaderboards).
//!
//! Rebuilds them from the season results, which are never deleted. Consent to be
//! listed is copied from the common archive, never read from today's profiles, and
//! the common archive itself is not touched. Idempotent: a second run writes nothing.
//!
//! Usage (dry run by default — prints what WOULD be written, writes nothing):
//!     cargo run -p cymbra-music --bin backfill-season-archives
//!     cargo run -p cymbra-music --bin backfill-season-archives -- --apply

use anyhow::Result;
use cymbra_music::{GlobalConfig, PgGlobalLeaderboardRepo, complete_closed_seasons};
use cymbra_platform::config::Config;

fn parse_apply() -> Result<bool> {
    let mut apply = false;
    for arg in std::env::args().skip(1) {
        match arg.as_str() {
            "--apply" => apply = true,
            "-h" | "--help" => {
                println!(
                    "backfill-season-archives [--apply]\n\
                     \n  Dry run by default (no writes). --apply writes the missing archives."
                );
                std::process::exit(0);
            }
            other => anyhow::bail!("unknown argument: {other} (try --help)"),
        }
    }
    Ok(apply)
}

#[tokio::main]
async fn main() -> Result<()> {
    cymbra_music::ops::init();
    let apply = parse_apply()?;
    let cfg = Config::from_env()?;
    let pool = cymbra_music::ops::music_pool(&cfg, "the season archive pass", 2).await?;
    let repo = PgGlobalLeaderboardRepo::new(pool);

    if !apply {
        tracing::warn!("DRY RUN — no writes. Re-run with --apply to persist changes.");
    }
    let reports = complete_closed_seasons(&repo, &GlobalConfig::default(), apply).await?;
    for r in &reports {
        println!(
            "{} {} {} {} — {}: {}, already archived: {}, without a recorded consent (kept unlisted): {}",
            if apply { "APPLIED" } else { "DRY RUN" },
            r.season_id,
            r.mode.as_str(),
            r.instrument.as_str(),
            if apply { "written" } else { "would write" },
            r.written,
            r.already_archived,
            r.without_consent,
        );
    }
    if reports.is_empty() {
        println!("no closed season to complete");
    }
    Ok(())
}
