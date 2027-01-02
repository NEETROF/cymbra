# Design

## Context

Courses are a client-owned, forward-compatible block format stored opaquely server-side
(`music.courses.content`), run by `LessonPlayerScreen`, with completion recorded in
`music.course_progress` (`completed_at`, `play_count`). The score player is opened through
`openScore(context, ref, entry)`, which pre-loads the notation then pushes `PlayerScreen`;
its settings come from `PlayerPreferences` (persisted) and the pre-play setup modal; a
scored run ends in `SessionResult` (overall sync %, per-mode sub-scores, verdict counts) and
the summary modal (replay / retry / close). The `score` block already exists in the format
for *embedded excerpts*; it is not a full piece with a bar to clear. See proposal.md — Why.

## Goals / Non-Goals

**Goals:**
- One block that bridges a lesson to the real player, with imposed settings and an outcome.
- Chains of steps authorable in JSON with no new code per step.
- Passed / best persisted like completion, cross-device, idempotent, never blocking.
- The player stays one player: lesson context is an override layer, not a fork.

**Non-Goals:**
- No locking: a visited step still lets the learner continue (the path guides, it never
  locks — the existing design rule).
- No stars and no best score outside the lesson.
- No celebration visuals beyond the existing lesson celebration
  (`add-music-motion-and-celebrations`).
- No drum piece lessons; the block is instrument-scoped to keyboard like `playKey`.
- No new audio preview; the lesson shows the piece's title, not an audition.

## Decisions

### D1 — A new `piece` block rather than extending `score`
Alternatives: add `playable: full` and a threshold to the `score` block.
Chosen: a distinct `piece` type. `score` embeds an excerpt rendered inside the lesson;
`piece` leaves the lesson for the full player and comes back with a result. Different
gate, different rendering, different persistence — one type doing both would be two blocks
wearing one name. Older apps skip the unknown type, which is exactly the forward-compatible
behaviour the format promises.

Block shape (all keys client-owned):
`{ "type": "piece", "score": {"bundled": "ode-to-joy"} | {"catalog": "<id>"},
"hands": "right"|"left"|"both", "speed": 0.5, "waitMode": true, "metronome": false,
"readingAid": "name", "passPct": 60, "opening": "<first notes>", "title": {…},
"prompt": {en,fr,es,it} }`. `opening` is only for a left-hand step, whose first notes the
catalogue does not know.

### D2 — Imposed settings are a per-run override, never written to preferences
Alternatives: write the lesson's settings into `PlayerPreferences` then restore.
Chosen: `PlayerNotifier` accepts a `LessonContext` when the run is opened from a `piece`
block; it seeds the run from the context instead of the preferences, and the first settings
and the tour are skipped. The settings say the hand, the speed and the waiting under "Chosen
by the lesson" and offer neither them nor a passage. The metronome, the names of the notes and
the view (the staff at first, as a lesson is about reading) can change for the run. Nothing is
persisted, so a crash mid-lesson cannot leave the player's own settings changed.

### D3 — The outcome is the existing `SessionResult`, judged in the lesson
Alternatives: a new scoring path inside the lesson player.
Chosen: the player hands the `SessionResult` to the lesson context, which judges the score the
player reads (a whole percentage) against `passPct`, then shows its own end page: the goal, the
first measures with the missed notes in red, and the way back. The main action goes on when the
goal is reached and plays again when it is not. The result is not kept as a session and not
sent to the rankings; the practice is recorded without naming a piece, so that the day counts
for the streak and no place is taken.

### D4 — Passed / best are additive columns, recorded by their own RPC
`course_progress` gains `passed_at timestamptz` and `best_sync_pct real`. A new
`RecordCoursePieceResult(course_id, passed, sync_pct)` RPC writes them — not extra fields
on `RecordCourseCompletion`, whose every call sets `completed_at` and bumps the play
count: a piece run mid-lesson must do neither. The client judges `passed` against the
step's threshold (the block is client-owned content); the server keeps `passed_at` once
(first pass) and `best_sync_pct` monotonic (greatest wins) so devices reconcile without
ordering. `CourseProgress` gains `int64 passed_at_ms` (0 = never) and `optional float
best_sync_pct`. As a completion does, the call names the last erasure of Music data the device
has applied: a result from a device that missed one is acknowledged and ignored. A row may now exist before any completion (`completed_at` NULL).

### D5 — Content rule: every unit closes with a piece lesson that fits what was taught
The bundled Ode to Joy carries eighths and two accidentals and the bundled Twinkle is a
73-bar set of variations, so neither fits an early unit. Four short traditional tunes are
authored as two-staff MusicXML (right hand on staff 1, a whole-note left hand on staff 2):
unit 1 → Au clair de la lune, right hand (C4–G4, quarters/halves/wholes); unit 2 → Mary
Had a Little Lamb with its rests, then with the metronome; unit 3 → a simple Twinkle
(C4–A4); unit 4 → Au clair de la lune, left hand then both; unit 5 → Frère Jacques
(eighths) both hands; unit 6 → Ode to Joy (its accidentals); unit 7 → the Minuet in G
(key signature, 3/4, eighths). The goal is 60 % everywhere, as for a place in the rest of the app. The corpus test scans each referenced
MusicXML — figures, dots, rests, accidentals, key signature, clef and range, per the
hands the step imposes — against a per-unit table of what has been taught, so a
mis-filed piece fails the test, not the learner.

### D6 — Offline
The four added tunes and the two bundled pieces are in the app, so the shipped lessons work
offline. A `piece` step on a catalogue piece whose score is not on the device says so when it
is opened and offers to go on; nothing in the lesson blocks on the network.

### D7 — Each piece step keeps its own standing on the device
Found while dogfooding: a closing lesson chains two piece steps on one tune (slowly in
Wait Mode, then in rhythm), and the second step showed "passed, 99 %" before it was
played — the step read the course-level best. Each step's best is now kept on the device
under `<course>#<step index>`; a step shows its own record, or — when it is the lesson's
only piece step — the course-level one, which is what syncs across devices. The server
keeps the course-level aggregate unchanged (first pass, greatest best).

## Risks / Trade-offs

- [The player's many entry points assume preferences] → the lesson context is read in
  exactly one place (run seeding) and tested for every setting it imposes; each setter
  refuses what the lesson chose.
- [Catalogue pieces can be moderated away or re-ingested] → `scoreRef.catalog` resolves at
  open time; a missing piece degrades to a visited step with a localized message, and the
  corpus test runs against the seeded catalogue ids.
- [A threshold judged on Wait-Mode reaction % may feel easy] → the chain's last step is
  always free-run at full tempo; authors are told so in the content README.
- [`buf breaking` and old clients] → fields are additive with new numbers; an old client
  ignores them and keeps recording plain completion.

## Migration Plan

Deploy backend first (migration + RPC fields, backward compatible), then seed the new
content, then release the app. Rollback: unpublish the piece lessons (status) — older and
newer apps both keep working; columns stay.

## Drawings

Approved drawings 442 to 455 in `design/music`, each on a phone, a tablet and a computer, in both
themes: `Refonte-lecon-morceau-avant`, `-pendant`, `-reglages`, `-reussi`, `-presque`, `-deja` and
`Refonte-parcours-morceau`. They replace the first wireframes.

Not drawn, and built from the drawn page: the sentence of a piece that cannot be opened, and the step
after a run under the goal (its goal, *Play again* and *Next*).
