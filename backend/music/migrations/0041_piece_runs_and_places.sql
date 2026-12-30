-- What each finished run counts for, and the pieces in progress (change:
-- add-music-practice-places).
--
-- `piece_runs` has one light row per finished run, scored or with part of the kit
-- muted, keyed by the client's session id: a resent run is a no-op. It is never
-- pruned, unlike `play_sessions.session_result`, so no best score is ever lost.
--
-- `practice_places` has one row per piece that took or left a place. The device
-- decides; the latest change of a piece wins.
CREATE TABLE IF NOT EXISTS music.piece_runs (
    session_id   UUID        PRIMARY KEY,
    user_id      UUID        NOT NULL,  -- caller's AuthIdentity.user_id; no cross-schema FK
    score_id     TEXT        NOT NULL,  -- as in play_sessions
    played_at    TIMESTAMPTZ NOT NULL,
    score        REAL        NOT NULL,  -- 0..100
    way          TEXT        NOT NULL CHECK (way IN ('whole', 'right_hand', 'left_hand', 'part_of_kit')),
    muted        TEXT[]      NOT NULL DEFAULT '{}',   -- the kit pieces left out
    at_speed     BOOLEAN     NOT NULL DEFAULT false,  -- normal speed or faster
    without_wait BOOLEAN     NOT NULL DEFAULT false,  -- Wait Mode off throughout
    one_handed   BOOLEAN     NOT NULL DEFAULT false   -- nothing written for a second hand
);

CREATE INDEX IF NOT EXISTS piece_runs_user_idx ON music.piece_runs (user_id, score_id, played_at);

CREATE TABLE IF NOT EXISTS music.practice_places (
    user_id    UUID        NOT NULL,  -- caller's AuthIdentity.user_id; no cross-schema FK
    score_id   TEXT        NOT NULL,
    held       BOOLEAN     NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL,
    started_at TIMESTAMPTZ,           -- null: chosen on the home, not played yet
    PRIMARY KEY (user_id, score_id)
);

-- The runs of before. One whose detail was pruned counts as whole, never for
-- "Mastered": neither its hands nor its speed is known.
INSERT INTO music.piece_runs (session_id, user_id, score_id, played_at, score, way, at_speed, without_wait)
SELECT id, user_id, score_id, played_at, overall_sync_pct,
       CASE session_result->>'hands'
           WHEN 'right' THEN 'right_hand'
           WHEN 'left' THEN 'left_hand'
           ELSE 'whole'
       END,
       CASE WHEN jsonb_typeof(session_result->'speed') = 'number'
            THEN (session_result->>'speed')::float8 >= 0.995 ELSE false END,
       coalesce(session_result->'waitOnsetCount' = '0'::jsonb, false)
FROM music.play_sessions
WHERE score_id IS NOT NULL
ON CONFLICT (session_id) DO NOTHING;
