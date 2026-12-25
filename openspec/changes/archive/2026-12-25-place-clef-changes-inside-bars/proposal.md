## Why

A clef change written in the middle of a bar is applied from the start of that bar. The parsed document keeps one clef per staff and per bar, with no position, so the notes before the change are drawn under the wrong clef. In the Arabesque No. 1 this affects the left hand in bars 5, 20, 36 and 75.

## What Changes

- The parsed document records where in its bar each clef change takes effect. A staff can change clef several times in one bar.
- The Staff view, the engraved Partition view and the back-office renderer place each note by the clef in force at its position.
- The Partition view and the back-office renderer draw a small clef at the place of the change, and make room for it between the two notes.
- A change written after the last note of a bar is drawn before the bar line, as in print, instead of being applied to the bar that ends.
- Changes written at the start of a bar are drawn as before.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-notation`: clef changes carry a position and apply from it.
- `web-notation-render`: the browser view follows the same rule.

## Impact

- `crates/musicxml-core`: `Clef` gains `position_divisions`. The app bridge is regenerated and the notation wasm rebuilt.
- App: `notation_playback.dart`, `partition_painter.dart`. Back office: `lib/notation`.
- No stored data to migrate: the catalogue and the app's offline cache keep score files, which are parsed again each time. No score file changes.
