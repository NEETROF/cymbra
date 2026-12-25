## Why

In the engraved Partition view, symbols are drawn on top of each other in polyphonic or dense bars (Prelude in E minor, bars 40 and 41):

- every rest sits in the middle of the staff, on the notes of the other voice;
- notes are placed by time alone, so an accidental lands on the previous note head, and very short notes pile up;
- the flag of one hand runs into the beam of the other.

## What Changes

- When several voices share a staff, a rest moves up or down to its own voice's side, clear of the other notes, stems and beams. Voices that rest together share one rest. A single voice keeps the middle position, and percussion is unchanged.
- Consecutive onsets keep a minimum distance that includes accidentals, dots, flags and grace notes. Notes of both staves, directions and the playhead read the same positions, and bar selection follows the new bar widths.
- A dense bar gets a larger share of its line. A line holds fewer bars when its header and symbols would not fit.
- A flag or beam hanging from one voice and one rising from another give way to each other by shortening their stems, when that is enough.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-notation`: adds onset spacing, rest placement and facing stems in the Partition; line breaking counts the header and the room the symbols need; the playhead follows the note columns.

## Impact

- Product: Cymbra Music. `crates/musicxml-core` (new `spacing.rs`, `layout_systems`), the Music bridge (`NotationMeasure.columns`) and `apps/music/lib/painters/partition_painter.dart`, with a new `partition_spacing.dart`.
- The back office renderer is not changed. It shares `layout_systems`, so its lines may also hold fewer dense bars, and it receives the new `columns` field, which it ignores.
- The Staff view is not changed.
- Builds on `fix-partition-cross-staff-beams`.
