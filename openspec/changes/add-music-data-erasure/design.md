# Design

## Context

Lingua already has this feature (`add-lingua-privacy-controls`): an erasure in one transaction, a mark, and
clients that read the mark before they push. Music follows the same pattern. It differs in three ways: some
rows own stored files, some data is attached to the public catalogue, and course completions carry no date.

## Decisions

### D1. One list, in the module that owns the tables

`cymbra_music::erasure` declares how each Music table that names a user is treated: rows deleted, rows
deleted with their stored files, user column emptied, or kept with a reason. The erasure and the account
purge both run it inside their own transaction. The worker already depends on `cymbra-music`, so no new
dependency is needed.

A test without a database reads the migrations and lists every UUID column that can name a user
(`user_id`, `owner_id`, `reporter_id`, `editor`, `actor`, `*_by`, `admin_id`). A column missing from the list
fails it. The older guard searched the worker's text for a table name, and a table named in a comment passed.

### D2. What is erased

| Data | Tables | Treatment |
|---|---|---|
| Play and practice sessions, streak, courses | `play_sessions`, `practice_sessions`, `practice_streaks`, `course_progress` | deleted |
| Rankings | `leaderboard_bests`, `global_season_bests`, `global_season_snapshots` | deleted, past seasons included |
| Points, unlocked rewards, badges | `curation_points`, `curation_grants` | deleted |
| Ratings and engagement | `score_ratings`, `score_engagements` | deleted |
| Library, collections | `user_library`, `user_score_collections` (items cascade) | deleted |
| Private scores and sounds | `user_scores`, `user_soundfonts` | deleted, one cleanup job per stored file |
| Offline secret, daily access | `offline_cache_secrets`, `catalog_day_access` | deleted |
| Reports made by the player | `content_reports.reporter_id` | emptied, the report stays |

Scores and sounds live in two stores, so each table names its own cleanup job. The job is queued in the same
transaction as the delete.

### D3. What is kept, and why

| Data | Reason |
|---|---|
| Catalogue scores and sounds, `proposed_by`, `uploaded_by` | Product decision: what is published stays online, attributed as today. Its files are copies, separate from the private ones. |
| `user_score_takedowns` | Recognises a removed file by its fingerprint. Erasing it would let content removed for a rights holder come back. |
| Moderator columns and logs (`reviewed_by`, `edited_by`, `catalog_edits.editor`, `catalog_score_log.actor`, `admin_id`) | Record of moderation work on public content, not the player's use of Music. |
| `score_consensus_settlements` | Names no user. |

Deleting the ratings changes the average of a catalogue score by one vote. Settled agreements are not
recomputed.

### D4. The mark

`music.data_erasures(user_id, erased_at)` holds the server time in milliseconds. It never moves back, so a
repeated erasure is safe. The Music-only erasure writes it; the account deletion removes it.

- **Play and practice sessions** carry the time they ended. At or before the mark they are acknowledged and
  ignored: no session, points, streak or engagement. The acknowledgement empties the queue of an old app.
- **Course completions** carry no time. The request gains `known_erased_at`, the mark the device has seen. When
  the account has a mark and the device has not seen it, the completion is acknowledged and ignored.

Consequence: an app installed before this change records no course completion on the server after an erasure,
until it is updated. It keeps them locally. The alternative would let it restore every erased course.

### D5. Devices

A single gate reads `GetDataState` before anything is sent (queued sessions, courses, imported sounds) and at
launch, sign-in and return to the foreground. When the mark is newer than the one stored on the device, the
device empties its Music data first, then stores the mark. A session dated after a wipe is always newer than
the mark, even with a slow device clock.

- A server that does not know the call has never erased anything: the device continues as before.
- Any other failure: nothing is sent and nothing is emptied; the next contact tries again.
- The device that asks for the erasure empties itself only after the server has answered.

**Emptied on the device**: queued sessions, favourites index, courses, last result, practice settings, notices
already seen, imported sounds, offline scores and their secret. **Kept**: session, language, theme, player
preferences, calibration, drum mapping, audio and MIDI choices, usage consent, and the queued sessions of
another account of the same device.

A sync that was under way when the device was emptied drops its result. The account deletion empties the
device the same way, once the server has confirmed.

Every provider that shows Music data watches one counter that the wipe increases, so screens show the emptied
state without a restart.

## Risks and limits

- A private sound that was never uploaded may be sent by an old app after the erasure. The server cannot
  tell it from a new import.
- A session being stored at the very moment of the erasure can survive it. The window is a few milliseconds,
  and a second erasure removes it. Lingua accepts the same.
- Courses and imported sounds belong to the device, not to an account. A player who erased their data and
  signs in on a device that never saw the erasure empties it, lessons done there as a guest included.
- Files are removed by jobs, shortly after the rows. No one can reach them once the rows are gone.

## Deployment

The migration is additive. The server must be deployed before the app that uses it; until then the action
shows its failure message and erases nothing.
