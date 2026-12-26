-- The final standings of a season, one archive per instrument (change:
-- split-music-season-leaderboards).
--
-- `all` is the common archive, the only one that existed: every row already here
-- is one, and so is a row written by a version that does not know the column.
-- `keyboard` and `percussion` rows come from the end-of-season job and, for the
-- seasons closed before this change, from the `backfill-season-archives` pass.
--
-- A player now has up to THREE rows per (season, mode): every query on this table
-- must name an instrument, or it counts them several times.

ALTER TABLE music.global_season_snapshots
    ADD COLUMN IF NOT EXISTS instrument TEXT NOT NULL DEFAULT 'all'
        CHECK (instrument IN ('all', 'keyboard', 'percussion'));

ALTER TABLE music.global_season_snapshots
    DROP CONSTRAINT IF EXISTS global_season_snapshots_pkey;

ALTER TABLE music.global_season_snapshots
    ADD CONSTRAINT global_season_snapshots_pkey
        PRIMARY KEY (season_id, mode, instrument, user_id);
