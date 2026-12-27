-- The mark left by a Music-only erasure (change: add-music-data-erasure).
--
-- One row per player who erased their Music data: the server time, in epoch
-- milliseconds. Sessions dated at or before it are acknowledged and ignored, and a
-- device that has not seen it empties itself before sending anything. It never moves
-- back. The account deletion removes the row with the rest.
CREATE TABLE IF NOT EXISTS music.data_erasures (
    user_id   UUID   PRIMARY KEY,   -- caller's AuthIdentity.user_id; no cross-schema FK
    erased_at BIGINT NOT NULL
);
