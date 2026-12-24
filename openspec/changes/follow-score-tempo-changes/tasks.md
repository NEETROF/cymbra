## 1. Engine: read the tempos

- [ ] 1.1 Parse `<sound tempo>` inside `<direction>` and directly under `<measure>`, with its position
- [ ] 1.2 Keep the metronome's dots; read the first number of a textual `per-minute`; normalise to quarter notes
- [ ] 1.3 Build `ScoreDocument::tempo_map` at parse time (sound first, last at a position wins, unusable values ignored)
- [ ] 1.4 Derive the main tempo; use it for the facet, the schedule's `bpm` and the crawler's difficulty measure
- [ ] 1.5 Unit tests for every scenario of "Tempos read from the score" and "Main tempo of a score"

## 2. Engine: play them

- [ ] 2.1 Replace the constant `ms_per_division` in `schedule` with integration over the tempo map; round once
- [ ] 2.2 Apply it to grace notes, tied chains, measure starts and the end of the piece, across `play_order`
- [ ] 2.3 Add shared fixtures with expected times: change inside a bar, held note, repeat after a ritardando, compound metre, no tempo
- [ ] 2.4 Check that single-tempo scores keep the exact timeline they had

## 3. App: same timeline

- [ ] 3.1 Regenerate the bridge (`flutter_rust_bridge_codegen generate`)
- [ ] 3.2 Move `notationToTimedNotes` to the tempo map and assert the shared fixtures of 2.3
- [ ] 3.3 Publish per-bar beat times, the musical fraction in `measureAt`, and each figure's length in quarters
- [ ] 3.4 Metronome and reading aid read the beat times; demo and courses keep their steady beat
- [ ] 3.5 Partition cursor uses the musical fraction
- [ ] 3.6 Staff painter chooses heads, rests and beams from written values
- [ ] 3.7 Drum highway and cascade grids use the beat times
- [ ] 3.8 Tempo chip shows the tempo at the playhead in a fixed-width slot; setup modal shows the main tempo
- [ ] 3.9 Check in-card preview, mistake replay, upload preview and practice ranges with a tempo-changing score
- [ ] 3.10 Widget and state tests; goldens of single-tempo scores unchanged

## 4. Server and back office

- [ ] 4.1 Rebuild the notation wasm; check a tempo-changing score in the back-office player
- [ ] 4.2 Test an audio preview of a tempo-changing score against the shared timeline
- [ ] 4.3 Add the tempo facet maintenance pass (dry run by default) for catalogue and user scores, with tests

## 5. Checks

- [ ] 5.1 `cargo fmt`, clippy with `-D warnings`, `melos run analyze`, `dart format`, custom_lint, coverage ≥ 80% on both sides
- [ ] 5.2 Replay the reviewed scores with the old and new engine; list those whose length changes by more than 25%
- [ ] 5.3 Listen on a device to a piece with a slow introduction, one with a long ritardando and one in 6/8

## 6. Rollout (operations, with the maintainer's approval)

- [ ] 6.1 Before the app release: correct the catalogue files whose own later marks are not credible, keeping the first mark for installed versions
- [ ] 6.2 Deploy the server, then the facet refresh as a dry run, then for real; regenerate existing audio previews
- [ ] 6.3 Publish the scores set aside because their introduction needs its own tempo
