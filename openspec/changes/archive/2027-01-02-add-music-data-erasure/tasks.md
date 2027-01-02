# Tasks

## 1. Server
- [x] 1.1 Migration 0039: `music.data_erasures`
- [x] 1.2 Shared list and transaction-scoped erasure in `cymbra-music`, with stored-file jobs
- [x] 1.3 Account purge runs the shared list; ratings erased, reports unnamed
- [x] 1.4 Check that every user column of the Music migrations has a treatment
- [x] 1.5 `music_data.proto`, module, gRPC adapter, wiring
- [x] 1.6 Late play and practice sessions acknowledged and ignored
- [x] 1.7 `known_erased_at` on course completions
- [x] 1.8 Unit tests and database tests (erasure, isolation, replay, account purge)

## 2. App
- [x] 2.1 Client service and stored mark
- [x] 2.2 Local wipe, with the kept settings covered by a test
- [x] 2.3 Gate before every push, and at launch, sign-in and foreground
- [x] 2.4 Emptied state without a restart
- [x] 2.5 Settings lines, confirmation window, message, account window texts, four languages
- [x] 2.6 Unit, widget and golden tests

## 3. Verification
- [x] 3.1 Built screens next to the drawings, both themes, three formats
- [x] 3.2 Formatting, lints, tests and coverage
- [x] 3.3 Two real devices against a deployed server: erase on one, check the other
