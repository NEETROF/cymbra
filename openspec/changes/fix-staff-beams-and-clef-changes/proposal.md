## Why

Two things in the scrolling Staff view do not match the printed score, both visible in the Arabesque No. 1:

- A beam that starts on one staff and ends on the other never closes. It stretches across the screen, and the last note is drawn alone with a flag (bars 26, 31, 33, 95, 97, 98, 103).
- Upcoming notes after a clef change are already placed by their new clef, but nothing on the staff says so. The reader sees them against the old clef until the playhead reaches them (bars 20, 26, 47).

## What Changes

- Beam groups follow the voice across staves. When the upper notes stem down and the lower notes stem up, the beam runs between the staves.
- Two voices beamed at once on the same staff keep separate beams. A group whose end is missing, for example on the hidden hand, no longer reaches a later bar.
- A small clef scrolls with the music just before the first note it applies to. The clef at the head of the staff still follows the playhead.
- Long-pressing that small clef explains the change, in English, French, Spanish and Italian.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-notation`: adds how the scrolling Staff mode groups beams and shows clef changes.

## Impact

- `apps/music/lib/painters/staff_painter.dart`, the notation help content and strings, and their tests. No change to the parser, the bridge, the score files or the engraved Partition view.
- Scores without cross-staff beams or clef changes are drawn as before.
