-- music module — catalogue names in the app's languages, and the text the search
-- reads (change: localize-music-catalog-names).
--
-- 1. `catalog_score_names`: an optional title and composer per score and language.
--    The original `title`/`composer` on `catalog_scores` are never touched by it.
-- 2. `search_text` / `composer_search_text`: every title and composer of a score, in
--    every language, folded by `cymbra_musicxml_core::search_text`. Stored, so one
--    index covers a query that mixes title and composer words. Every write path
--    rebuilds them in its own transaction.
--
-- Existing rows are filled here in SQL so they never disappear from search. SQL only
-- approximates the Rust folding; the `rebuild-catalog-search` command aligns them.
--
-- `pg_trgm`/`unaccent` are installed by OPS, see 0004.

CREATE TABLE IF NOT EXISTS music.catalog_score_names (
    catalog_score_id UUID NOT NULL REFERENCES music.catalog_scores (id) ON DELETE CASCADE,
    lang             TEXT NOT NULL CHECK (lang IN ('en', 'fr', 'es', 'it')),
    title            TEXT,
    composer         TEXT,
    title_norm       TEXT,          -- folded title, to rank the closest one first
    PRIMARY KEY (catalog_score_id, lang),
    CHECK (title IS NOT NULL OR composer IS NOT NULL)
);

ALTER TABLE music.catalog_scores
    ADD COLUMN IF NOT EXISTS search_text          TEXT NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS composer_search_text TEXT NOT NULL DEFAULT '';

UPDATE music.catalog_scores
   SET search_text = ' ' || btrim(regexp_replace(regexp_replace(regexp_replace(
           lower(unaccent(concat_ws(' ', title, composer))),
           '[^[:alnum:]]+', ' ', 'g'),
           '([[:alpha:]])([0-9])', '\1 \2', 'g'),
           '\mopus\M', 'op', 'g')) || ' ',
       composer_search_text = ' ' || btrim(regexp_replace(
           lower(unaccent(coalesce(composer, ''))),
           '[^[:alnum:]]+', ' ', 'g')) || ' ';

CREATE INDEX IF NOT EXISTS catalog_scores_search_text_trgm_idx
    ON music.catalog_scores USING gin (search_text gin_trgm_ops);
CREATE INDEX IF NOT EXISTS catalog_scores_composer_search_text_trgm_idx
    ON music.catalog_scores USING gin (composer_search_text gin_trgm_ops);

-- The audit trail also names a translated field, e.g. `title.fr`.
ALTER TABLE music.catalog_edits DROP CONSTRAINT IF EXISTS catalog_edits_field_check;
ALTER TABLE music.catalog_edits ADD CONSTRAINT catalog_edits_field_check
    CHECK (field ~ '^(title|composer)(\.(en|fr|es|it))?$' OR field IN ('arranger', 'level'));
