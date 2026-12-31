-- Where the learning path starts for a player, on every device of the account
-- (change: add-music-placement-test). The latest answer wins.
CREATE TABLE IF NOT EXISTS music.path_placements (
    user_id   UUID        PRIMARY KEY,  -- caller's AuthIdentity.user_id; no cross-schema FK
    lesson_id TEXT        NOT NULL,     -- first lesson to take; empty: the first one, without a test
    placed_at TIMESTAMPTZ NOT NULL
);
