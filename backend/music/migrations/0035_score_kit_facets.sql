-- music module — the kit a drum score needs, for the catalogue filters (change:
-- extend-music-catalogue-filters).
--
-- Written at ingestion. NULL = unknown: a score for another instrument, a drum score
-- with a sound that cannot be resolved, or a row stored before this migration (until
-- `backfill-opening-notes`, which completes these columns too, has run).
ALTER TABLE music.catalog_scores
    ADD COLUMN IF NOT EXISTS kit_pieces      SMALLINT,
    ADD COLUMN IF NOT EXISTS has_open_hi_hat BOOLEAN;
ALTER TABLE music.user_scores
    ADD COLUMN IF NOT EXISTS kit_pieces      SMALLINT,
    ADD COLUMN IF NOT EXISTS has_open_hi_hat BOOLEAN;
