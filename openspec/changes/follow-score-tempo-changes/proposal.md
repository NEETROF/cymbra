## Why

Cymbra plays a whole piece at one tempo, and often at the wrong one. The engine takes the first
`<metronome>` it meets and reads its number as quarter notes, whatever the beat unit says; it ignores
`<sound tempo>`, which is where most notation software writes the tempo it really plays. So "half = 84"
plays at half speed, a piece whose tempo is only in `<sound>` plays at the default 90, and a slow
introduction sets the pace of the fast movement that follows it.

Measured on 1,530 reviewed scores: 412 carry more than one tempo, 287 of them with a spread of 1.5× or
more, and 311 change tempo inside a bar. The catalogue files have been given a single usable tempo as a
stop-gap. That helps neither the scores users upload nor the pieces that really change speed.

## What Changes

- The engine reads every numeric tempo in the score: `<sound tempo>` first, otherwise `<metronome>` with
  its beat unit and dots.
- Playback follows those tempos where they are written, including inside a bar and across repeats.
- Everything placed in time follows with it: note onsets and lengths, sound, waterfall, scrolling staff,
  playhead cursor, metronome clicks, drum grid, reading aid, back-office player and audio previews.
- The scrolling staff draws note figures from their written value, no longer by comparing a length in
  milliseconds with one global quarter note.
- The Tempo chip shows the tempo at the playhead. The setup modal and the catalogue show the piece's
  **main tempo**: the one in force for the largest share of the music.
- The player's speed setting keeps scaling the whole piece, as today.
- No breaking change to a `.proto`; `tempo_bpm` keeps its field and unit (quarter notes per minute).

## Capabilities

### New Capabilities
- `music-score-tempo`: which tempos are read from a score, how they apply over written and repeated bars,
  the main tempo, and the agreement required between the two implementations of the timeline.

### Modified Capabilities
- `metronome`: beats follow a tempo that changes inside a bar; the chip shows the current tempo.
- `score-notation`: the cursor's place in a bar follows musical position, not elapsed time.
- `score-facets`: the tempo facet is the main tempo in quarter notes per minute.
- `music-drum-kit-view`: the grid follows a changing tempo.
- `pre-play-setup`: the modal shows the main tempo.

## Impact

- **Music (new)**: `crates/musicxml-core` (parsing, tempo map, schedule, facets),
  `apps/music` (`notation_playback.dart`, player state, painters, metronome, bridge regenerated).
- **Back office (consumed)**: the notation wasm is rebuilt; no console code changes expected.
- **Backend (consumed)**: previews and facets come from the same crate; one new maintenance command
  refreshes `tempo_bpm` on existing rows.
- **Catalogue data**: some files corrected by hand still carry tempo marks that are not credible. They
  must be reviewed before the app release that follows them (see design, Migration Plan).
- **ID / Live / site / Lingua**: not impacted.
