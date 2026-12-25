## Why

In the scrolling Staff view, the clef was carried along in the order the bars are played. When a repeat jumped back to a bar written under another clef, its notes were drawn under the last clef played. A clef written in a skipped first ending was missed for the bars after it.

## What Changes

- Each bar of the Staff view opens under the clef it is written with, whatever was played before it.
- The Staff and Partition views share one calculation of the clef each bar opens under.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-notation`: adds which clef applies after a repeat, a jump or a skipped ending.

## Impact

- `apps/music/lib/state/notation_playback.dart`, `apps/music/lib/painters/partition_painter.dart` and their tests. The Partition view is drawn as before.
- No change to the parser, the bridge, the back office or the score files.
