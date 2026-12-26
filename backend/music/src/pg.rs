//! Postgres-backed [`CatalogRepo`] — thin I/O glue (excluded from the coverage
//! gate; exercised by integration tests against a real database).
//!
//! Uses the runtime `sqlx::query(...).bind(...)` API (not the compile-time
//! `query!` macros), matching `backend/user/src/pg.rs`. Table names are fully
//! qualified (`music.catalog_scores`) so it works regardless of the connecting
//! role's `search_path`.

use anyhow::{Context, Result};
use async_trait::async_trait;
use cymbra_musicxml_core::SearchQuery;
use sqlx::{PgPool, Postgres, Row, postgres::PgArguments, postgres::PgRow, query::Query};

use crate::catalog_search::{CatalogHit, CatalogSearchParams, CatalogSearchRepo};
use crate::pg_catalog_names::{attach_names, refresh_search_text, replace_name};
use crate::repo::{CatalogEntry, CatalogRepo, ScoreFacets, ScoreMeta};

/// The shared [`ScoreMeta`] columns (descriptive + facets), in the canonical bind
/// order of [`bind_meta`] / [`meta_from_row`]. Both `catalog_scores` and
/// `user_scores` expose these column names, so their INSERT/SELECT statements
/// share this one fragment instead of repeating 21 columns each.
pub(crate) const META_COLS: &str = "title, composer, title_norm, work_key, key_fifths, \
     time_sig, measure_count, instrument, min_note_value, has_tuplets, has_dotted, has_chords, \
     lowest_midi, highest_midi, staff_count, note_count, tempo_bpm, has_dynamics, opening_notes, \
     kit_pieces, has_open_hi_hat";

/// Append the 21 [`ScoreMeta`] binds to `q`, in [`META_COLS`] order. The caller
/// places the matching `$n..$n+20` placeholders as a contiguous trailing block.
pub(crate) fn bind_meta<'q>(
    q: Query<'q, Postgres, PgArguments>,
    m: &'q ScoreMeta,
) -> Query<'q, Postgres, PgArguments> {
    q.bind(&m.title)
        .bind(&m.composer)
        .bind(&m.title_norm)
        .bind(&m.work_key)
        .bind(m.key_fifths)
        .bind(&m.time_sig)
        .bind(m.measure_count)
        .bind(m.instrument.as_str())
        .bind(m.facets.min_note_value.map(i16::from))
        .bind(m.facets.has_tuplets)
        .bind(m.facets.has_dotted)
        .bind(m.facets.has_chords)
        .bind(m.facets.lowest_midi.map(i16::from))
        .bind(m.facets.highest_midi.map(i16::from))
        .bind(i16::from(m.facets.staff_count))
        .bind(m.facets.note_count as i32)
        .bind(m.facets.tempo_bpm.map(i32::from))
        .bind(m.facets.has_dynamics)
        .bind(&m.facets.opening_notes)
        .bind(m.facets.kit_pieces.map(i16::from))
        .bind(m.facets.has_open_hi_hat)
}

/// Decode the [`META_COLS`] from a row into a [`ScoreMeta`] (by column name, so
/// the SELECT column order is irrelevant).
pub(crate) fn meta_from_row(r: &PgRow) -> ScoreMeta {
    ScoreMeta {
        title: r.get("title"),
        composer: r.get("composer"),
        title_norm: r.get("title_norm"),
        work_key: r.get("work_key"),
        key_fifths: r.get("key_fifths"),
        time_sig: r.get("time_sig"),
        measure_count: r.get("measure_count"),
        instrument: crate::repo::Instrument::parse(r.get::<String, _>("instrument").as_str()),
        facets: ScoreFacets {
            min_note_value: r.get::<Option<i16>, _>("min_note_value").map(|v| v as u8),
            has_tuplets: r.get::<Option<bool>, _>("has_tuplets").unwrap_or(false),
            has_dotted: r.get::<Option<bool>, _>("has_dotted").unwrap_or(false),
            has_chords: r.get::<Option<bool>, _>("has_chords").unwrap_or(false),
            lowest_midi: r.get::<Option<i16>, _>("lowest_midi").map(|v| v as u8),
            highest_midi: r.get::<Option<i16>, _>("highest_midi").map(|v| v as u8),
            staff_count: r.get::<Option<i16>, _>("staff_count").unwrap_or(0) as u8,
            note_count: r.get::<Option<i32>, _>("note_count").unwrap_or(0) as u32,
            tempo_bpm: r.get::<Option<i32>, _>("tempo_bpm").map(|v| v as u16),
            has_dynamics: r.get::<Option<bool>, _>("has_dynamics").unwrap_or(false),
            opening_notes: r.get("opening_notes"),
            kit_pieces: r.get::<Option<i16>, _>("kit_pieces").map(|v| v as u8),
            has_open_hi_hat: r.get("has_open_hi_hat"),
        },
    }
}

/// The catalog INSERT statement. Catalog-specific columns first ($1..$19), then
/// the shared [`ScoreMeta`] block ($20..$40) via [`bind_meta`] — the two adapters
/// share that fragment. `ON CONFLICT (sha256) DO NOTHING` makes re-ingestion
/// idempotent; the affected-row count tells us whether this was a new insert.
///
/// `moderation_status` is written as the literal `'pending'` (never a bind, never
/// from the caller): ingestion must NEVER auto-validate, so the insert path is
/// structurally incapable of persisting any other status (change:
/// add-score-moderation-gating). The DB default guarantees the same, but the
/// explicit literal keeps the invariant local to this statement — and unit-testable
/// (see the test below) without a database.
fn catalog_insert_sql() -> String {
    format!(
        "INSERT INTO music.catalog_scores (\
            id, arranger, source, source_url, source_item_id, license, license_url, \
            confidence, sha256, origin_format, conversion_status, object_key, size_bytes, \
            composer_norm, language, voicing, level, level_source, content_fingerprint, \
            moderation_status, {META_COLS}) \
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,\
            'pending',$20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$30,$31,$32,$33,$34,$35,$36,$37,$38,\
            $39,$40) \
         ON CONFLICT (sha256) DO NOTHING"
    )
}

/// Postgres implementation over a pool (typically an admin/ingestion role).
pub struct PgCatalogRepo {
    pool: PgPool,
}

impl PgCatalogRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl CatalogRepo for PgCatalogRepo {
    async fn sha_exists(&self, sha256: &str) -> Result<bool> {
        let row =
            sqlx::query("SELECT EXISTS (SELECT 1 FROM music.catalog_scores WHERE sha256 = $1)")
                .bind(sha256)
                .fetch_one(&self.pool)
                .await
                .context("catalog sha_exists")?;
        Ok(row.get::<bool, _>(0))
    }

    async fn fingerprint_exists(&self, fingerprint: &str) -> Result<bool> {
        let row = sqlx::query(
            "SELECT EXISTS (SELECT 1 FROM music.catalog_scores WHERE content_fingerprint = $1)",
        )
        .bind(fingerprint)
        .fetch_one(&self.pool)
        .await
        .context("catalog fingerprint_exists")?;
        Ok(row.get::<bool, _>(0))
    }

    async fn insert(&self, e: &CatalogEntry) -> Result<bool> {
        let id = uuid::Uuid::parse_str(&e.id).unwrap_or_else(|_| uuid::Uuid::now_v7());
        let sql = catalog_insert_sql();
        let q = sqlx::query(&sql)
            .bind(id)
            .bind(&e.arranger)
            .bind(&e.source)
            .bind(&e.source_url)
            .bind(&e.source_item_id)
            .bind(&e.license)
            .bind(&e.license_url)
            .bind(&e.confidence)
            .bind(&e.sha256)
            .bind(&e.origin_format)
            .bind(&e.conversion_status)
            .bind(&e.object_key)
            .bind(e.size_bytes)
            .bind(&e.composer_norm)
            .bind(&e.language)
            .bind(&e.voicing)
            .bind(&e.level)
            .bind(&e.level_source)
            .bind(&e.content_fingerprint);
        let mut tx = self.pool.begin().await.context("catalog insert")?;
        let result = bind_meta(q, &e.meta)
            .execute(&mut *tx)
            .await
            .context("catalog insert")?;
        let inserted = result.rows_affected() > 0;
        if inserted {
            refresh_search_text(&mut tx, id)
                .await
                .context("catalog insert search text")?;
        }
        tx.commit().await.context("catalog insert")?;
        Ok(inserted)
    }
}

// ---------------------------------------------------------------------------
// Catalog full-text search (change: score-hub-search) — gRPC-facing, so it
// returns the platform `Result`. Same thin-I/O glue, coverage-excluded and
// exercised by integration tests; the pure logic lives in the module + fakes.
// ---------------------------------------------------------------------------

use cymbra_platform::{AppError, Result as PlatformResult};

/// Maps a sqlx error to an internal `AppError` (no detail leaked to clients).
fn search_internal(e: sqlx::Error) -> AppError {
    AppError::Internal(anyhow::anyhow!("catalog_search db: {e}"))
}

/// Enqueue the audio-teaser render of `catalog_id` on `tx` (change:
/// add-score-daily-access-rewards): `SCORE_PREVIEW_RENDER` with `{ catalog_id }`,
/// through the SECURITY DEFINER `jobs.enqueue` the music role may execute.
pub(crate) async fn enqueue_preview_render(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    catalog_id: &str,
) -> anyhow::Result<()> {
    let spec = cymbra_jobs::registry::spec(cymbra_jobs::registry::SCORE_PREVIEW_RENDER)
        .ok_or_else(|| anyhow::anyhow!("score_preview_render spec missing"))?;
    let req = cymbra_jobs::EnqueueRequest::for_job(
        &spec,
        &serde_json::json!({ "catalog_id": catalog_id }),
        None,
    )?;
    cymbra_jobs::transactional_enqueue(tx, &req).await?;
    Ok(())
}

fn row_to_hit(r: &PgRow) -> CatalogHit {
    CatalogHit {
        id: r.get::<uuid::Uuid, _>("id").to_string(),
        title: r.get("title"),
        composer: r.get("composer"),
        level: r.get("level"),
        license: r.get("license"),
        source: r.get("source"),
        arranger: r.get("arranger"),
        min_note_value: r.get::<Option<i16>, _>("min_note_value").map(i32::from),
        tempo_bpm: r.get("tempo_bpm"),
        note_count: r.get("note_count"),
        lowest_midi: r.get::<Option<i16>, _>("lowest_midi").map(i32::from),
        highest_midi: r.get::<Option<i16>, _>("highest_midi").map(i32::from),
        time_sig: r.get("time_sig"),
        key_fifths: r.get("key_fifths"),
        // `needs_review` is a computed column present only on the moderation search;
        // absent elsewhere → default false. `moderation_status` is a real column in
        // `HIT_COLS`, so it is always present.
        needs_review: r.try_get("needs_review").unwrap_or(false),
        moderation_status: r.try_get::<String, _>("moderation_status").ok(),
        // Proposal attribution (change: add-score-catalog-proposal). `proposed_by`,
        // `review_reason` and `resubmission_note` are real columns; the resolved names
        // (`proposer_display_name`/`contributor_credit`) are filled by the module.
        proposed_by: r
            .try_get::<Option<uuid::Uuid>, _>("proposed_by")
            .ok()
            .flatten()
            .map(|u| u.to_string()),
        proposer_display_name: None,
        contributor_credit: None,
        review_reason: r
            .try_get::<Option<String>, _>("review_reason")
            .ok()
            .flatten(),
        resubmission_note: r
            .try_get::<Option<String>, _>("resubmission_note")
            .ok()
            .flatten(),
        // The audio-teaser marker (change: add-score-daily-access-rewards); absent
        // on a projection that does not select it → false.
        has_preview: r
            .try_get::<Option<chrono::DateTime<chrono::Utc>>, _>("preview_rendered_at")
            .ok()
            .flatten()
            .is_some(),
        // Absent on a projection that does not select it → unknown (served, never
        // treated as percussion).
        instrument: crate::repo::Instrument::parse(
            r.try_get::<String, _>("instrument")
                .unwrap_or_default()
                .as_str(),
        ),
        opening_notes: r.get("opening_notes"),
        measure_count: r.get("measure_count"),
        // Filled for the whole page by `attach_names`.
        names: Vec::new(),
        included: r
            .get::<Option<chrono::DateTime<chrono::Utc>>, _>("included_at")
            .is_some(),
    }
}

/// Append one row to the audit log of a catalogue score, on the caller's transaction
/// (change: include-catalogue-scores-in-music).
async fn log_score_action(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    score_id: uuid::Uuid,
    actor: uuid::Uuid,
    action: &str,
    reason: Option<&str>,
) -> PlatformResult<()> {
    sqlx::query(
        "INSERT INTO music.catalog_score_log (catalog_score_id, actor, action, reason) \
         VALUES ($1, $2, $3, $4)",
    )
    .bind(score_id)
    .bind(actor)
    .bind(action)
    .bind(reason)
    .execute(&mut **tx)
    .await
    .map_err(search_internal)?;
    Ok(())
}

const HIT_COLS: &str = "id, title, composer, level, license, source, arranger, \
     min_note_value, tempo_bpm, note_count, lowest_midi, highest_midi, time_sig, key_fifths, \
     moderation_status, proposed_by, review_reason, resubmission_note, preview_rendered_at, \
     instrument, opening_notes, measure_count, included_at";

/// The SQL ORDER BY expression for an allow-listed sort field, or `None` when the
/// key is unknown (already rejected by the module — defence in depth) and so
/// produces no ordering term; skipped keys are simply left out of the ORDER BY.
/// The expressions are constant and server-defined, so a field name never reaches
/// SQL unvalidated. `status_rank` ranks the queue (`pending` > `accepted` >
/// `rejected`); `needs_review` surfaces community-flagged scores (see
/// [`needs_review_sql`]).
fn sort_sql(field: &str) -> Option<String> {
    Some(match field {
        "measure_count" => "measure_count".to_string(),
        "staff_count" => "staff_count".to_string(),
        "note_count" => "note_count".to_string(),
        "min_note_value" => "min_note_value".to_string(),
        "tempo_bpm" => "tempo_bpm".to_string(),
        "title" => "title_norm".to_string(),
        "composer" => "composer_norm".to_string(),
        "status_rank" => {
            "CASE moderation_status WHEN 'pending' THEN 2 WHEN 'accepted' THEN 1 ELSE 0 END"
                .to_string()
        }
        "needs_review" => needs_review_sql(),
        // Any unknown field: no ORDER BY term.
        _ => return None,
    })
}

/// The ORDER BY expression flagging a score for moderator re-review — the SQL
/// mirror of [`is_flagged_for_review`](crate::score_rating::is_flagged_for_review)
/// now that the app-rating change (#2) supplies the data: the score has at least
/// `min_count` ratings AND their average effective value (explicit stars, else the
/// verdict's implied value: dislike 1.5 / like 3.5 / love 5) is at or below
/// `review_threshold`. Two correlated subqueries over `score_ratings` keyed by the
/// outer `catalog_scores.id`; ordering it DESC surfaces flagged scores first (a
/// boolean, so no bare non-integer constant that Postgres would reject). Thresholds
/// come from [`RatingConfig::default`](crate::score_rating::RatingConfig) so this
/// queue sort and the module's `needs_review` share one definition. Privileged (the
/// module gates the key to moderator/admin), so the per-row subqueries only run for
/// an authorised reviewer.
fn needs_review_sql() -> String {
    let cfg = crate::score_rating::RatingConfig::default();
    format!(
        "((SELECT COUNT(*) FROM music.score_ratings x \
            WHERE x.catalog_score_id = catalog_scores.id) >= {min_count} \
          AND COALESCE((SELECT AVG(CASE \
                WHEN x.stars IS NOT NULL THEN x.stars::float8 \
                WHEN x.verdict = 'dislike' THEN 1.5 \
                WHEN x.verdict = 'like' THEN 3.5 \
                WHEN x.verdict = 'love' THEN 5.0 END) \
             FROM music.score_ratings x \
             WHERE x.catalog_score_id = catalog_scores.id), 0) <= {threshold})",
        min_count = cfg.min_count,
        threshold = cfg.review_threshold,
    )
}

/// The SQL side of a [`SearchQuery`] over one search-text column. Words are bound,
/// never inlined, and hold only letters, digits and spaces, so none can act as a
/// `LIKE` wildcard.
struct WordMatch {
    /// Every word is there, tolerating small misspellings (index-backed).
    matches: String,
    /// Every word is there as typed.
    exact: String,
}

fn word_match(query: &SearchQuery, column: &str, binds: &mut Vec<String>) -> WordMatch {
    if query.matches_nothing() {
        return WordMatch {
            matches: "false".into(),
            exact: "false".into(),
        };
    }
    let mut bind = |value: String| {
        binds.push(value);
        format!("${}::text", FIXED_SEARCH_BINDS + binds.len())
    };
    let (mut matches, mut exact) = (vec!["true".to_string()], vec!["true".to_string()]);
    for word in query.words() {
        let as_typed = format!("{column} LIKE {}", bind(format!("%{}%", word.fragment())));
        matches.push(if word.tolerates_typo() {
            let close = format!("{} <% {column}", bind(word.as_str().to_string()));
            format!("({as_typed} OR {close})")
        } else {
            as_typed.clone()
        });
        exact.push(as_typed);
    }
    WordMatch {
        matches: matches.join(" AND "),
        exact: exact.join(" AND "),
    }
}

/// How many fixed binds the search statement has; the words' binds follow.
const FIXED_SEARCH_BINDS: usize = 22;

/// The default ranking of a text query (design D5): the scores holding the words as
/// typed, then the closest title in any language to `$1`.
fn relevance_clause(p: &CatalogSearchParams, exact: &str) -> String {
    let mut parts = Vec::new();
    if !(p.text.is_blank() && p.author.is_blank()) {
        parts.push(format!("({exact}) DESC"));
    }
    if !p.text.is_blank() {
        parts.push(
            "GREATEST(COALESCE(similarity(title_norm, $1), 0), \
                      COALESCE((SELECT max(similarity(n.title_norm, $1)) \
                                FROM music.catalog_score_names n \
                                WHERE n.catalog_score_id = catalog_scores.id), 0)) DESC"
                .to_string(),
        );
    }
    parts.push("title_norm ASC NULLS LAST, id ASC".to_string());
    parts.join(", ")
}

/// Build the ORDER BY body of an explicit sort: the validated keys (primary first)
/// followed by the `(title_norm, id)` tiebreak for stable paging.
fn order_by_clause(sort: &[crate::catalog_search::SortKey]) -> String {
    let mut parts: Vec<String> = Vec::new();
    for key in sort {
        if let Some(expr) = sort_sql(&key.field) {
            let dir = if key.descending { "DESC" } else { "ASC" };
            parts.push(format!("{expr} {dir} NULLS LAST"));
        }
    }
    parts.push("title_norm ASC NULLS LAST".to_string());
    parts.push("id ASC".to_string());
    parts.join(", ")
}

/// Postgres-backed [`CatalogSearchRepo`] over the `music_svc` pool.
pub struct PgCatalogSearchRepo {
    pool: PgPool,
}

impl PgCatalogSearchRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }

    /// The hits of `rows`, in order, with their names in the app's languages.
    async fn with_names(&self, rows: &[PgRow]) -> PlatformResult<Vec<CatalogHit>> {
        let mut hits: Vec<CatalogHit> = rows.iter().map(row_to_hit).collect();
        attach_names(&self.pool, &mut hits)
            .await
            .map_err(search_internal)?;
        Ok(hits)
    }
}

#[async_trait]
impl CatalogSearchRepo for PgCatalogSearchRepo {
    async fn search(&self, p: &CatalogSearchParams) -> PlatformResult<(Vec<CatalogHit>, i64)> {
        // Every word of the query must be in the stored search text (trigram-GIN
        // accelerated), which holds the titles and composers of every language. The
        // words are folded by the module, so nothing is re-parsed at query time.
        // Facet filters ($3..$11, $20..$22): each is a no-op when its bind is NULL; when
        // set, a NULL facet column fails the predicate (unknown ⇒ excluded).
        // `COUNT(*) OVER()` reports the full match total (before LIMIT/OFFSET) on
        // every returned row — one round-trip, no separate count query.
        // Moderation gate ($12): `moderation_status = COALESCE($12, 'accepted')` —
        // a normal caller binds NULL and sees only `accepted`; a privileged caller
        // (authorised at the gRPC layer) binds an explicit status to select it
        // (change: add-score-moderation-gating). It composes with every filter above.
        // ORDER BY: an empty `sort` ranks by relevance (browsing by `(title_norm, id)`
        // only); a non-empty
        // `sort` orders by the validated keys (constant, allow-listed expressions —
        // never raw input) followed by the same stable tiebreak (change:
        // add-moderation-back-office).
        let mut words = Vec::new();
        let text = word_match(&p.text, "search_text", &mut words);
        let author = word_match(&p.author, "composer_search_text", &mut words);
        let order_clause = if p.sort.is_empty() {
            relevance_clause(p, &format!("{} AND {}", text.exact, author.exact))
        } else {
            order_by_clause(&p.sort)
        };
        // The re-review predicate (design D4). Computed as a returned column only in a
        // privileged (back-office) context — a review-queue read, an explicit status
        // filter, or a moderation-oriented sort — so the app hub's search never pays
        // for the correlated subqueries (it selects a constant `false`).
        let flag_predicate = needs_review_sql();
        let privileged = p.review_queue
            || p.moderation_status.is_some()
            || p.all_statuses
            || p.sort
                .iter()
                .any(|k| crate::catalog_search::is_moderation_sort_field(&k.field));
        let review_flag_col = if privileged {
            flag_predicate.clone()
        } else {
            "false".to_string()
        };
        // Moderation gate. Review-queue mode ($15 = true): `pending` scores PLUS
        // `accepted` scores flagged for re-review — the moderation work list, ignoring
        // the single-status $12. Otherwise the single-status gate ($12, accepted-only
        // default) unchanged, so the app hub is unaffected.
        let matches = format!("{} AND {}", text.matches, author.matches);
        let sql = format!(
            "SELECT {HIT_COLS}, {review_flag_col} AS needs_review, \
                    COUNT(*) OVER() AS total_count FROM music.catalog_scores \
             WHERE {matches} \
               AND ($2::text IS NULL OR level = $2) \
               AND ($3::text  IS NULL OR instrument = $3) \
               AND ($4::int2  IS NULL OR min_note_value <= $4) \
               AND ($5::bool  IS NULL OR has_chords = $5) \
               AND ($6::bool  IS NULL OR has_tuplets = $6) \
               AND ($7::bool  IS NULL OR has_dotted = $7) \
               AND ($8::int2  IS NULL OR highest_midi - lowest_midi <= $8) \
               AND ($9::int2 IS NULL OR staff_count = $9) \
               AND ($10::int4 IS NULL OR tempo_bpm >= $10) \
               AND ($11::int4 IS NULL OR tempo_bpm <= $11) \
               AND ($16::bool \
                    OR ($15::bool AND (moderation_status = 'pending' \
                       OR (moderation_status = 'accepted' AND {flag_predicate}))) \
                    OR (NOT $15::bool \
                        AND moderation_status = COALESCE($12::text, 'accepted'))) \
               AND ($17::text IS NULL OR source = $17) \
               AND ($18::bool IS NULL OR (preview_rendered_at IS NOT NULL) = $18) \
               AND (instrument <> 'percussion' OR $19::bool) \
               AND ($20::int2 IS NULL OR kit_pieces >= $20) \
               AND ($21::int2 IS NULL OR kit_pieces <= $21) \
               AND ($22::bool IS NULL OR has_open_hi_hat = $22) \
             ORDER BY {order_clause} \
             LIMIT $13 OFFSET $14"
        );
        // One-off statement: its shape follows the words, so it is always planned for
        // them and never fills the statement cache.
        let mut query = sqlx::query(&sql)
            .persistent(false)
            .bind(p.text.text())
            .bind(&p.level)
            .bind(p.facets.instrument.map(|i| i.as_str()))
            .bind(p.facets.max_note_value)
            .bind(p.facets.has_chords)
            .bind(p.facets.has_tuplets)
            .bind(p.facets.has_dotted)
            .bind(p.facets.max_ambitus_semitones)
            .bind(p.facets.staff_count)
            .bind(p.facets.min_bpm)
            .bind(p.facets.max_bpm)
            .bind(&p.moderation_status)
            .bind(p.limit)
            .bind(p.offset)
            .bind(p.review_queue)
            .bind(p.all_statuses)
            .bind(&p.source)
            .bind(p.has_preview)
            .bind(p.eligible_for_percussion)
            .bind(p.facets.min_kit_pieces)
            .bind(p.facets.max_kit_pieces)
            .bind(p.facets.has_open_hi_hat);
        for word in &words {
            query = query.bind(word);
        }
        // Scoped to this transaction: `<%` reads its threshold from a setting, and
        // compiling the statement (JIT) costs far more than it saves on a search.
        let mut tx = self.pool.begin().await.map_err(search_internal)?;
        sqlx::query(
            "SELECT set_config('pg_trgm.word_similarity_threshold', $1, true), \
                    set_config('jit', 'off', true)",
        )
        .bind(crate::catalog_search::TYPO_THRESHOLD.to_string())
        .execute(&mut *tx)
        .await
        .map_err(search_internal)?;
        let rows = query.fetch_all(&mut *tx).await.map_err(search_internal)?;
        tx.commit().await.map_err(search_internal)?;
        // The window count is identical on every row; an empty page (e.g. offset
        // past the end) yields no rows, so the total is 0 there.
        let total = rows
            .first()
            .map(|r| r.get::<i64, _>("total_count"))
            .unwrap_or(0);
        Ok((self.with_names(&rows).await?, total))
    }

    async fn composer_counts(
        &self,
        words: &[String],
        instrument: Option<crate::repo::Instrument>,
        eligible_for_percussion: bool,
    ) -> PlatformResult<Vec<(String, i64)>> {
        // Folded words hold only letters and digits, so none acts as a wildcard; the
        // leading space of the stored text anchors each one to the start of a word.
        let starts: Vec<String> = words.iter().map(|w| format!("% {w}%")).collect();
        sqlx::query_as(
            "SELECT composer, COUNT(*) FROM music.catalog_scores \
             WHERE moderation_status = 'accepted' AND composer IS NOT NULL \
               AND composer_search_text LIKE ALL($1) \
               AND ($2::text IS NULL OR instrument = $2) \
               AND (instrument <> 'percussion' OR $3) \
             GROUP BY composer",
        )
        .bind(&starts)
        .bind(instrument.map(|i| i.as_str()))
        .bind(eligible_for_percussion)
        .fetch_all(&self.pool)
        .await
        .map_err(search_internal)
    }

    async fn hits_by_ids(&self, ids: &[String]) -> PlatformResult<Vec<CatalogHit>> {
        // Skip unparseable ids (never a 500); an empty set short-circuits.
        let uuids: Vec<uuid::Uuid> = ids
            .iter()
            .filter_map(|s| uuid::Uuid::parse_str(s).ok())
            .collect();
        if uuids.is_empty() {
            return Ok(Vec::new());
        }
        let rows = sqlx::query(&format!(
            "SELECT {HIT_COLS} FROM music.catalog_scores WHERE id = ANY($1)"
        ))
        .bind(&uuids)
        .fetch_all(&self.pool)
        .await
        .map_err(search_internal)?;
        self.with_names(&rows).await
    }

    async fn hit_by_id(
        &self,
        id: &str,
        include_unvalidated: bool,
    ) -> PlatformResult<Option<CatalogHit>> {
        let Ok(uuid) = uuid::Uuid::parse_str(id) else {
            return Ok(None); // malformed id → not found, never a 500
        };
        // Same moderation gate ($2) as `object_key`: normal caller sees `accepted`
        // only; an authorised reviewer (`true`) sees any status.
        let row = sqlx::query(&format!(
            "SELECT {HIT_COLS} FROM music.catalog_scores \
             WHERE id = $1 AND ($2 OR moderation_status = 'accepted')"
        ))
        .bind(uuid)
        .bind(include_unvalidated)
        .fetch_optional(&self.pool)
        .await
        .map_err(search_internal)?;
        let rows: Vec<PgRow> = row.into_iter().collect();
        Ok(self.with_names(&rows).await?.pop())
    }

    async fn object_key(
        &self,
        id: &str,
        include_unvalidated: bool,
    ) -> PlatformResult<Option<String>> {
        let Ok(uuid) = uuid::Uuid::parse_str(id) else {
            return Ok(None); // malformed id → not found, never a 500
        };
        // Moderation gate ($2): a normal caller (`include_unvalidated = false`) only
        // resolves an `accepted` score, so a `pending`/`rejected` id is reported as
        // absent — its bytes can't be fetched and it can't be saved. An authorised
        // reviewer (`true`) resolves any status (change: add-score-moderation-gating).
        let row = sqlx::query(
            "SELECT object_key FROM music.catalog_scores \
             WHERE id = $1 AND ($2 OR moderation_status = 'accepted')",
        )
        .bind(uuid)
        .bind(include_unvalidated)
        .fetch_optional(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(row.map(|r| r.get::<String, _>("object_key")))
    }

    async fn object_ref(
        &self,
        id: &str,
        include_unvalidated: bool,
    ) -> PlatformResult<Option<crate::catalog_search::CatalogObjectRef>> {
        let Ok(uuid) = uuid::Uuid::parse_str(id) else {
            return Ok(None); // malformed id → not found, never a 500
        };
        // Same moderation gate ($2) as `object_key`, plus the stored `sha256` so the
        // byte fetch can expose the ETag and answer a conditional request without
        // reading the blob (change: add-offline-score-cache).
        let row = sqlx::query(
            "SELECT object_key, sha256, proposed_by::text AS proposed_by, preview_rendered_at, \
                    instrument \
             FROM music.catalog_scores \
             WHERE id = $1 AND ($2 OR moderation_status = 'accepted')",
        )
        .bind(uuid)
        .bind(include_unvalidated)
        .fetch_optional(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(row.map(|r| crate::catalog_search::CatalogObjectRef {
            object_key: r.get::<String, _>("object_key"),
            sha256: r.get::<String, _>("sha256"),
            proposed_by: r.get::<Option<String>, _>("proposed_by"),
            preview_rendered_at: r
                .get::<Option<chrono::DateTime<chrono::Utc>>, _>("preview_rendered_at"),
            instrument: crate::repo::Instrument::parse(r.get::<String, _>("instrument").as_str()),
        }))
    }

    async fn set_moderation_status(
        &self,
        score_id: &str,
        status: &str,
        reviewer_id: &str,
        reason: Option<&str>,
    ) -> PlatformResult<bool> {
        let Ok(id) = uuid::Uuid::parse_str(score_id) else {
            return Ok(false); // malformed id → not found (no row updated)
        };
        // A reviewer id that isn't a UUID is a caller/programming error, not a
        // client 500: treat it as no-op not-found rather than failing the query.
        let Ok(reviewer) = uuid::Uuid::parse_str(reviewer_id) else {
            return Ok(false);
        };
        // Single conditional UPDATE: set the status, stamp reviewer + time, and store or
        // clear the rejection reason in one write (changes: add-moderation-back-office,
        // add-score-catalog-proposal). The module already restricts `reason` to Some only
        // on `rejected`; binding it directly keeps the invariant local to that method.
        //
        // In the SAME transaction, an `accepted` transition enqueues the piece's
        // audio-teaser render (change: add-score-daily-access-rewards, design D7):
        // the job exists iff the acceptance commits. The enqueue is best-effort —
        // a failure (e.g. a missing grant in some environment) is logged and the
        // acceptance still commits, since accepting is never blocked on the teaser
        // and the backfill covers any gap.
        let mut tx = self.pool.begin().await.map_err(search_internal)?;
        let row = sqlx::query(
            "UPDATE music.catalog_scores \
             SET moderation_status = $2, reviewed_by = $3, reviewed_at = now(), review_reason = $4 \
             WHERE id = $1 RETURNING id",
        )
        .bind(id)
        .bind(status)
        .bind(reviewer)
        .bind(reason)
        .fetch_optional(&mut *tx)
        .await
        .map_err(search_internal)?;
        let updated = row.is_some();
        if updated {
            log_score_action(&mut tx, id, reviewer, status, reason).await?;
        }
        // Every acceptance enqueues the render, percussion included (change:
        // add-drum-audio-channel lifted the add-drums-access skip): the render
        // module owns the font-availability decision and returns `Dormant`
        // while a family's preview font is unusable, so a percussion job with
        // no kit configured stores nothing and leaves the row unmarked.
        if updated
            && status == "accepted"
            && let Err(e) = enqueue_preview_render(&mut tx, score_id).await
        {
            tracing::warn!(
                catalog_id = %score_id, error = %e,
                "score preview render not enqueued on accept (backfill will cover it)"
            );
        }
        // Same transaction, same best-effort rule: the acceptance is announced on
        // Discord iff it commits (change: add-discord-notifications, task 4.2). A
        // re-acceptance enqueues again and stops at the announcement's dedup key.
        if updated && status == "accepted" {
            cymbra_discord::pg::enqueue_notify(
                &mut tx,
                &cymbra_discord::AnnouncementEvent::ScoreAccepted {
                    catalog_score_id: score_id.to_string(),
                },
            )
            .await;
        }
        tx.commit().await.map_err(search_internal)?;
        Ok(updated)
    }

    async fn set_preview_rendered(
        &self,
        id: &str,
        rendered_at: Option<chrono::DateTime<chrono::Utc>>,
    ) -> PlatformResult<bool> {
        let Ok(uuid) = uuid::Uuid::parse_str(id) else {
            return Ok(false);
        };
        let result =
            sqlx::query("UPDATE music.catalog_scores SET preview_rendered_at = $2 WHERE id = $1")
                .bind(uuid)
                .bind(rendered_at)
                .execute(&self.pool)
                .await
                .map_err(search_internal)?;
        Ok(result.rows_affected() > 0)
    }

    async fn accepted_ids_missing_preview(&self, limit: i64) -> PlatformResult<Vec<String>> {
        // Served by the partial index `catalog_scores_missing_preview_idx`.
        // Percussion rows are included (change: add-drum-audio-channel lifted
        // the add-drums-access exclusion): the render module returns `Dormant`
        // while no kit font is configured, so the backfill is the catch-up for
        // the formerly skipped percussion corpus once one is.
        let rows = sqlx::query(
            "SELECT id FROM music.catalog_scores \
             WHERE moderation_status = 'accepted' AND preview_rendered_at IS NULL \
             ORDER BY id LIMIT $1",
        )
        .bind(limit.max(0))
        .fetch_all(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(rows
            .iter()
            .map(|r| r.get::<uuid::Uuid, _>("id").to_string())
            .collect())
    }

    async fn find_by_sha(&self, sha256: &str) -> PlatformResult<Option<(String, String)>> {
        let row = sqlx::query(
            "SELECT id, moderation_status FROM music.catalog_scores WHERE sha256 = $1 LIMIT 1",
        )
        .bind(sha256)
        .fetch_optional(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(row.map(|r| {
            (
                r.get::<uuid::Uuid, _>("id").to_string(),
                r.get::<String, _>("moderation_status"),
            )
        }))
    }

    async fn insert_proposed(&self, entry: &CatalogEntry, accepted: bool) -> PlatformResult<bool> {
        let id = uuid::Uuid::parse_str(&entry.id).unwrap_or_else(|_| uuid::Uuid::now_v7());
        let proposer = entry
            .proposed_by
            .as_deref()
            .and_then(|p| uuid::Uuid::parse_str(p).ok());
        let status = if accepted { "accepted" } else { "pending" };
        // Mirror the crawler INSERT (catalog-specific cols + shared META block) but with a
        // role-derived status, the proposer attribution, and the user-proposal source.
        let sql = format!(
            "INSERT INTO music.catalog_scores (\
                id, arranger, source, source_url, source_item_id, license, license_url, \
                confidence, sha256, origin_format, conversion_status, object_key, size_bytes, \
                composer_norm, language, voicing, level, level_source, content_fingerprint, \
                moderation_status, proposed_by, {META_COLS}) \
             VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,\
                $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$30,$31,$32,$33,$34,$35,$36,$37,$38,$39,\
                $40,$41,$42) \
             ON CONFLICT (sha256) DO NOTHING"
        );
        let q = sqlx::query(&sql)
            .bind(id)
            .bind(&entry.arranger)
            .bind(&entry.source)
            .bind(&entry.source_url)
            .bind(&entry.source_item_id)
            .bind(&entry.license)
            .bind(&entry.license_url)
            .bind(&entry.confidence)
            .bind(&entry.sha256)
            .bind(&entry.origin_format)
            .bind(&entry.conversion_status)
            .bind(&entry.object_key)
            .bind(entry.size_bytes)
            .bind(&entry.composer_norm)
            .bind(&entry.language)
            .bind(&entry.voicing)
            .bind(&entry.level)
            .bind(&entry.level_source)
            .bind(&entry.content_fingerprint)
            .bind(status)
            .bind(proposer);
        // An admin's proposal lands accepted: announce it in the same transaction
        // as the insert (change: add-discord-notifications, task 4.2).
        let mut tx = self.pool.begin().await.map_err(search_internal)?;
        let result = bind_meta(q, &entry.meta)
            .execute(&mut *tx)
            .await
            .map_err(search_internal)?;
        let inserted = result.rows_affected() > 0;
        if inserted {
            refresh_search_text(&mut tx, id)
                .await
                .map_err(search_internal)?;
        }
        if inserted && accepted {
            cymbra_discord::pg::enqueue_notify(
                &mut tx,
                &cymbra_discord::AnnouncementEvent::ScoreAccepted {
                    catalog_score_id: id.to_string(),
                },
            )
            .await;
        }
        tx.commit().await.map_err(search_internal)?;
        Ok(inserted)
    }

    async fn reopen_rejected(
        &self,
        score_id: &str,
        proposer_id: &str,
        note: &str,
    ) -> PlatformResult<bool> {
        let Ok(id) = uuid::Uuid::parse_str(score_id) else {
            return Ok(false);
        };
        let proposer = uuid::Uuid::parse_str(proposer_id).ok();
        let result = sqlx::query(
            "UPDATE music.catalog_scores \
             SET moderation_status = 'pending', proposed_by = $2, review_reason = NULL, \
                 resubmission_note = $3, reviewed_by = NULL, reviewed_at = NULL \
             WHERE id = $1 AND moderation_status = 'rejected'",
        )
        .bind(id)
        .bind(proposer)
        .bind(note)
        .execute(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(result.rows_affected() > 0)
    }

    async fn apply_metadata_edit(
        &self,
        score_id: &str,
        editor: &str,
        plan: &crate::catalog_edit::EditPlan,
    ) -> PlatformResult<bool> {
        let Ok(id) = uuid::Uuid::parse_str(score_id) else {
            return Ok(false); // malformed id → not found
        };
        let Ok(editor_id) = uuid::Uuid::parse_str(editor) else {
            return Ok(false); // non-UUID editor is a programming error, not a 500
        };

        // One transaction: the row update + the recomputed search keys + provenance,
        // then one audit row per changed field (change: add-catalog-metadata-editing).
        let mut tx = self.pool.begin().await.map_err(search_internal)?;

        // `level_source` becomes 'manual' only when the level actually changed. The
        // recomputed title_norm/composer_norm/work_key keep search consistent with the
        // edit; edited_by/edited_at mark the row as manually edited (refresh-skip).
        let updated = sqlx::query(
            "UPDATE music.catalog_scores SET \
                title = $2, composer = $3, arranger = $4, level = $5, \
                title_norm = $6, composer_norm = $7, work_key = $8, \
                level_source = CASE WHEN $9 THEN 'manual' ELSE level_source END, \
                edited_by = $10, edited_at = now() \
             WHERE id = $1",
        )
        .bind(id)
        .bind(&plan.title)
        .bind(&plan.composer)
        .bind(&plan.arranger)
        .bind(&plan.level)
        .bind(&plan.title_norm)
        .bind(&plan.composer_norm)
        .bind(&plan.work_key)
        .bind(plan.level_changed())
        .bind(editor_id)
        .execute(&mut *tx)
        .await
        .map_err(search_internal)?;

        if updated.rows_affected() == 0 {
            tx.rollback().await.map_err(search_internal)?;
            return Ok(false);
        }

        for name in &plan.names {
            replace_name(&mut tx, id, name)
                .await
                .map_err(search_internal)?;
        }
        refresh_search_text(&mut tx, id)
            .await
            .map_err(search_internal)?;

        for c in &plan.changes {
            sqlx::query(
                "INSERT INTO music.catalog_edits \
                    (catalog_score_id, editor, field, old_value, new_value) \
                 VALUES ($1, $2, $3, $4, $5)",
            )
            .bind(id)
            .bind(editor_id)
            .bind(&c.field)
            .bind(&c.old)
            .bind(&c.new)
            .execute(&mut *tx)
            .await
            .map_err(search_internal)?;
        }

        tx.commit().await.map_err(search_internal)?;
        Ok(true)
    }

    async fn set_included(
        &self,
        score_id: &str,
        admin_id: &str,
        included: bool,
        reason: Option<&str>,
    ) -> PlatformResult<bool> {
        let (Ok(id), Ok(admin)) = (
            uuid::Uuid::parse_str(score_id),
            uuid::Uuid::parse_str(admin_id),
        ) else {
            return Ok(false); // malformed id → nothing changed
        };
        let mut tx = self.pool.begin().await.map_err(search_internal)?;
        let updated = sqlx::query(
            "UPDATE music.catalog_scores \
             SET included_at = CASE WHEN $2 THEN now() END \
             WHERE id = $1 AND (included_at IS NOT NULL) <> $2",
        )
        .bind(id)
        .bind(included)
        .execute(&mut *tx)
        .await
        .map_err(search_internal)?
        .rows_affected()
            > 0;
        if updated {
            let action = if included { "included" } else { "released" };
            log_score_action(&mut tx, id, admin, action, reason).await?;
        }
        tx.commit().await.map_err(search_internal)?;
        Ok(updated)
    }

    async fn rating_deck(
        &self,
        user_id: &str,
        limit: i64,
        offset: i64,
        eligible_for_percussion: bool,
        instrument: Option<crate::repo::Instrument>,
    ) -> PlatformResult<Vec<CatalogHit>> {
        let Ok(user) = uuid::Uuid::parse_str(user_id) else {
            return Ok(Vec::new()); // malformed identity → nothing to rate
        };
        // The caller's un-rated `pending` + `accepted` scores, least-rated first —
        // `rejected` is never sourced (change: rate-pending-scores), nor a `pending`
        // score from a review-first source: the WHERE mirrors
        // `is_community_rateable` (change: restrict-rating-deck-unreviewed-sources).
        // A LEFT JOIN to
        // the caller's own ratings + `r.user_id IS NULL` excludes what they already
        // rated; the correlated COUNT orders by how many ratings each score has
        // (fewest first — those most need signal), with an `id` tiebreak for stable
        // paging (change: improve-rating-deck-sourcing).
        let rows = sqlx::query(&format!(
            "SELECT {HIT_COLS} FROM music.catalog_scores cs \
             LEFT JOIN music.score_ratings r \
               ON r.catalog_score_id = cs.id AND r.user_id = $1 \
             WHERE (cs.moderation_status = 'accepted' \
                    OR (cs.moderation_status = 'pending' AND cs.source <> ALL($6::text[]))) \
               AND (cs.instrument <> 'percussion' OR $4::bool) \
               AND ($5::text IS NULL OR cs.instrument = $5::text) \
               AND r.user_id IS NULL \
             ORDER BY (SELECT COUNT(*) FROM music.score_ratings x \
                       WHERE x.catalog_score_id = cs.id) ASC, cs.id ASC \
             LIMIT $2 OFFSET $3"
        ))
        .bind(user)
        .bind(limit)
        .bind(offset)
        .bind(eligible_for_percussion)
        // The rater's chosen family, as the stored text; NULL = deal anything.
        .bind(instrument.map(|i| i.as_str().to_string()))
        .bind(&crate::catalog_search::REVIEW_FIRST_SOURCES[..])
        .fetch_all(&self.pool)
        .await
        .map_err(search_internal)?;
        self.with_names(&rows).await
    }
}

// ---------------------------------------------------------------------------
// Score ratings (change: add-app-score-rating) — gRPC-facing, so it returns the
// platform `Result`. Thin I/O glue (coverage-excluded); the rating math lives in
// `score_rating.rs` + its fake, and this adapter mirrors the same arithmetic in
// SQL (the effective value: explicit stars, else the verdict's implied value).
// ---------------------------------------------------------------------------

use crate::score_rating::{RatingAggregate, ScoreRatingRepo, UserRating, Verdict};

/// Postgres-backed [`ScoreRatingRepo`] over the `music_svc` pool.
pub struct PgScoreRatingRepo {
    pool: PgPool,
}

impl PgScoreRatingRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl ScoreRatingRepo for PgScoreRatingRepo {
    async fn upsert(
        &self,
        user_id: &str,
        catalog_score_id: &str,
        verdict: Verdict,
        stars: Option<i16>,
    ) -> PlatformResult<()> {
        // Both ids are UUIDs (the user from auth, the score already resolved
        // through the accepted-only path in the module). A malformed id here is a
        // programming error, not client input — surface it as internal rather than
        // panicking.
        let user = uuid::Uuid::parse_str(user_id)
            .map_err(|e| AppError::Internal(anyhow::anyhow!("score_rating bad user id: {e}")))?;
        let score = uuid::Uuid::parse_str(catalog_score_id)
            .map_err(|e| AppError::Internal(anyhow::anyhow!("score_rating bad score id: {e}")))?;
        // Upsert: one row per (user, score); a re-rating overwrites verdict/stars
        // and bumps updated_at.
        sqlx::query(
            "INSERT INTO music.score_ratings (user_id, catalog_score_id, verdict, stars, updated_at) \
             VALUES ($1, $2, $3, $4, now()) \
             ON CONFLICT (user_id, catalog_score_id) \
             DO UPDATE SET verdict = EXCLUDED.verdict, stars = EXCLUDED.stars, updated_at = now()",
        )
        .bind(user)
        .bind(score)
        .bind(verdict.as_str())
        .bind(stars)
        .execute(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(())
    }

    async fn aggregate(&self, catalog_score_id: &str) -> PlatformResult<RatingAggregate> {
        let Ok(score) = uuid::Uuid::parse_str(catalog_score_id) else {
            return Ok(RatingAggregate::default()); // malformed id → no ratings
        };
        // The effective value per rating mirrors `score_rating::effective_value`:
        // explicit stars, else the verdict's implied value (dislike 1.5 / like 3.5
        // / love 5). AVG over the empty set is NULL → COALESCE to 0. The verdict
        // breakdown uses FILTER counts in the same single scan.
        let row = sqlx::query(
            "SELECT \
                COUNT(*) AS cnt, \
                COALESCE(AVG(CASE \
                    WHEN stars IS NOT NULL THEN stars::float8 \
                    WHEN verdict = 'dislike' THEN 1.5 \
                    WHEN verdict = 'like' THEN 3.5 \
                    WHEN verdict = 'love' THEN 5.0 END), 0) AS avg_effective, \
                COUNT(*) FILTER (WHERE verdict = 'dislike') AS dislike, \
                COUNT(*) FILTER (WHERE verdict = 'like')    AS like_cnt, \
                COUNT(*) FILTER (WHERE verdict = 'love')    AS love \
             FROM music.score_ratings WHERE catalog_score_id = $1",
        )
        .bind(score)
        .fetch_one(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(RatingAggregate {
            avg_effective: row.get::<f64, _>("avg_effective"),
            count: row.get::<i64, _>("cnt"),
            dislike: row.get::<i64, _>("dislike"),
            like: row.get::<i64, _>("like_cnt"),
            love: row.get::<i64, _>("love"),
        })
    }

    async fn find_by_user(
        &self,
        user_id: &str,
        catalog_score_id: &str,
    ) -> PlatformResult<Option<UserRating>> {
        // Either id malformed → no rating, never an error: this read is fail-closed
        // (an unresolvable id must be indistinguishable from an un-rated score).
        let (Ok(user), Ok(score)) = (
            uuid::Uuid::parse_str(user_id),
            uuid::Uuid::parse_str(catalog_score_id),
        ) else {
            return Ok(None);
        };
        let row = sqlx::query(
            "SELECT verdict, stars FROM music.score_ratings \
             WHERE user_id = $1 AND catalog_score_id = $2",
        )
        .bind(user)
        .bind(score)
        .fetch_optional(&self.pool)
        .await
        .map_err(search_internal)?;
        row.map(|r| {
            Ok(UserRating {
                // The column is written from `Verdict::as_str`, so an unparseable
                // value is corrupt data, not client input.
                verdict: Verdict::parse(&r.get::<String, _>("verdict"))?,
                stars: r.get::<Option<i16>, _>("stars"),
            })
        })
        .transpose()
    }

    async fn count_recent_by_user(
        &self,
        user_id: &str,
        window: std::time::Duration,
    ) -> PlatformResult<u64> {
        let Ok(user) = uuid::Uuid::parse_str(user_id) else {
            return Ok(0); // malformed id → no ratings
        };
        let row = sqlx::query(
            "SELECT COUNT(*) AS cnt FROM music.score_ratings \
             WHERE user_id = $1 AND updated_at >= now() - make_interval(secs => $2)",
        )
        .bind(user)
        .bind(window.as_secs_f64())
        .fetch_one(&self.pool)
        .await
        .map_err(search_internal)?;
        Ok(row.get::<i64, _>("cnt").max(0) as u64)
    }
}

// ---------------------------------------------------------------------------
// Title backfill (recompute catalog titles from stored bytes) — thin SQL glue for
// [`crate::backfill`]. `anyhow`-based like the ingestion path (run by a one-off
// maintenance binary, not over gRPC). Coverage-excluded; the paging/keyset logic
// and the plan/apply orchestration are host-tested with fakes in `backfill.rs`.
// ---------------------------------------------------------------------------

use crate::backfill::{BackfillRow, TitleBackfillRepo, TitleUpdate};

/// Postgres-backed [`TitleBackfillRepo`] over an ingestion/admin pool.
pub struct PgTitleBackfillRepo {
    pool: PgPool,
}

impl PgTitleBackfillRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

use crate::backfill::{InstrumentBackfillRepo, InstrumentRow, ScoreTable};

/// Postgres-backed [`InstrumentBackfillRepo`] (change: add-drums-access): the
/// one-shot re-derivation pass over both score tables. Thin SQL glue
/// (coverage-excluded); the orchestration logic is host-tested in
/// [`crate::backfill`].
pub struct PgInstrumentBackfillRepo {
    pool: PgPool,
}

impl PgInstrumentBackfillRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

fn score_table_name(table: ScoreTable) -> &'static str {
    match table {
        ScoreTable::Catalog => "music.catalog_scores",
        ScoreTable::User => "music.user_scores",
    }
}

#[async_trait]
impl InstrumentBackfillRepo for PgInstrumentBackfillRepo {
    async fn page(&self, table: ScoreTable, after: &str, limit: i64) -> Result<Vec<InstrumentRow>> {
        // Keyset paging on the UUID PK, same shape as the title backfill:
        // stable and resumable. An unparseable `after` (including "") means
        // "from the start".
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        let rows = sqlx::query(&format!(
            "SELECT id, object_key, instrument FROM {} \
             WHERE ($1::uuid IS NULL OR id > $1) \
             ORDER BY id ASC LIMIT $2",
            score_table_name(table)
        ))
        .bind(after_uuid)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("instrument backfill page")?;
        Ok(rows
            .iter()
            .map(|r| InstrumentRow {
                id: r.get::<uuid::Uuid, _>("id").to_string(),
                object_key: r.get("object_key"),
                instrument: crate::repo::Instrument::parse(
                    r.get::<String, _>("instrument").as_str(),
                ),
            })
            .collect())
    }

    async fn update_instrument(
        &self,
        table: ScoreTable,
        id: &str,
        instrument: crate::repo::Instrument,
    ) -> Result<()> {
        let uuid = uuid::Uuid::parse_str(id).context("instrument backfill: bad id")?;
        sqlx::query(&format!(
            "UPDATE {} SET instrument = $2 WHERE id = $1",
            score_table_name(table)
        ))
        .bind(uuid)
        .bind(instrument.as_str())
        .execute(&self.pool)
        .await
        .context("instrument backfill update")?;
        Ok(())
    }
}

use crate::backfill::{AddedFacets, FacetBackfillRepo, FacetRow};

/// Postgres-backed [`FacetBackfillRepo`] over one facet column of the score
/// tables. Thin SQL glue; the orchestration is host-tested in [`crate::backfill`].
pub struct PgFacetBackfillRepo<T> {
    pool: PgPool,
    /// Set by the constructors only, so no outside text reaches the SQL.
    column: &'static str,
    facet: std::marker::PhantomData<fn() -> T>,
}

impl PgFacetBackfillRepo<i32> {
    /// The main tempo (change: follow-score-tempo-changes).
    pub fn tempos(pool: PgPool) -> Self {
        Self::over(pool, "tempo_bpm")
    }
}

impl<T> PgFacetBackfillRepo<T> {
    fn over(pool: PgPool, column: &'static str) -> Self {
        Self {
            pool,
            column,
            facet: std::marker::PhantomData,
        }
    }
}

#[async_trait]
impl<T> FacetBackfillRepo<T> for PgFacetBackfillRepo<T>
where
    T: Send
        + Sync
        + 'static
        + sqlx::Type<Postgres>
        + for<'r> sqlx::Decode<'r, Postgres>
        + for<'q> sqlx::Encode<'q, Postgres>,
{
    async fn page(&self, table: ScoreTable, after: &str, limit: i64) -> Result<Vec<FacetRow<T>>> {
        // An unparseable `after` (including "") means "from the start".
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        let rows = sqlx::query(&format!(
            "SELECT id, object_key, {} FROM {} \
             WHERE ($1::uuid IS NULL OR id > $1) \
             ORDER BY id ASC LIMIT $2",
            self.column,
            score_table_name(table)
        ))
        .bind(after_uuid)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("facet backfill page")?;
        Ok(rows
            .iter()
            .map(|r| FacetRow {
                id: r.get::<uuid::Uuid, _>("id").to_string(),
                object_key: r.get("object_key"),
                stored: r.get(self.column),
            })
            .collect())
    }

    async fn update(&self, table: ScoreTable, id: &str, value: Option<T>) -> Result<()> {
        let uuid = uuid::Uuid::parse_str(id).context("facet backfill: bad id")?;
        sqlx::query(&format!(
            "UPDATE {} SET {} = $2 WHERE id = $1",
            score_table_name(table),
            self.column
        ))
        .bind(uuid)
        .bind(value)
        .execute(&self.pool)
        .await
        .context("facet backfill update")?;
        Ok(())
    }
}

/// Postgres-backed [`FacetBackfillRepo`] over the columns of [`AddedFacets`].
pub struct PgAddedFacetsRepo {
    pool: PgPool,
}

impl PgAddedFacetsRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl FacetBackfillRepo<AddedFacets> for PgAddedFacetsRepo {
    async fn page(
        &self,
        table: ScoreTable,
        after: &str,
        limit: i64,
    ) -> Result<Vec<FacetRow<AddedFacets>>> {
        // An unparseable `after` (including "") means "from the start".
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        let rows = sqlx::query(&format!(
            "SELECT id, object_key, opening_notes, kit_pieces, has_open_hi_hat FROM {} \
             WHERE ($1::uuid IS NULL OR id > $1) \
             ORDER BY id ASC LIMIT $2",
            score_table_name(table)
        ))
        .bind(after_uuid)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("added facets page")?;
        Ok(rows
            .iter()
            .map(|r| FacetRow {
                id: r.get::<uuid::Uuid, _>("id").to_string(),
                object_key: r.get("object_key"),
                stored: AddedFacets {
                    opening_notes: r.get("opening_notes"),
                    kit_pieces: r.get("kit_pieces"),
                    has_open_hi_hat: r.get("has_open_hi_hat"),
                }
                .if_any(),
            })
            .collect())
    }

    async fn update(&self, table: ScoreTable, id: &str, value: Option<AddedFacets>) -> Result<()> {
        let uuid = uuid::Uuid::parse_str(id).context("added facets: bad id")?;
        let facets = value.unwrap_or_default();
        sqlx::query(&format!(
            "UPDATE {} SET opening_notes = $2, kit_pieces = $3, has_open_hi_hat = $4 WHERE id = $1",
            score_table_name(table)
        ))
        .bind(uuid)
        .bind(facets.opening_notes)
        .bind(facets.kit_pieces)
        .bind(facets.has_open_hi_hat)
        .execute(&self.pool)
        .await
        .context("added facets update")?;
        Ok(())
    }
}

use crate::backfill::{DifficultyBackfillRepo, DifficultyRow};

/// Postgres-backed [`DifficultyBackfillRepo`] (change: add-drum-scoring): the
/// percussion re-grade pass. Thin SQL glue (coverage-excluded); the
/// orchestration is host-tested in `score_crawler::backfill`.
pub struct PgDifficultyBackfillRepo {
    pool: PgPool,
}

impl PgDifficultyBackfillRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl DifficultyBackfillRepo for PgDifficultyBackfillRepo {
    async fn page_percussion_heuristic(
        &self,
        after: &str,
        limit: i64,
    ) -> Result<Vec<DifficultyRow>> {
        // Keyset paging on the UUID PK, same shape as the other backfills:
        // stable and resumable. An unparseable `after` (including "") means
        // "from the start".
        //
        // The two filters ARE the safety property. `level_source = 'heuristic'`
        // is the anti-clobber (a curator's `manual` grade and a library's
        // `source` grade never enter the page), and `instrument = 'percussion'`
        // keeps the sweep off the keyboard corpus — the stored family is only as
        // fresh as the last `backfill-instruments` run, so the caller re-checks
        // it against the bytes before grading.
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        let rows = sqlx::query(
            "SELECT id, object_key, level FROM music.catalog_scores \
             WHERE ($1::uuid IS NULL OR id > $1) \
               AND instrument = 'percussion' \
               AND level_source = 'heuristic' AND included_at IS NULL \
             ORDER BY id ASC LIMIT $2",
        )
        .bind(after_uuid)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("difficulty backfill page")?;
        Ok(rows
            .iter()
            .map(|r| DifficultyRow {
                id: r.get::<uuid::Uuid, _>("id").to_string(),
                object_key: r.get("object_key"),
                level: r.get("level"),
            })
            .collect())
    }

    async fn update_level(&self, id: &str, level: &str) -> Result<()> {
        let uuid = uuid::Uuid::parse_str(id).context("difficulty backfill: bad id")?;
        // `level_source` is repeated in the WHERE (not just the page query) so a
        // curator who grades the row between the page read and this write wins:
        // the update finds no row rather than overwriting a real grade. It stays
        // 'heuristic' — a better guess is still a guess.
        sqlx::query(
            "UPDATE music.catalog_scores SET level = $2 \
             WHERE id = $1 AND level_source = 'heuristic'",
        )
        .bind(uuid)
        .bind(level)
        .execute(&self.pool)
        .await
        .context("difficulty backfill update")?;
        Ok(())
    }
}

use crate::backfill::{FingerprintBackfillRepo, FingerprintRow};

/// Postgres-backed [`FingerprintBackfillRepo`]: the content fingerprint
/// recompute. Thin SQL glue (coverage-excluded); the orchestration is
/// host-tested in `score_crawler::backfill`.
pub struct PgFingerprintBackfillRepo {
    pool: PgPool,
}

impl PgFingerprintBackfillRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl FingerprintBackfillRepo for PgFingerprintBackfillRepo {
    async fn page_fingerprints(
        &self,
        after: &str,
        percussion_only: bool,
        limit: i64,
    ) -> Result<Vec<FingerprintRow>> {
        // Keyset paging, as above. `content_fingerprint <> sha256` leaves out
        // user proposals, which store their sha256 there on purpose.
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        let rows = sqlx::query(
            "SELECT id, object_key, content_fingerprint FROM music.catalog_scores \
             WHERE ($1::uuid IS NULL OR id > $1) \
               AND (NOT $2 OR instrument = 'percussion') \
               AND content_fingerprint <> sha256 \
             ORDER BY id ASC LIMIT $3",
        )
        .bind(after_uuid)
        .bind(percussion_only)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("fingerprint backfill page")?;
        Ok(rows
            .iter()
            .map(|r| FingerprintRow {
                id: r.get::<uuid::Uuid, _>("id").to_string(),
                object_key: r.get("object_key"),
                fingerprint: r.get("content_fingerprint"),
            })
            .collect())
    }

    async fn update_fingerprint(&self, id: &str, fingerprint: &str) -> Result<()> {
        let uuid = uuid::Uuid::parse_str(id).context("fingerprint backfill: bad id")?;
        sqlx::query(
            "UPDATE music.catalog_scores SET content_fingerprint = $2 \
             WHERE id = $1 AND content_fingerprint <> sha256",
        )
        .bind(uuid)
        .bind(fingerprint)
        .execute(&self.pool)
        .await
        .context("fingerprint backfill update")?;
        Ok(())
    }
}

use crate::reconcile::ReconcileRepo;

/// Postgres-backed [`ReconcileRepo`] over an ingestion/admin pool.
///
/// Deliberately reads EVERY row's `object_key`, with no status or edit filter:
/// an object referenced by any row at all must survive reconciliation.
pub struct PgReconcileRepo {
    pool: PgPool,
}

impl PgReconcileRepo {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

#[async_trait]
impl ReconcileRepo for PgReconcileRepo {
    async fn page_object_keys(&self, after: &str, limit: i64) -> Result<Vec<(String, String)>> {
        // Keyset paging on the UUID PK, same shape as the title backfill: stable
        // and resumable over a 150k-row catalog. An unparseable `after`
        // (including "") means "from the start".
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        // EVERY table that points at a corpus object must appear here. Reading
        // only `catalog_scores` is what quarantined all six user uploads in
        // production on 2026-08-16: they live under the `user-scores/` prefix the
        // reconciler scans, but their keys are in `user_scores`, so they looked
        // unreferenced. Adding a table that stores an `object_key` without adding
        // it to this union will silently delete its objects.
        let rows = sqlx::query(
            "SELECT id, object_key FROM ( \
                 SELECT id, object_key FROM music.catalog_scores \
                 UNION ALL \
                 SELECT id, object_key FROM music.user_scores \
             ) refs \
             WHERE ($1::uuid IS NULL OR id > $1) \
             ORDER BY id ASC LIMIT $2",
        )
        .bind(after_uuid)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("reconcile page")?;
        Ok(rows
            .iter()
            .map(|r| {
                (
                    r.get::<uuid::Uuid, _>("id").to_string(),
                    r.get::<String, _>("object_key"),
                )
            })
            .collect())
    }
}

#[async_trait]
impl TitleBackfillRepo for PgTitleBackfillRepo {
    async fn page(
        &self,
        after: &str,
        source: Option<&str>,
        limit: i64,
    ) -> Result<Vec<BackfillRow>> {
        // Keyset paging on the UUID PK: `id > $1` (NULL $1 → from the start),
        // ordered by `id` for a stable, resumable scan. An optional `source` scopes
        // the sweep (e.g. only `openscore`). `after` is a UUID text; an unparseable
        // value (including "") means "from the start".
        //
        // Anti-clobber (change: add-catalog-metadata-editing): skip rows that carry
        // the manual-edit marker (`edited_by IS NOT NULL`) so this automated
        // metadata-refresh path never overwrites a moderator's correction. A score
        // shipped in the app keeps its names too (`included_at`).
        let after_uuid = uuid::Uuid::parse_str(after).ok();
        let rows = sqlx::query(
            "SELECT id, object_key, title, source_item_id, composer FROM music.catalog_scores \
             WHERE ($1::uuid IS NULL OR id > $1) \
               AND ($2::text IS NULL OR source = $2) \
               AND edited_by IS NULL AND included_at IS NULL \
             ORDER BY id ASC LIMIT $3",
        )
        .bind(after_uuid)
        .bind(source)
        .bind(limit)
        .fetch_all(&self.pool)
        .await
        .context("backfill page")?;
        Ok(rows
            .iter()
            .map(|r| BackfillRow {
                id: r.get::<uuid::Uuid, _>("id").to_string(),
                object_key: r.get("object_key"),
                title: r.get("title"),
                source_item_id: r.get("source_item_id"),
                composer: r.get("composer"),
            })
            .collect())
    }

    async fn update_title(&self, id: &str, update: &TitleUpdate) -> Result<()> {
        let uuid = uuid::Uuid::parse_str(id).context("backfill update: bad id")?;
        // Rewrite the display title AND its search key + work key together, so
        // `title`/`title_norm`/`work_key` stay mutually consistent (search matches
        // `title_norm`, never the display `title`).
        let mut tx = self.pool.begin().await.context("backfill update_title")?;
        sqlx::query(
            "UPDATE music.catalog_scores \
             SET title = $2, title_norm = $3, work_key = $4 \
             WHERE id = $1",
        )
        .bind(uuid)
        .bind(&update.title)
        .bind(&update.title_norm)
        .bind(&update.work_key)
        .execute(&mut *tx)
        .await
        .context("backfill update_title")?;
        refresh_search_text(&mut tx, uuid)
            .await
            .context("backfill update_title search text")?;
        tx.commit().await.context("backfill update_title")?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Ingestion can only ever persist a `pending` score: the INSERT hardcodes the
    /// `moderation_status` literal (never a bind), so no caller — regardless of
    /// licensing `confidence` — can auto-validate a crawled row (change:
    /// add-score-moderation-gating). This guards the D5 invariant without a DB; the
    /// end-to-end behaviour is covered by the integration/migration checks.
    #[test]
    fn catalog_insert_hardcodes_pending_moderation_status() {
        let sql = catalog_insert_sql();
        // The column is inserted, with the literal value — and there is no `$…`
        // bind that could carry a different status in.
        assert!(sql.contains("moderation_status"));
        assert!(sql.contains("'pending'"));
        assert!(
            !sql.contains("'accepted'") && !sql.contains("'rejected'"),
            "insert must never write accepted/rejected"
        );
    }

    use crate::catalog_search::SortKey;

    fn key(field: &str) -> SortKey {
        SortKey {
            field: field.into(),
            descending: true,
        }
    }

    /// The queue's default sort WIRES `needs_review` now that #2 supplies rating
    /// data: it emits a correlated re-review predicate over `score_ratings` as the
    /// primary key (a boolean — no bare non-integer constant that Postgres would
    /// reject in ORDER BY), carrying the default thresholds, with the other keys +
    /// the stable tiebreak following.
    #[test]
    fn order_by_wires_needs_review_flag_first() {
        let clause = order_by_clause(&[
            key("needs_review"),
            key("status_rank"),
            key("measure_count"),
            key("staff_count"),
        ]);
        // needs_review is now a real correlated predicate over the ratings table,
        // not a skipped no-op, and it leads the ORDER BY.
        assert!(
            clause.contains("music.score_ratings"),
            "needs_review must query the ratings table: {clause}"
        );
        assert!(
            clause.trim_start().starts_with("(("),
            "the re-review predicate must be the primary sort key: {clause}"
        );
        // Carries the default N/T thresholds (single source: RatingConfig::default).
        let cfg = crate::score_rating::RatingConfig::default();
        assert!(clause.contains(&format!(">= {}", cfg.min_count)));
        assert!(clause.contains(&format!("<= {}", cfg.review_threshold)));
        // No bare non-integer constant that Postgres would reject in ORDER BY.
        assert!(
            !clause.contains("false"),
            "must not emit `false` in ORDER BY: {clause}"
        );
        // The backed keys + the deterministic tiebreak are ordered as expected.
        assert!(clause.contains("moderation_status")); // status_rank → CASE
        assert!(clause.contains("measure_count DESC"));
        assert!(clause.contains("staff_count DESC"));
        assert!(clause.ends_with("title_norm ASC NULLS LAST, id ASC"));
    }

    fn params(text: &str, author: &str) -> CatalogSearchParams {
        CatalogSearchParams {
            text: SearchQuery::parse(text),
            author: SearchQuery::parse(author),
            ..Default::default()
        }
    }

    /// Browsing keeps the order it always had; a query ranks by relevance.
    #[test]
    fn relevance_only_ranks_when_something_was_typed() {
        assert_eq!(
            relevance_clause(&params("", ""), "true"),
            "title_norm ASC NULLS LAST, id ASC"
        );
        let clause = relevance_clause(&params("elise", ""), "EXACT");
        assert!(clause.starts_with("(EXACT) DESC, GREATEST("));
        assert!(clause.ends_with("title_norm ASC NULLS LAST, id ASC"));
        let author_only = relevance_clause(&params("", "bach"), "EXACT");
        assert!(!author_only.contains("similarity"));
    }

    /// The words are bound after the fixed binds, in order, never inlined.
    #[test]
    fn words_are_bound_and_only_long_ones_tolerate_a_typo() {
        let mut binds = Vec::new();
        let m = word_match(
            &SearchQuery::parse("nocturne op 9"),
            "search_text",
            &mut binds,
        );
        assert_eq!(binds, ["%nocturne%", "nocturne", "% op%", "% 9 %"]);
        assert_eq!(
            m.matches,
            "true AND (search_text LIKE $23::text OR $24::text <% search_text) \
             AND search_text LIKE $25::text AND search_text LIKE $26::text"
        );
        assert!(!m.exact.contains("<%"));
        assert_eq!(
            word_match(&SearchQuery::parse("%"), "search_text", &mut binds).matches,
            "false"
        );
    }
}
