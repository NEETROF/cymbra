# Tasks

## 1. Format and content

- [x] 1.1 Add `PieceBlock` to `courses/course_manifest.dart` (score reference, hands, speed, waitMode, metronome, readingAid, passPct default 60, opening, title, prompt) with a defensive parser; verify with parser tests for a full block, missing optional keys, a bad score reference and the forward-compatibility test still skipping unknown types.
- [x] 1.2 Document the block in `backend/content/courses/README.md` with the staged-chain convention and the "last step free-run at full tempo" rule; verify the README renders the example and the corpus test in 1.3 cites it.
- [x] 1.3 Extend `apps/music/test/courses/content_corpus_test.dart` to validate piece blocks against the unit's taught set (note range, figures, accidentals) and the closing-step rule; verify it fails on a deliberately mis-filed fixture and passes on the corpus.
- [x] 1.4 Author the seven closing piece lessons (one per unit) over bundled scores — four short traditional tunes added to the bundle for the early units, Ode to Joy and the Minuet in G for the last two — and regenerate `seed_courses.sql` with `gen_seed_courses.py`; verify the corpus test passes and the seed script regenerates 49 courses.

## 2. Backend progress record

- [x] 2.1 Migration 0042, `music.course_progress` + `passed_at timestamptz` + `best_sync_pct real`; verify the statements against a real Postgres (`course_progress_it`).
- [x] 2.2 Add the `RecordCoursePieceResult` RPC (course id, passed, sync %) and `passed_at_ms` / `best_sync_pct` on `CourseProgress` (additive only), with the last erasure the device has applied; verify `buf breaking` against main passes and the generated Dart/Rust compile.
- [x] 2.3 Implement first-pass-wins `passed_at` and greatest-wins `best_sync_pct` in `course_progress.rs` behind the existing trait, with a mockall double for the RPC test; verify unit tests for first pass, later lower run, later higher run, a course without piece steps and a result from before an erasure.
- [x] 2.4 Extend the worker's `purge_user` coverage test to the new columns; verify erasure leaves no row.

## 3. Player lesson context

- [x] 3.1 Seed a run from a `LessonContext` instead of `PlayerPreferences`, on the staff; verify notifier tests for every imposed setting, for the free metronome and names, and for preferences left untouched.
- [x] 3.2 Open without the first settings, say what the lesson chose in the settings, and hide the speed buttons and the choice of a passage; verify widget tests.
- [x] 3.3 Say "Lesson" and the measure in the heading; verify a widget test.
- [x] 3.4 Show the end of a lesson run (`LessonRunSummary`) with its goal and the main action that suits it; keep it out of the sessions, the rankings and the places; verify widget tests for both outcomes and for playing again.
- [x] 3.5 Add `openScoreForLesson` beside `openScore`, and the lesson pieces in no list; verify tests for a piece that opens, a missing one and one that is not on the device.

## 4. Lesson side

- [x] 4.1 Build `widgets/piece_block_view.dart`: title, instruction, first notes, goal, and the best score once passed; verify widget tests for before, passed, under the goal, missing and offline.
- [x] 4.2 Let the step be skipped at once and open *Next* after one attempt; verify lesson player tests.
- [x] 4.3 Extend `CourseCompletion` state and sync with passed + best (local first, server merge first-pass-wins / greatest-wins); verify notifier tests for guest, signed-in, reconnect and regression-never cases.
- [x] 4.4 Present the piece on the path when it is next; verify a path widget test.
- [x] 4.5 Add the four-locale strings; verify ARB alignment and `dart run custom_lint`.
- [x] 4.6 Compare each screen with its drawing, in the three formats and both themes, and keep two pictures of each state.

## 5. Integration

- [x] 5.1 Integration test: open unit 1's closing lesson, run the right-hand step with the fixture score, return to the lesson, see its result, relaunch and see the state kept; verify `melos run integration` passes.
- [ ] 5.2 Coverage gates ≥ 80 % on both ecosystems; verify `cargo llvm-cov` and the Flutter lcov check pass.
- [x] 5.3 Keep each piece step's standing apart (D7); verify a widget test where the second step of a chain is not shown passed by the first.
