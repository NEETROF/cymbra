# Design

## Context

- `catalog_scores` holds one `title` and one `composer`, plus `title_norm` and `composer_norm`
  (accents and case removed). The query is
  `title_norm ILIKE '%query%' OR composer_norm ILIKE '%query%'`: one block, one column at a time.
  Trigram similarity only ranks; it never lets a misspelt query match.
- The crawler falls back to the source's title for display, but derives `title_norm` and `work_key`
  from the file's own title only.
- The app changes language without restarting, and keeps favourites readable offline.
- The catalogue has on the order of 145,000 rows (August 2026 figure, to be confirmed), and the
  search runs as the user types.

## Goals / Non-Goals

**Goals:** find a piece in any of the four languages; show it in the player's language; correct a
wrong translation without a release; leave installed apps working.

**Non-Goals:**
- Translating at runtime or with an online service. Names come from a reviewed list.
- Translating the player's own uploads.
- Publishing or accepting scores, and removing the rating screen: separate decisions.
- Alternative names beyond one title and one composer per language.
- Localising Discord posts and notifications, which keep the original title.
- Changing the browse order (empty query), which stays on the original title.

## Decisions

### D1. One row per score and language

Table `music.catalog_score_names (catalog_score_id, lang, title, composer)`, primary key
`(catalog_score_id, lang)`, `lang` limited to `en`, `fr`, `es`, `it`, deleted with its score. `title`
and `composer` are each optional. The original `title` and `composer` stay untouched.

*Alternatives:* eight columns on `catalog_scores` (a migration per new language); a separate composer
table (cleaner, but the catalogue holds around 200 spellings of "Bach", so it would first require
merging composers, which is another project).

### D2. The API sends every language; the app chooses

`CatalogHit` gains `repeated CatalogLocalizedName localized_names` (`lang`, `title`, `composer`).
The choice is made in one place in the app, separately for title and composer: app language, then
English, then the original. Changing language needs no new request, and offline favourites follow it
too. The cost is a few hundred bytes per result, on pages of 20.

*Alternative:* sending the language in the request. Smaller, but a language change would leave loaded
lists and offline favourites in the old language.

### D3. A stored search text, built in Rust

Two columns on `catalog_scores`: `search_text` (all titles and composers, all languages, originals
included) and `composer_search_text`. Both come from one function in `crates/musicxml-core`, also
used on the query: accents and case removed, punctuation turned into spaces, `œ/æ/ø/ß/ł` expanded,
`opus` reduced to `op`, and number markers (`no`, `nº`, `n°`, `numéro`) dropped. Duplicate words are
stored once, with a space on each side so that whole words can be matched.

`normalize_text` is not changed: `work_key` depends on it, and altering it would regroup the
catalogue. Every write path (crawler ingest, proposal, edit, import) rebuilds the two columns in the
same transaction as the names.

*Alternative:* joining the names table in the search query. The join would run on every keystroke and
could not use a single index over title and composer.

### D4. How a query matches

The query is split into words, and **every** word must match, in any order:

- a number must equal a whole word, so "op 9" does not return Op. 29;
- another word matches as a part of a word, which keeps search-as-you-type working; one or two
  letters match only the beginning of a word, so that "op" is not found in "Chopin";
- a word of four letters or more also matches with a small typo (`pg_trgm` word similarity of at
  least 0.5);
- link words of the four languages ("de", "la", "of", "di"…) are ignored when other words remain.

`%` and `_` typed by the player are treated as text. The number of words is capped at 8.

### D5. Ranking

Scores matching without needing the typo tolerance come first, then the closest title in any
language, then the present `(title_norm, id)` order, which keeps paging stable. An explicit
back-office sort still wins. An empty query is unchanged.

### D6. Existing rows never disappear from search

The migration fills both columns in SQL from the present title and composer, as migration 0004 did
for `composer_norm`, so search works as soon as it is applied. A maintenance command then rebuilds
them with the Rust function and repairs rows that have a title but no `title_norm`. It is idempotent
and has a dry run.

### D7. Import

`import_catalog_names --file <csv> [--apply]`, in `backend/music/src/bin`. Rows are matched by
`source` and `source_item_id`. The default is a dry run reporting matched, unmatched, filled and
skipped rows. It fills missing languages only, writes nothing else, and never touches the moderation
status. Because it only fills gaps, it is also safe on rows marked as manually edited. The list is
passed by path and is not committed: the repository is public and the list includes scores still
under review.

### D8. Back office

`UpdateCatalogScoreRequest` gains the localized names to change. The form shows the original and the
four languages; clearing a field restores the fallback. The audit field name carries the language,
for example `title.fr`. Reading them uses `CatalogHit`, so no new RPC is needed.

### D9. The app's own uploads

Uploads are filtered inside the app. The same word rules are written in Dart, without typo tolerance:
a private library is small. A shared table of cases, run by both the Rust and Dart tests, keeps the
two from drifting.

## Risks / Trade-offs

- **[Slower search on every keystroke]** → trigram index on both columns; measured on a real Postgres
  with 150,000 rows before merge, target under 100 ms at the 95th percentile.
- **[Typo tolerance returns too much]** → exact matches first; four-letter minimum; threshold tested
  against a fixed list of real queries.
- **[A translation is wrong]** → reviewed before import, correctable in the back office, original
  always kept and searchable.
- **[Few scores translated at first]** → English then original fallback; no empty title.
- **[SQL and Rust texts differ slightly before the rebuild]** → results stay at least as good as
  today; the rebuild is part of the rollout.

## Measurements

Postgres 16 in a local container, 150,000 real PDMX titles, 27 queries from one letter to eight
words, ten runs each, timed at the repository (search, count and names):

| Published scores | Median | 95th percentile | Slowest query |
|---|---|---|---|
| 1,975 of 150,000 (a player's search) | 5 ms | 8.5 ms | 9 ms |
| all 150,000 (upper bound, back office) | 8 ms | 154 ms | "the", 168 ms |

In the second case only the queries matching more than 30,000 rows exceed 100 ms: an empty query
(unchanged by this work, 125 ms), one letter, or "the". The word conditions use a bitmap scan of
`catalog_scores_search_text_trgm_idx`. The migration takes about 8 seconds on 150,000 rows.

## Migration Plan

1. Deploy the backend: the migration runs and installed apps get the better search.
2. Run the rebuild command, dry run first.
3. Import the reviewed list, dry run first.
4. Release the app that displays the translated names.

To go back, redeploy the previous image: it ignores the new table and columns.

## Open Questions

None blocking. The reviewed list is still being checked by the product owner; the feature works
without it.
