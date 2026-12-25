## Context

`Clef` had a staff, a sign and a line. The parser kept the last clef written for each staff in a bar, and every renderer applied it before the bar's first note.

`space-partition-symbols` gives every onset of a bar a column, at the smallest distance that keeps its glyphs apart. The room for a clef belongs there.

## Goals / Non-Goals

**Goals:** each note under the clef it is printed under, in the three renderers, from one parsed position.

**Non-Goals:**
- The small clef in the scrolling Staff view. `fix-staff-beams-and-clef-changes` draws it from the clef the notes carry, so it follows this data without a painter change.
- Clef changes at the start of a bar in the back office. That view places the notes correctly but draws no clef there; this is unchanged.
- The clef in force after a repeat jumps back. The Staff view carries on with the last clef played, as before.

## Decisions

- **Position in divisions, on the clef.** It is the parser's time cursor where the clef is written, the unit notes and directions already use. Starting clefs keep position 0.
- **One entry per staff and position, sorted.** A `<backup>` lets a file write a later change before an earlier one. If a staff has two clefs at one position, the last one written wins, as before for the whole bar.
- **A note uses the last change at or before its position.** A grace note shares the position of its main note, so it takes the new clef even if the file writes it before the change.
- **Room in the bar's columns.** The engine reserves the width of the small clef left of the column it precedes, before that note's accidental or grace note, so both the bar's width and the line breaks count it. A clef where no note starts gets a column of its own; one written after the last note gets room before the bar line. Where a bar is already wide enough, nothing moves. The playhead reads the same columns, so it does not jump.
- **Same help as in the Staff view.** A clef drawn inside a bar is explained as a clef change on a long press.
- **70% clef, on its own staff line.** This is the usual size of a clef change and the one used in the Staff view. The larger clef drawn at the start of a bar is left as it is.
- **A restated clef draws nothing** inside a bar.
- **The back office accepts a missing position** and reads it as the start of the bar, so an older wasm build still renders.

## Risks / Trade-offs

- A dense bar with a clef change gets wider, so its line may hold one bar less.
- The room is reserved for both staves whichever hand is shown, as for accidentals.
