-- music module — the first notes of a score, as one short line of text, for the cards
-- of the lists (change: add-music-opening-notes).
--
-- Written at ingestion. NULL = none known: a row stored before this migration (until
-- `backfill-opening-notes` has run) or a score whose opening cannot be told exactly.
ALTER TABLE music.catalog_scores ADD COLUMN IF NOT EXISTS opening_notes TEXT;
ALTER TABLE music.user_scores    ADD COLUMN IF NOT EXISTS opening_notes TEXT;
