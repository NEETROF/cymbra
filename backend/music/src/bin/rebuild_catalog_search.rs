//! `rebuild-catalog-search`: realign the catalogue's search text with its names
//! (change: localize-music-catalog-names). See `cymbra_music::search_rebuild`.
//!
//! Dry run by default:
//!     rebuild-catalog-search [--apply] [--page-size <n>]

use anyhow::{Context, Result};
use cymbra_music::{PgSearchRebuildRepo, run_search_rebuild};
use cymbra_platform::config::Config;

#[tokio::main]
async fn main() -> Result<()> {
    cymbra_music::ops::init();

    let mut apply = false;
    let mut page_size = 1000i64;
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--apply" => apply = true,
            "--page-size" => {
                page_size = args
                    .next()
                    .context("--page-size needs a value")?
                    .parse()
                    .context("--page-size must be an integer")?;
            }
            "-h" | "--help" => {
                println!("rebuild-catalog-search [--apply] [--page-size <n>] (dry run by default)");
                return Ok(());
            }
            other => anyhow::bail!("unknown argument: {other} (try --help)"),
        }
    }

    let cfg = Config::from_env()?;
    let pool = cymbra_music::ops::music_pool(&cfg, "the search rebuild", 4).await?;
    let report = run_search_rebuild(&PgSearchRebuildRepo::new(pool), apply, page_size).await?;
    println!(
        "{}: scanned {}, {} {} (titles made searchable: {}), unchanged {}, errors {}",
        if apply { "APPLIED" } else { "DRY RUN" },
        report.scanned,
        if apply { "rebuilt" } else { "would rebuild" },
        report.updated,
        report.repaired_titles,
        report.unchanged,
        report.errors,
    );
    Ok(())
}
