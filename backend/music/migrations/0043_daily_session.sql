-- Today's session, the same on every device of an account (change:
-- add-music-daily-session).
--
-- `daily_activities` has one row per activity done on a day of the player: a lesson
-- finished, a piece in progress played to the end, an exercise done again. The day
-- is the player's own (`local_day`), as for the practice streak.
--
-- `daily_goals` has how many activities make a day for the player. The latest
-- change wins.
CREATE TABLE IF NOT EXISTS music.daily_activities (
    user_id   UUID        NOT NULL,  -- caller's AuthIdentity.user_id; no cross-schema FK
    local_day DATE        NOT NULL,
    kind      TEXT        NOT NULL CHECK (kind IN ('lesson', 'piece', 'review')),
    item_id   TEXT        NOT NULL,  -- the course, or the piece as in play_sessions.score_id
    done_at   TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (user_id, local_day, kind, item_id)
);

CREATE TABLE IF NOT EXISTS music.daily_goals (
    user_id    UUID        PRIMARY KEY,  -- caller's AuthIdentity.user_id; no cross-schema FK
    activities SMALLINT    NOT NULL CHECK (activities BETWEEN 1 AND 3),
    changed_at TIMESTAMPTZ NOT NULL
);
