# Tasks

## 1. Before coding

- [x] 1.1 Rules for Wait Mode, one hand and the stars settled
- [x] 1.2 Draw the explanations of a place that stays taken: summary, home card, swap window, settings
- [ ] 1.3 Read the score distribution of existing sessions to check the 60 and 90 % steps

## 2. Backend (second part)

- [x] 2.1 Migration: one light row per finished run, filled from existing sessions; one row per place
- [x] 2.2 Store what a run counts for when its session is recorded, idempotently, part of the kit included
- [x] 2.3 Read progress by extending `ListPlayedPieces` (`add-music-played-pieces`); additive RPC to set places; `buf breaking` clean
- [x] 2.4 Erase it with the account; keep it when sessions are pruned
- [ ] 2.5 Deploy before the app release that synchronises

## 3. App logic

- [x] 3.1 Pure rules: taking, freeing, swapping, steps, groups; unit tests at 59 / 60 / 89 / 90 % and around normal speed
- [ ] 3.2 First part: local record for everyone, no promise of synchronisation in the texts
- [ ] 3.2b Second part: merge between the devices of an account; nothing from a guest
- [x] 3.2c Offline copies: places, favourites, last 200 played; change the orphan sweep, which keeps favourites only; background download of missing places; withdrawn pieces deleted
- [x] 3.3 Both steps read from configuration

## 4. Screens

- [x] 4.1 Home with three places and a freed place, piano and drums
- [x] 4.2 Swap window from the home and from the catalogue
- [x] 4.3 My scores with its empty state
- [x] 4.4 Scores on cards; steps in the summary
- [x] 4.5 Explain why a place stays taken, in its four locations, with its actions; one test each
- [x] 4.5b Build the mark of a piece that needs the network, as drawn (My scores, home: drawings 198 to 201)
- [x] 4.5c Best score and tries of each hand, in My scores, the catalogue and the curves
- [x] 4.6 Copy in the four app languages

## 5. Verification

- [ ] 5.1 Format, analyze, custom_lint, clippy, tests with coverage at or above 80 %
- [ ] 5.2 Two devices offline then online; guest then sign-in: nothing carried over
