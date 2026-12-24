//! Postgres side of the catalogue names (change: localize-music-catalog-names): thin
//! I/O glue, exercised by `tests/catalog_names_it.rs` against a real database.

use anyhow::{Context, Result};
use async_trait::async_trait;
use sqlx::{PgPool, Postgres, Row, Transaction, postgres::PgRow};

use crate::catalog_names::{LocalizedName, SearchTexts, SearchableRow};
use crate::catalog_search::CatalogHit;
use crate::names_import::{NameImportRepo, NamedScore};
use crate::search_rebuild::SearchRebuildRepo;

/// The columns [`searchable_row`] reads; the names come from a second query.
const SEARCHABLE_COLS: &str =
    "id, title, composer, title_norm, work_key, search_text, composer_search_text";

fn searchable_row(r: &PgRow, names: Vec<LocalizedName>) -> SearchableRow {
    SearchableRow {
        id: r.get::<uuid::Uuid, _>("id").to_string(),
        title: r.get("title"),
        composer: r.get("composer"),
        title_norm: r.get("title_norm"),
        work_key: r.get("work_key"),
        texts: SearchTexts {
            all: r.get("search_text"),
            composers: r.get("composer_search_text"),
        },
        names,
    }
}

/// The names of `ids`, in one query, as `(score id, name)`.
async fn names_of<'e>(
    db: impl sqlx::Executor<'e, Database = Postgres>,
    ids: &[uuid::Uuid],
) -> sqlx::Result<Vec<(uuid::Uuid, LocalizedName)>> {
    let rows = sqlx::query(
        "SELECT catalog_score_id, lang, title, composer FROM music.catalog_score_names \
         WHERE catalog_score_id = ANY($1) ORDER BY catalog_score_id, lang",
    )
    .bind(ids)
    .fetch_all(db)
    .await?;
    Ok(rows
        .iter()
        .map(|r| {
            (
                r.get("catalog_score_id"),
                LocalizedName {
                    lang: r.get("lang"),
                    title: r.get("title"),
                    composer: r.get("composer"),
                },
            )
        })
        .collect())
}

/// Fill the localized names of a page of hits: one query per page, not per score.
pub(crate) async fn attach_names(pool: &PgPool, hits: &mut [CatalogHit]) -> sqlx::Result<()> {
    let ids: Vec<uuid::Uuid> = hits
        .iter()
        .filter_map(|h| uuid::Uuid::parse_str(&h.id).ok())
        .collect();
    if ids.is_empty() {
        return Ok(());
    }
    let mut by_id = std::collections::HashMap::<String, Vec<LocalizedName>>::new();
    for (id, name) in names_of(pool, &ids).await? {
        by_id.entry(id.to_string()).or_default().push(name);
    }
    for hit in hits {
        hit.names = by_id.remove(&hit.id).unwrap_or_default();
    }
    Ok(())
}

/// Recompute the search text of `id` from the names it holds, inside the caller's
/// transaction. Every path that writes a title or a composer ends with this.
pub(crate) async fn refresh_search_text(
    tx: &mut Transaction<'_, Postgres>,
    id: uuid::Uuid,
) -> sqlx::Result<()> {
    let row = sqlx::query(&format!(
        "SELECT {SEARCHABLE_COLS} FROM music.catalog_scores WHERE id = $1 FOR UPDATE"
    ))
    .bind(id)
    .fetch_optional(&mut **tx)
    .await?;
    let Some(row) = row else { return Ok(()) };
    let names = names_of(&mut **tx, &[id]).await?;
    let row = searchable_row(&row, names.into_iter().map(|(_, n)| n).collect());
    let keys = row.expected_keys();
    sqlx::query(
        "UPDATE music.catalog_scores \
         SET search_text = $2, composer_search_text = $3, title_norm = $4, work_key = $5 \
         WHERE id = $1",
    )
    .bind(id)
    .bind(&keys.texts.all)
    .bind(&keys.texts.composers)
    .bind(&keys.title_norm)
    .bind(&keys.work_key)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

fn title_norm(name: &LocalizedName) -> Option<String> {
    let title = name.title.as_deref()?;
    Some(cymbra_musicxml_core::search_text::fold_words(title).join(" "))
}

/// Make `name` the stored name of `id` in its language, removing the row when it is
/// empty. The caller then calls [`refresh_search_text`].
pub(crate) async fn replace_name(
    tx: &mut Transaction<'_, Postgres>,
    id: uuid::Uuid,
    name: &LocalizedName,
) -> sqlx::Result<()> {
    if name.is_empty() {
        sqlx::query(
            "DELETE FROM music.catalog_score_names WHERE catalog_score_id = $1 AND lang = $2",
        )
        .bind(id)
        .bind(&name.lang)
        .execute(&mut **tx)
        .await?;
        return Ok(());
    }
    sqlx::query(
        "INSERT INTO music.catalog_score_names \
            (catalog_score_id, lang, title, composer, title_norm) \
         VALUES ($1, $2, $3, $4, $5) \
         ON CONFLICT (catalog_score_id, lang) DO UPDATE \
            SET title = EXCLUDED.title, composer = EXCLUDED.composer, \
                title_norm = EXCLUDED.title_norm",
    )
    .bind(id)
    .bind(&name.lang)
    .bind(&name.title)
    .bind(&name.composer)
    .bind(title_norm(name))
    .execute(&mut **tx)
    .await?;
    Ok(())
}

/// Postgres-backed [`SearchRebuildRepo`].
pub struct PgSearchRebuildRepo {
    pool: PgPool,
}

impl PgSearchRebuildRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl SearchRebuildRepo for PgSearchRebuildRepo {
    async fn page(&self, after: &str, limit: i64) -> Result<Vec<SearchableRow>> {
        let rows = sqlx::query(&format!(
            "SELECT {SEARCHABLE_COLS} FROM music.catalog_scores \
             WHERE ($1::uuid IS NULL OR id > $1) ORDER BY id LIMIT $2"
        ))
        .bind(uuid::Uuid::parse_str(after).ok())
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("search rebuild page")?;
        let ids: Vec<uuid::Uuid> = rows.iter().map(|r| r.get("id")).collect();
        let mut by_id = std::collections::HashMap::<uuid::Uuid, Vec<LocalizedName>>::new();
        for (id, name) in names_of(&self.pool, &ids)
            .await
            .context("search rebuild names")?
        {
            by_id.entry(id).or_default().push(name);
        }
        Ok(rows
            .iter()
            .map(|r| {
                let names = by_id.remove(&r.get("id")).unwrap_or_default();
                searchable_row(r, names)
            })
            .collect())
    }

    async fn rebuild(&self, id: &str) -> Result<()> {
        let id = uuid::Uuid::parse_str(id).context("search rebuild: bad id")?;
        let mut tx = self.pool.begin().await?;
        refresh_search_text(&mut tx, id)
            .await
            .context("search rebuild update")?;
        tx.commit().await?;
        Ok(())
    }
}

/// Postgres-backed [`NameImportRepo`].
pub struct PgNameImportRepo {
    pool: PgPool,
}

impl PgNameImportRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl NameImportRepo for PgNameImportRepo {
    async fn find(&self, source: &str, source_item_id: &str) -> Result<Vec<NamedScore>> {
        let ids: Vec<uuid::Uuid> = sqlx::query_scalar(
            "SELECT id FROM music.catalog_scores WHERE source = $1 AND source_item_id = $2 \
             ORDER BY id",
        )
        .bind(source)
        .bind(source_item_id)
        .fetch_all(&self.pool)
        .await
        .context("name import lookup")?;
        let names = names_of(&self.pool, &ids)
            .await
            .context("name import names")?;
        Ok(ids
            .into_iter()
            .map(|id| NamedScore {
                id: id.to_string(),
                names: names
                    .iter()
                    .filter(|(owner, _)| *owner == id)
                    .map(|(_, n)| n.clone())
                    .collect(),
            })
            .collect())
    }

    async fn fill(&self, id: &str, names: &[LocalizedName]) -> Result<()> {
        let id = uuid::Uuid::parse_str(id).context("name import: bad id")?;
        let mut tx = self.pool.begin().await?;
        for name in names {
            // The existing value wins, whatever was read before this transaction.
            sqlx::query(
                "INSERT INTO music.catalog_score_names AS stored \
                    (catalog_score_id, lang, title, composer, title_norm) \
                 VALUES ($1, $2, $3, $4, $5) \
                 ON CONFLICT (catalog_score_id, lang) DO UPDATE \
                    SET title = COALESCE(stored.title, EXCLUDED.title), \
                        composer = COALESCE(stored.composer, EXCLUDED.composer), \
                        title_norm = COALESCE(stored.title_norm, EXCLUDED.title_norm)",
            )
            .bind(id)
            .bind(&name.lang)
            .bind(&name.title)
            .bind(&name.composer)
            .bind(title_norm(name))
            .execute(&mut *tx)
            .await
            .context("name import write")?;
        }
        refresh_search_text(&mut tx, id)
            .await
            .context("name import search text")?;
        tx.commit().await?;
        Ok(())
    }
}
