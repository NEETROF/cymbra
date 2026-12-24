//! `import-catalog-names`: fill missing translated names from a reviewed list
//! (change: localize-music-catalog-names).
//!
//! The list is a CSV (`,` or `;`) with the columns `source` and `source_item_id`, and
//! any of `title_<lang>` / `composer_<lang>`. It only ever fills a gap: an existing
//! name, the originals and the moderation status are left alone.

use anyhow::{Context, Result, bail};
use async_trait::async_trait;

use crate::catalog_names::{LocalizedName, NAME_LANGS};

/// One line of the list.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NameListRow {
    pub source: String,
    pub source_item_id: String,
    /// The languages the line names something in.
    pub names: Vec<LocalizedName>,
}

/// A catalogue score with the names it already has.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NamedScore {
    pub id: String,
    pub names: Vec<LocalizedName>,
}

/// Data access for the import; the Postgres one is in `pg_catalog_names.rs`.
#[cfg_attr(test, mockall::automock)]
#[async_trait]
pub trait NameImportRepo: Send + Sync {
    /// The scores ingested from this source item (normally one).
    async fn find(&self, source: &str, source_item_id: &str) -> Result<Vec<NamedScore>>;

    /// Store `names` where the score has none, and rebuild its search text, in one
    /// transaction. A name stored since [`Self::find`] is kept.
    async fn fill(&self, id: &str, names: &[LocalizedName]) -> Result<()>;
}

/// Tallies for one run.
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct NameImportReport {
    pub rows: usize,
    /// Scores that received (or would receive) at least one name.
    pub filled: usize,
    /// Titles and composers written (or to write).
    pub names: usize,
    /// Scores that already have every name of their line.
    pub skipped: usize,
    /// Lines whose score is not in the catalogue, as `source/source_item_id`.
    pub unmatched: Vec<String>,
    pub errors: usize,
}

/// Parse the list. A malformed file is refused as a whole, before anything is written.
pub fn parse_name_list(csv_text: &str) -> Result<Vec<NameListRow>> {
    let text = csv_text.trim_start_matches('\u{feff}');
    let header = text.lines().next().unwrap_or_default();
    let delimiter = if header.contains(';') { b';' } else { b',' };
    let mut reader = csv::ReaderBuilder::new()
        .delimiter(delimiter)
        .trim(csv::Trim::All)
        .from_reader(text.as_bytes());
    let headers = reader.headers().context("reading the header")?.clone();
    let column = |name: &str| headers.iter().position(|h| h == name);
    let (Some(source), Some(item)) = (column("source"), column("source_item_id")) else {
        bail!("the list needs the columns source and source_item_id");
    };
    let columns: Vec<(&str, Option<usize>, Option<usize>)> = NAME_LANGS
        .iter()
        .map(|l| {
            (
                *l,
                column(&format!("title_{l}")),
                column(&format!("composer_{l}")),
            )
        })
        .collect();
    if columns.iter().all(|(_, t, c)| t.is_none() && c.is_none()) {
        bail!("the list has no title_<lang> or composer_<lang> column");
    }

    let mut rows = Vec::new();
    for record in reader.records() {
        let record = record.context("reading a line")?;
        let cell = |i: usize| record.get(i).filter(|v| !v.is_empty()).map(str::to_string);
        let (Some(source), Some(source_item_id)) = (cell(source), cell(item)) else {
            let line = record.position().map_or(0, |p| p.line());
            bail!("line {line}: source and source_item_id are required");
        };
        let names = columns
            .iter()
            .map(|(lang, title, composer)| LocalizedName {
                lang: lang.to_string(),
                title: title.and_then(cell),
                composer: composer.and_then(cell),
            })
            .filter(|n| !n.is_empty())
            .collect();
        rows.push(NameListRow {
            source,
            source_item_id,
            names,
        });
    }
    Ok(rows)
}

/// The names of `listed` that `current` does not have.
pub fn missing_names(current: &[LocalizedName], listed: &[LocalizedName]) -> Vec<LocalizedName> {
    let mut missing = Vec::new();
    for name in listed {
        let have = current.iter().find(|c| c.lang == name.lang);
        let gap = LocalizedName {
            lang: name.lang.clone(),
            title: name
                .title
                .clone()
                .filter(|_| have.is_none_or(|h| h.title.is_none())),
            composer: name
                .composer
                .clone()
                .filter(|_| have.is_none_or(|h| h.composer.is_none())),
        };
        if !gap.is_empty() {
            missing.push(gap);
        }
    }
    missing
}

/// Import the list. `apply == false` reports and writes nothing. A line that fails is
/// logged and the others go on.
pub async fn run_name_import(
    repo: &dyn NameImportRepo,
    rows: &[NameListRow],
    apply: bool,
) -> Result<NameImportReport> {
    let mut report = NameImportReport::default();
    for row in rows {
        report.rows += 1;
        let scores = repo
            .find(&row.source, &row.source_item_id)
            .await
            .context("looking up a listed score")?;
        if scores.is_empty() {
            report
                .unmatched
                .push(format!("{}/{}", row.source, row.source_item_id));
        }
        for score in scores {
            let missing = missing_names(&score.names, &row.names);
            if missing.is_empty() {
                report.skipped += 1;
                continue;
            }
            if apply && let Err(e) = repo.fill(&score.id, &missing).await {
                tracing::warn!(id = %score.id, error = %e, "name import: score skipped");
                report.errors += 1;
                continue;
            }
            report.filled += 1;
            report.names += missing
                .iter()
                .map(|n| usize::from(n.title.is_some()) + usize::from(n.composer.is_some()))
                .sum::<usize>();
        }
    }
    Ok(report)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mockall::predicate::eq;

    fn name(lang: &str, title: Option<&str>, composer: Option<&str>) -> LocalizedName {
        LocalizedName {
            lang: lang.into(),
            title: title.map(Into::into),
            composer: composer.map(Into::into),
        }
    }

    const LIST: &str = "\u{feff}n;source;source_item_id;title_en;title_fr;composer_fr\n\
        1;pdmx;a.mxl;Für Elise;\"La Lettre; à Élise\";Beethoven\n\
        2;pdmx;gone.mxl;Nobody;;\n";

    #[test]
    fn reads_the_list_and_drops_empty_cells() {
        let rows = parse_name_list(LIST).unwrap();
        assert_eq!(rows.len(), 2);
        assert_eq!(
            rows[0].names,
            [
                name("en", Some("Für Elise"), None),
                name("fr", Some("La Lettre; à Élise"), Some("Beethoven")),
            ]
        );
        assert_eq!(rows[1].names, [name("en", Some("Nobody"), None)]);
        // Commas work too.
        let rows = parse_name_list("source,source_item_id,title_it\npdmx,a,Per Elisa\n").unwrap();
        assert_eq!(rows[0].names, [name("it", Some("Per Elisa"), None)]);
    }

    #[test]
    fn refuses_a_malformed_list() {
        for bad in [
            "",
            "source,title_fr\npdmx,x\n",
            "source,source_item_id\npdmx,x\n",
            "source,source_item_id,title_fr\npdmx,,x\n",
            "source,source_item_id,title_fr\npdmx,x\n",
        ] {
            assert!(parse_name_list(bad).is_err(), "{bad:?}");
        }
    }

    #[test]
    fn only_gaps_are_filled() {
        let current = [name("fr", Some("Kept"), None)];
        let listed = [
            name("fr", Some("New"), Some("Beethoven")),
            name("es", Some("Para Elisa"), None),
        ];
        assert_eq!(
            missing_names(&current, &listed),
            [
                name("fr", None, Some("Beethoven")),
                name("es", Some("Para Elisa"), None),
            ]
        );
        assert!(missing_names(&listed, &listed).is_empty());
    }

    fn repo() -> MockNameImportRepo {
        let mut repo = MockNameImportRepo::new();
        repo.expect_find()
            .with(eq("pdmx"), eq("a.mxl"))
            .returning(|_, _| {
                Ok(vec![NamedScore {
                    id: "id-a".into(),
                    names: vec![name("en", Some("Kept"), None)],
                }])
            });
        repo.expect_find()
            .with(eq("pdmx"), eq("gone.mxl"))
            .returning(|_, _| Ok(vec![]));
        repo
    }

    #[tokio::test]
    async fn dry_run_reports_and_stores_nothing() {
        let mut repo = repo();
        repo.expect_fill().never();
        let rows = parse_name_list(LIST).unwrap();
        let report = run_name_import(&repo, &rows, false).await.unwrap();
        assert_eq!(
            report,
            NameImportReport {
                rows: 2,
                filled: 1,
                names: 2,
                skipped: 0,
                unmatched: vec!["pdmx/gone.mxl".into()],
                errors: 0,
            }
        );
    }

    #[tokio::test]
    async fn applying_stores_only_the_missing_names() {
        let mut repo = repo();
        repo.expect_fill()
            .withf(|id, names| {
                id == "id-a" && names == [name("fr", Some("La Lettre; à Élise"), Some("Beethoven"))]
            })
            .times(1)
            .returning(|_, _| Ok(()));
        let rows = parse_name_list(LIST).unwrap();
        let report = run_name_import(&repo, &rows, true).await.unwrap();
        assert_eq!((report.filled, report.unmatched.len()), (1, 1));
    }

    #[tokio::test]
    async fn complete_scores_are_skipped_and_failures_are_counted() {
        let mut repo = MockNameImportRepo::new();
        repo.expect_find().returning(|_, item| {
            Ok(vec![NamedScore {
                id: item.into(),
                names: if item == "done" {
                    vec![name("fr", Some("Déjà"), None)]
                } else {
                    vec![]
                },
            }])
        });
        repo.expect_fill()
            .returning(|_, _| Err(anyhow::anyhow!("lost")));
        let rows = parse_name_list("source,source_item_id,title_fr\np,done,X\np,fails,Y\n");
        let report = run_name_import(&repo, &rows.unwrap(), true).await.unwrap();
        assert_eq!((report.skipped, report.errors, report.filled), (1, 1, 0));
    }
}
