-- Pieces of the public catalogue filed in a player's collections (change:
-- restyle-music-app).
--
-- A table of its own, next to `user_score_collection_items`: both keep a real foreign
-- key, so deleting a collection or a catalogue piece drops the filing and nothing else.
-- It names no user: the owner is the collection's, and an erasure cascades through it.
CREATE TABLE IF NOT EXISTS music.user_collection_catalog_items (
    collection_id UUID        NOT NULL
        REFERENCES music.user_score_collections (id) ON DELETE CASCADE,
    catalog_id    UUID        NOT NULL
        REFERENCES music.catalog_scores (id) ON DELETE CASCADE,
    added_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (collection_id, catalog_id)   -- idempotent filing
);

-- The cascade of a deleted catalogue piece.
CREATE INDEX IF NOT EXISTS user_collection_catalog_items_catalog_idx
    ON music.user_collection_catalog_items (catalog_id);
