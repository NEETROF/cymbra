//! `import-catalog-names`: fill missing translated names from a reviewed CSV
//! (change: localize-music-catalog-names). See `cymbra_music::names_import`.
//!
//! Dry run by default:
//!     import-catalog-names --file <csv> [--apply]

use anyhow::{Context, Result};
use cymbra_music::{PgNameImportRepo, parse_name_list, run_name_import};
use cymbra_platform::config::Config;

#[tokio::main]
async fn main() -> Result<()> {
    cymbra_music::ops::init();

    let mut apply = false;
    let mut file = None;
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--apply" => apply = true,
            "--file" => file = Some(args.next().context("--file needs a value")?),
            "-h" | "--help" => {
                println!("import-catalog-names --file <csv> [--apply] (dry run by default)");
                return Ok(());
            }
            other => anyhow::bail!("unknown argument: {other} (try --help)"),
        }
    }
    let file = file.context("--file is required (try --help)")?;
    let text = tokio::fs::read_to_string(&file)
        .await
        .with_context(|| format!("reading {file}"))?;
    let rows = parse_name_list(&text)?;

    let cfg = Config::from_env()?;
    let pool = cymbra_music::ops::music_pool(&cfg, "the name import", 2).await?;
    let report = run_name_import(&PgNameImportRepo::new(pool), &rows, apply).await?;
    for missing in &report.unmatched {
        println!("not in the catalogue: {missing}");
    }
    println!(
        "{}: {} lines, {} {} scores ({} names), already complete {}, not in the catalogue {}, errors {}",
        if apply { "APPLIED" } else { "DRY RUN" },
        report.rows,
        if apply { "filled" } else { "would fill" },
        report.filled,
        report.names,
        report.skipped,
        report.unmatched.len(),
        report.errors,
    );
    Ok(())
}
