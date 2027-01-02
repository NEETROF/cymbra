# Proposal

## Why

The learning path teaches reading, rhythm and the ear in 42 lessons, but it never makes
the learner **play a piece**. The lesson player and the score player are two worlds: a
learner finishes "Do, ré, mi" and is left to find a score in the library on their own, with
no suggested piece, no imposed hand or tempo, and no bar to clear. Every piano-learning app
people compare Cymbra to closes each notion with a target piece — right hand, left hand,
hands together, tempo up. This change adds that missing step as one new block in the
existing course format, so the path finally leads to the keyboard.

## What Changes

- **A `piece` lesson block.** A course block that opens the **existing score player** on a
  catalogue or bundled piece with **imposed settings** — hands (right / left / both),
  playback speed, Wait Mode on or off — and a **goal** (overall synchronisation percentage,
  default 60 %). When the run ends, the player returns to the lesson with the result. A goal
  that is missed never traps the learner: playing again and going on are both offered.
- **Staged chains are authored, not coded.** A lesson closes a notion with a sequence of
  `piece` blocks on the same score: slowly at 50 % speed while the piano waits for each note,
  then in time without waiting. The chain is content; the block only needs per-step hands,
  speed and gating.
- **Passed state is persisted across devices.** The per-course progress record gains a
  *passed* timestamp and the *best synchronisation* reached on the course's piece steps,
  recorded through a dedicated `RecordCoursePieceResult` call (first pass wins, the best
  only rises, and a run never counts as a lesson completion).
- **The player knows it is in a lesson.** The first settings and the guided tour are not
  shown, only the hand asked for is drawn, the heading says "Lesson", and the settings say
  what the lesson chose without offering it. The metronome and the names of the notes stay
  free for that run. The player's own preferences are untouched.
- **A lesson is not a piece the player practises.** A run of a lesson takes none of the three
  places, enters no ranking, gives no points and asks for no rating.
- **Repertoire content.** Each of the seven solfège units ends with a piece lesson that uses
  only the notions taught so far, drawn from the bundled scores and the public catalogue's
  redistributable pieces (licence-filtered at ingest). Six pieces over the seven units.
- **Forward-compatible by construction.** Older apps skip an unknown `piece` block, so the
  content can be published before every client is updated.

## Capabilities

### New Capabilities
- `music-piece-lessons`: the `piece` block and its imposed settings, the success threshold
  and the passed / visited outcome, the player's lesson context, the cross-device passed
  record, and the repertoire-content rule for the path.

### Modified Capabilities
- `notation-courses`: gains the `piece` block (the player opens a piece with imposed settings
  and reports the outcome).

## Impact

Products: **Music only**. Consumed, not new: the score player and its scoring, Wait Mode,
hand selection, speed and metronome, the reading aid, the offline score cache, the catalogue
licence filtering, the course manifest format and its server storage, course progress.
New: one block type, a lesson context in the player, two additive fields on the course
progress contract, the repertoire content.

- Flutter: `courses/course_manifest.dart` (`PieceBlock`), a `widgets/piece_block_view.dart`,
  `screens/player_screen.dart` (lesson context), `widgets/lesson_run_summary.dart` (the end
  of a run in a lesson), `state/player_notifier.dart`
  (per-run imposed settings), `state/course_completion_notifier.dart` (passed + best).
- Backend: `music.course_progress` gains `passed_at` and `best_sync_pct`; a new
  `RecordCoursePieceResult` RPC records a run (completion keeps its own RPC, so a run never
  bumps the lesson's play count), and `CourseProgress` gains `passed_at_ms` and
  `best_sync_pct` — **additive**, `buf breaking` passes.
- Content: `backend/content/courses/*.json` gains seven closing piece lessons; the seed
  script regenerates `seed_courses.sql`. Four short traditional tunes are added to the
  bundled scores (Au clair de la lune, Mary Had a Little Lamb, a simple Twinkle, Frère
  Jacques) in no list of the app, because the existing bundled pieces use eighths and accidentals before the
  units that teach them; Ode to Joy and the Minuet in G close units 6 and 7.
- Tests: manifest parsing (unknown fields, old apps skip), block view states, player lesson
  context, summary action, notifier passed/best merge, Rust repo + RPC with mockall doubles,
  content corpus test extended to `piece` blocks.
- Drawings: 442 to 455 of `design/music` (`Refonte-lecon-morceau-*`, `Refonte-parcours-morceau-*`).
