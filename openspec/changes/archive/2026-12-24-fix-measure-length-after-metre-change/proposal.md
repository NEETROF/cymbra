## Why

The parser keeps a single time signature per score: the last one declared. The
playback timing gives every bar that length, so a piece that changes metre plays
with silence at the end of each shorter bar. Measured on 1,530 curated piano
scores, 11 pieces last 1.5 to 2.9 times too long for this reason, and dozens more
carry shorter gaps.

## What Changes

- Each parsed measure carries the time signature in force, as it already carries
  its key signature.
- Every bar lasts as long as its own signature says (or its content, when longer),
  in the shared engine and in the app's timeline.
- The metronome divides each bar by that bar's own beats.
- The page view places notes and cursor inside each bar by that bar's own length.
- The scrolling staff shows the metre at the playhead; the page view and the
  pre-play setup show the opening metre instead of the last one.

Not included: drawing a metre change in the middle of the page view, tempo
changes, and pickup bars, which still last a full bar.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-notation`: the time signature is recorded per measure and sets that
  measure's playback length.
- `metronome`: beats follow the metre of the bar being played.

## Impact

- **Music**: `crates/musicxml-core`, the Dart bindings, the player timeline, the
  staff and page painters, the metronome.
- **Back office**: the notation painter reads each measure's own metre.
- **Backend**: audio previews use the shared schedule. Previews already rendered
  keep the old timing until they are rendered again.
- No `.proto` or database change. The catalogue's stored time signature is unchanged.
