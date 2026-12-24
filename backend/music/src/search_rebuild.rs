//! `rebuild-catalog-search`: realign every catalogue row's search text with the names
//! it holds, and repair titles the crawler displayed without making them searchable
//! (change: localize-music-catalog-names). Idempotent.

use anyhow::{Context, Result};
use async_trait::async_trait;

use crate::catalog_names::SearchableRow;

/// Data access for the rebuild; the Postgres one is in `pg_catalog_names.rs`.
#[cfg_attr(test, mockall::automock)]
#[async_trait]
pub trait SearchRebuildRepo: Send + Sync {
    /// One page of rows ordered by `id`, with `id > after` (empty = from the start).
    async fn page(&self, after: &str, limit: i64) -> Result<Vec<SearchableRow>>;

    /// Recompute and store the derived values of `id` from what the row holds NOW, so
    /// an edit made since the page was read is not overwritten.
    async fn rebuild(&self, id: &str) -> Result<()>;
}

/// Tallies for one run.
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct SearchRebuildReport {
    pub scanned: usize,
    /// Rows that were (or would be) rewritten.
    pub updated: usize,
    /// Among them, rows whose title was displayed but could not be found.
    pub repaired_titles: usize,
    pub unchanged: usize,
    /// Rows whose write failed (logged, never fatal).
    pub errors: usize,
}

/// Rebuild every row. `apply == false` counts and writes nothing.
pub async fn run_search_rebuild(
    repo: &dyn SearchRebuildRepo,
    apply: bool,
    page_size: i64,
) -> Result<SearchRebuildReport> {
    let mut report = SearchRebuildReport::default();
    let mut after = String::new();
    loop {
        let rows = repo
            .page(&after, page_size)
            .await
            .context("paging the catalogue for the search rebuild")?;
        let Some(last) = rows.last() else { break };
        after = last.id.clone();
        for row in rows {
            report.scanned += 1;
            if row.is_up_to_date() {
                report.unchanged += 1;
                continue;
            }
            if apply && let Err(e) = repo.rebuild(&row.id).await {
                tracing::warn!(id = %row.id, error = %e, "search rebuild: row skipped");
                report.errors += 1;
                continue;
            }
            report.updated += 1;
            if row.title.is_some() && row.title_norm.is_none() {
                report.repaired_titles += 1;
            }
        }
    }
    Ok(report)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mockall::predicate::eq;

    fn row(id: &str, title_norm: Option<&str>) -> SearchableRow {
        SearchableRow {
            id: id.into(),
            title: Some("Étude".into()),
            title_norm: title_norm.map(Into::into),
            work_key: "::etude".into(),
            ..Default::default()
        }
    }

    /// Pages: a stale row, an unsearchable title and an up-to-date row.
    fn repo() -> MockSearchRebuildRepo {
        let mut fresh = row("c", Some("etude"));
        fresh.texts = fresh.expected_keys().texts;
        let mut repo = MockSearchRebuildRepo::new();
        repo.expect_page()
            .with(eq(""), eq(2))
            .returning(|_, _| Ok(vec![row("a", Some("etude")), row("b", None)]));
        repo.expect_page()
            .with(eq("b"), eq(2))
            .returning(move |_, _| Ok(vec![fresh.clone()]));
        repo.expect_page()
            .with(eq("c"), eq(2))
            .returning(|_, _| Ok(vec![]));
        repo
    }

    #[tokio::test]
    async fn dry_run_counts_and_writes_nothing() {
        let mut repo = repo();
        repo.expect_rebuild().never();
        let report = run_search_rebuild(&repo, false, 2).await.unwrap();
        assert_eq!(
            report,
            SearchRebuildReport {
                scanned: 3,
                updated: 2,
                repaired_titles: 1,
                unchanged: 1,
                errors: 0,
            }
        );
    }

    #[tokio::test]
    async fn a_failed_row_does_not_stop_the_run() {
        let mut repo = repo();
        repo.expect_rebuild()
            .with(eq("a"))
            .times(1)
            .returning(|_| Err(anyhow::anyhow!("lost")));
        repo.expect_rebuild()
            .with(eq("b"))
            .times(1)
            .returning(|_| Ok(()));
        let report = run_search_rebuild(&repo, true, 2).await.unwrap();
        assert_eq!((report.updated, report.errors), (1, 1));
    }
}
