//! Start-up shared by the one-off maintenance binaries.
//!
//! They run outside the server, so each has to load the environment, install a log
//! subscriber and open its own pool. That preamble was copied into all five, and the
//! move in group 5 turned it into flagged duplication — which is fair: it was always
//! duplicated, it was just spread across a directory nobody read end to end.

use anyhow::Context;
use cymbra_platform::config::Config;
use sqlx::PgPool;

use crate::{FacetBackfillRepo, ScoreTable, run_facet_backfill};

/// Load `backend/.env` (falling back to the ambient one) and install the log
/// subscriber, honouring `RUST_LOG` with an `info` default.
pub fn init() {
    let _ = dotenvy::from_filename("backend/.env").or_else(|_| dotenvy::dotenv());
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new("info")),
        )
        .init();
}

/// Open a small music pool. `purpose` completes "…is required for {purpose}", so a
/// missing URL still says which pass could not run. `max_conns` stays explicit: the
/// read-only passes deliberately take fewer than the writing ones.
pub async fn music_pool(cfg: &Config, purpose: &str, max_conns: u32) -> anyhow::Result<PgPool> {
    let db_url = cfg
        .music_database_url
        .as_deref()
        .with_context(|| format!("CYMBRA_MUSIC_DATABASE_URL is required for {purpose}"))?;
    crate::connect(db_url, max_conns)
        .await
        .context("connecting to the music database")
}

/// Command-line options of a facet refresh.
struct FacetOpts {
    apply: bool,
    page_size: i64,
}

fn facet_opts(command: &str) -> anyhow::Result<FacetOpts> {
    let mut opts = FacetOpts {
        apply: false,
        page_size: 500,
    };
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--apply" => opts.apply = true,
            "--page-size" => {
                opts.page_size = args
                    .next()
                    .context("--page-size needs a value")?
                    .parse()
                    .context("--page-size must be an integer")?;
            }
            "-h" | "--help" => {
                println!(
                    "{command} [--apply] [--page-size <n>]\n\
                     \n  Dry run by default (no writes). --apply persists the new values.\n\
                     \n  Covers BOTH music.catalog_scores and music.user_scores."
                );
                std::process::exit(0);
            }
            other => anyhow::bail!("unknown argument: {other} (try --help)"),
        }
    }
    Ok(opts)
}

/// The whole of a facet refresh command: read the options, then recompute the
/// facet of every catalog and user score from its stored file.
pub async fn facet_command<T, R>(
    command: &str,
    repo: fn(PgPool) -> R,
    derive: fn(&cymbra_musicxml_core::ScoreDocument) -> Option<T>,
) -> anyhow::Result<()>
where
    T: std::fmt::Debug + PartialEq + Clone + Send + Sync + 'static,
    R: FacetBackfillRepo<T>,
{
    init();
    let opts = facet_opts(command)?;
    let cfg = Config::from_env()?;
    let repo = repo(music_pool(&cfg, command, 4).await?);
    let storage = crate::object_stores::score_object_store(&cfg)?;

    if !opts.apply {
        tracing::warn!("DRY RUN — no writes. Re-run with --apply to persist changes.");
    }
    for (label, table) in [
        ("catalog_scores", ScoreTable::Catalog),
        ("user_scores", ScoreTable::User),
    ] {
        let report = run_facet_backfill(
            &repo,
            storage.as_ref(),
            table,
            derive,
            opts.apply,
            opts.page_size,
        )
        .await?;
        println!(
            "{label} {} — scanned: {}, {}: {}, unchanged: {}, without a value: {}, \
             unreadable (left as is): {}, errors: {}",
            if opts.apply { "APPLIED" } else { "DRY RUN" },
            report.scanned,
            if opts.apply {
                "rewritten"
            } else {
                "would rewrite"
            },
            report.updated,
            report.unchanged,
            report.without,
            report.unreadable,
            report.errors,
        );
    }
    Ok(())
}
