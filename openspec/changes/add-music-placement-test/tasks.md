# Tasks

## 1. Server

- [x] 1.1 Migration 0044 and the starting point in `SyncDay`, with its checks and the last erasure applied; verify unit tests and `daily_session_it` against a real Postgres.
- [x] 1.2 The table in the erasure of the Music data and of the account; verify `data_erasure_it`.

## 2. The rules in the app

- [x] 2.1 The exercises and where they place the learner, in a pure module; verify unit tests for each rule.
- [x] 2.2 Keep the starting point on the device and join it with the server; verify tests for offline, two devices, a guest and an erasure.
- [x] 2.3 One place that says which lessons are left, used by the path, the home, today's session and the end of a lesson; verify unit and widget tests.

## 3. The screens

- [x] 3.1 The question; verify widget tests and compare with the drawings in three formats and both themes.
- [x] 3.2 The test and its result; verify widget tests with the screen, an instrument and the clock, and compare with the drawings.
- [x] 3.3 Acquired lessons and the button of the test on the path; verify widget tests and compare with the drawings.
- [x] 3.4 The texts in four languages; verify ARB alignment and `dart run custom_lint`.

## 4. Release

- [ ] 4.1 Try the test on real devices, with a piano and on the screen.
- [ ] 4.2 Deploy the server, with migration 0044, before the app.
