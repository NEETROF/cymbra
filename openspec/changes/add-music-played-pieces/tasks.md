# Tasks

## 1. Server

- [x] 1.1 `ListPlayedPieces` in `play.proto`, additive
- [x] 1.2 The query, measured on a player with thousands of runs; no index unless the plan needs one.
      On a local Postgres 16, a player with 5,000 runs of 300 pieces, 1,000 of them with a detail of 17 kB,
      among 205,000 runs: 31 ms, through the existing index. Reading the details takes most of it.
- [x] 1.3 The module: pieces resolved with their card, drum audience; unit tests
- [x] 1.4 Tests against a real Postgres: partial and pruned runs, unopenable pieces, two ids, two players, limit

## 2. App

- [x] 2.1 `PlaySyncService.playedPieces`, with included pieces resolved from the app
- [x] 2.2 Merge into the list of the device: best, date, two ids; best scores follow under both
- [x] 2.3 Launch, sign-in, return of the network; silence on failure; account changed meanwhile
- [x] 2.4 Erasure: the answer in flight, during and after; the second device
- [x] 2.5 The home waits two seconds at most for the first answer

## 3. Verification

- [x] 3.1 Format, analyze, custom_lint, clippy, coverage at or above 80 % on both sides
- [ ] 3.2 `buf breaking` clean, on the pull request
- [x] 3.3 Deploy the server before the app
