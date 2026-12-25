# Tasks

## 1. Before coding

- [x] 1.1 Have the composer page and the changed filter panel approved (piano drawings 12, 13, 176 and 177, drum drawings 28 and 29)
- [ ] 1.2 Count the published drum scores in each kit group; move the limits if one is nearly empty

## 2. Server

- [ ] 2.1 Derive the kit pieces and the open hi-hat; tests: foot hi-hat, side stick, two crashes, unresolved note, keyboard score
- [ ] 2.2 Migration: two nullable columns on catalogue and user scores; written on upload and by the crawler
- [ ] 2.3 Two additive filters; additive read for the suggestions; `buf breaking` clean
- [ ] 2.4 Completion pass, dry run by default, sharing the pass of `add-music-opening-notes` if it has not run yet
- [ ] 2.5 Correct the remaining composer spellings in the back office

## 3. App

- [ ] 3.1 Kit filters, shown for the drums only
- [ ] 3.2 Composer page: delay, suggestions, no match, no network, clear, back
- [ ] 3.3 The player's own scores follow the same filters
- [ ] 3.4 Copy in the four app languages

## 4. Verification

- [ ] 4.1 Format, analyze, custom_lint, clippy, tests with coverage at or above 80 %
- [ ] 4.2 Every spelling of Bach and Chopin in production found from the suggestion, or listed for correction
