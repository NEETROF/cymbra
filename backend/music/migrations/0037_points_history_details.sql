-- music module — the points history says how well a piece was played (change:
-- extend-music-list-details).
--
-- The score of the run (0..100) that earned a `performance` award, kept on the movement
-- because old play sessions lose their detail. NULL = none known: every movement
-- written before this migration, and every movement that is not about a scored run.
--
-- The piece a `practice` award was earned on needs no new column: it is written in the
-- existing `piece_id` from now on, and stays NULL on older movements.
ALTER TABLE music.curation_points ADD COLUMN IF NOT EXISTS score_pct REAL;
