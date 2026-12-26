# Tasks

## 1. Server

- [x] 1.1 Migration: instrument in the season archive and its key, existing rows marked `all`
- [x] 1.2 Additive instrument on the board request; absent means `all`; unknown value refused; `buf breaking` clean
- [x] 1.3 Live ranking per instrument; the end-of-season job writes the three archives, idempotently for each
- [x] 1.4 One-off pass over closed seasons, `backfill-season-archives`, dry run by default, consent copied from the common row
- [x] 1.5 Badge query and season list restricted to `all`; tests with the three kinds of rows
- [ ] 1.6 Deploy and run the pass before the app release

## 2. App

- [ ] 2.1 Season screen and profile rank follow the instrument switch
- [ ] 2.1a Season choice and closed season, as drawn (drawings 208 and 209); the first day of a season comes from its identifier, in the player's time zone
- [ ] 2.2 Empty board of an instrument, as drawn (drawing 207)

## 3. Verification

- [ ] 3.1 A player with results on both instruments: two ranks, two totals, neither includes the other (server side covered by tests; the app remains)
- [ ] 3.2 Previous app version against the new server
- [ ] 3.3 Format, analyze, custom_lint, clippy, tests with coverage at or above 80 % (Rust done; the app remains)
