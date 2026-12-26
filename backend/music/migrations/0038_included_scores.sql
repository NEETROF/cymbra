-- music module — catalogue scores shipped inside the app (change:
-- include-catalogue-scores-in-music).
--
-- The app carries a copy of a few catalogue scores under their catalogue id, so
-- such a score must not disappear, be hidden or change its file while a released
-- version ships it. `included_at` is the mark. The server refuses those actions
-- with a message; the rules below refuse them for everyone else (a manual command,
-- a maintenance script), which the server cannot see.
--
-- Names, composer, level and every derived column stay editable.

ALTER TABLE music.catalog_scores ADD COLUMN IF NOT EXISTS included_at TIMESTAMPTZ; -- NULL = not included

-- A marked score is always visible.
ALTER TABLE music.catalog_scores DROP CONSTRAINT IF EXISTS catalog_scores_included_accepted_check;
ALTER TABLE music.catalog_scores ADD CONSTRAINT catalog_scores_included_accepted_check
    CHECK (included_at IS NULL OR moderation_status = 'accepted');

-- A marked row cannot be deleted, and its file cannot be replaced. Lifting the mark
-- comes first, in its own statement: an UPDATE that does both is refused too.
CREATE OR REPLACE FUNCTION music.protect_included_score() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'TRUNCATE' THEN
        IF EXISTS (SELECT 1 FROM music.catalog_scores WHERE included_at IS NOT NULL) THEN
            RAISE EXCEPTION 'included_in_app: the catalogue holds scores shipped in the app'
                USING ERRCODE = 'restrict_violation';
        END IF;
        RETURN NULL;
    END IF;
    RAISE EXCEPTION 'included_in_app: score % is shipped in the app; lift the mark first', OLD.id
        USING ERRCODE = 'restrict_violation';
END;
$$;

DROP TRIGGER IF EXISTS catalog_scores_included_delete ON music.catalog_scores;
CREATE TRIGGER catalog_scores_included_delete
    BEFORE DELETE ON music.catalog_scores
    FOR EACH ROW WHEN (OLD.included_at IS NOT NULL)
    EXECUTE FUNCTION music.protect_included_score();

DROP TRIGGER IF EXISTS catalog_scores_included_file ON music.catalog_scores;
CREATE TRIGGER catalog_scores_included_file
    BEFORE UPDATE ON music.catalog_scores
    FOR EACH ROW WHEN (OLD.included_at IS NOT NULL
        AND (NEW.id, NEW.sha256, NEW.object_key) IS DISTINCT FROM (OLD.id, OLD.sha256, OLD.object_key))
    EXECUTE FUNCTION music.protect_included_score();

DROP TRIGGER IF EXISTS catalog_scores_included_truncate ON music.catalog_scores;
CREATE TRIGGER catalog_scores_included_truncate
    BEFORE TRUNCATE ON music.catalog_scores
    FOR EACH STATEMENT EXECUTE FUNCTION music.protect_included_score();

-- Append-only audit log: who marked a score, who lifted the mark and why, and every
-- moderation decision (the row itself only keeps the last one). No foreign key: the
-- record outlives a score deleted after its mark was lifted.
CREATE TABLE IF NOT EXISTS music.catalog_score_log (
    id               BIGSERIAL   PRIMARY KEY,
    catalog_score_id UUID        NOT NULL,
    actor            UUID        NOT NULL,           -- moderator/admin users.id
    action           TEXT        NOT NULL
        CHECK (action IN ('included', 'released', 'pending', 'accepted', 'rejected')),
    reason           TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (action <> 'released' OR length(btrim(reason)) > 0)
);
CREATE INDEX IF NOT EXISTS catalog_score_log_score_idx
    ON music.catalog_score_log (catalog_score_id, created_at);
