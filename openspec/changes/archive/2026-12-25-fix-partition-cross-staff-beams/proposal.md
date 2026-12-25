## Why

The engraved Partition view splits a beam that starts on one staff and ends on the other: the notes of the first staff form one group and the last note is drawn alone with a flag (Arabesque No. 1, bars 26, 31, 33, 95, 97, 98). When several groups lose their end this way, they run together into one long beam (bar 103). The scrolling Staff view is fixed by `fix-staff-beams-and-clef-changes`.

Both views also close a group as soon as any of its beams ends. Two sixteenths followed by an eighth under one beam are cut after the second note (Prelude in E minor, bars 3, 7, 9, 11, 12, 20 and 41).

## What Changes

- The Partition groups beams by voice across staves, with the rule of the Staff view. When the upper notes stem down and the lower notes stem up, the beam runs between the staves.
- The number of a tuplet under such a beam is drawn once, next to the beam.
- With one hand hidden, the shown notes of a group keep their beam and never join another group.
- In both views only the primary beam opens and closes a group.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-notation`: adds how the Partition groups beams across staves, and which beam level ends a group in both views.

## Impact

- Product: Cymbra Music only. `apps/music/lib/painters/partition_painter.dart`, `staff_painter.dart`, and a new `beam_groups.dart` that both use. No change to the parser, the bridge or the score files.
- Builds on `fix-staff-beams-and-clef-changes`, which must merge first.
- The back office renderer (`apps/back-office/src/lib/notation/painter.ts`) has the same two defects. It is not changed here.
