# Tasks

## 1. Before coding

- [x] 1.1 Draw the plain card, piano and drums, both themes and three formats; have it approved (drawings 202 to 205)
- [ ] 1.2 Try the reduction on about fifty real scores and settle its limits

## 2. Server

- [ ] 2.1 Derive the opening notes in `musicxml-core`; tests: pick-up bar, leading rests, chord, left hand first, accidentals, tuplets, dense bar, drums with two voices, unreadable score
- [ ] 2.2 Migration: nullable column on catalogue and user scores; written on upload and by the crawler
- [ ] 2.3 Additive fields on the catalogue hit and the user score record; `buf breaking` clean
- [ ] 2.4 One-off pass over the stored files: dry run by default, resumable, with a count of the scores left without notes
- [ ] 2.5 Measure the size of a page of results before and after

## 3. App

- [ ] 3.1 Painter for the piano staff and the drum staff, fed by the summary, colours as parameters
- [ ] 3.2 Plain card when the summary is absent, unreadable or of an unknown version
- [ ] 3.3 Keep the summary with the offline copy of a piece
- [ ] 3.4 Spoken label of the card for screen readers

## 4. Verification

- [ ] 4.1 Format, analyze, custom_lint, clippy, tests with coverage at or above 80 %
- [ ] 4.2 Compare twenty cards with the first bars of their score
- [ ] 4.3 Run the pass in production before the app release
