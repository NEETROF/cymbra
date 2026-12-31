# Tasks

## 1. Server

- [x] 1.1 Migration 0043, the goal and the activities done of each user; verify the statements against a real Postgres (`daily_session_it`).
- [x] 1.2 `SyncDay` in a new `daily_session.proto`, with its checks and the last erasure applied; verify unit tests for the joining, the latest goal, bad values and a call from before an erasure.
- [x] 1.3 Both tables in the erasure of the Music data and of the account; verify `data_erasure_it` and the worker coverage test.

## 2. The rules in the app

- [x] 2.1 Compose the day from the progress, the places and the date in a pure module; verify unit tests for the first day, the middle of the path and a finished path.
- [x] 2.2 Keep the day on the device and join it with the server; verify tests for offline, two devices, midnight, a guest and an erasure.

## 3. The screens

- [x] 3.1 The paper, the card of the day and the window of the goal on the path; verify widget tests and compare with the drawings in three formats and both themes.
- [x] 3.2 The review mode of the lesson player; verify a widget test.
- [x] 3.3 Tick a lesson, a piece and a review where they are done; verify widget tests.
- [x] 3.4 The card of the home; verify widget tests and compare with the drawings.
- [x] 3.5 The texts in four languages; verify ARB alignment and `dart run custom_lint`.

- [x] 3.6 Three minutes on a piece, the easiest piece first, and the paper that says so; verify unit and widget tests and compare with the drawings.
- [x] 3.7 The card of the home once the goal is reached; verify a widget test and compare with the drawings.
- [x] 3.8 The ring of the three minutes in the player and on the paper, its check and its explanation; verify widget tests in every format, with large text too, and compare with the drawings.

## 4. Release

- [ ] 4.1 Try the session on two real devices of one account, offline and across midnight.
- [ ] 4.2 Deploy the server, with migration 0043, before the app.
