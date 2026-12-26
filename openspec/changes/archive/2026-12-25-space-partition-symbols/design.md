## Context

The Rust crate computes a comfortable `min_width` per measure and breaks lines on it. It ignored the header (clef, key and time signatures), so a line could be squeezed below that width. The painter then shared the line in proportion to `min_width` and placed notes in proportion to time, whatever was engraved between them.

## Goals / Non-Goals

**Goals:** no symbol of one onset on a symbol of the next; rests readable in polyphony; loose bars laid out as before.

**Non-Goals:**
- Accidentals of one chord, and heads a second apart in one onset, which still share a column.
- Successive grace notes, which share the position of their principal.
- Tuplet numbers, dynamics, words and slurs.
- Percussion rests, and the back office and Staff renderers.

## Decisions

- **Compute the tightest columns in Rust, stretch them in Dart.** The crate breaks lines, so it must know the room symbols need. It exposes one column per onset with its smallest distance from the bar line. The painter only stretches the columns, so glyph room is computed once.
- **Reserve room per staff.** An accidental on one staff does not push the notes of the other. Both staves still share every column.
- **Keep time proportional where there is room.** Each gap is the larger of its minimum and its share of time. A bar with no tight gap is spaced as before.
- **Keep `min_width` as it is.** It stays the comfortable width, used for the first line-breaking test and to share the line. The tight width is a second test.
- **Squeeze when a single bar is wider than the line.** All its minimum gaps shrink by the same factor. The app runs in landscape, where no bundled bar is squeezed.
- **Place rests last.** They need the final heads, stems and beams. The side is the direction of the voice's nearest stem, because voice numbers do not always say which voice is on top.
- **Shorten stems only when it solves the collision.** A flag allows little shortening, and chords, grace notes and beams between the staves allow none. Otherwise both stems keep their length.

## Risks / Trade-offs

- Glyph extents exist in `spacing.rs` and in the painter. A change to what the painter draws beside a head has to be made in both.
- Dense scores take more lines on some screens.
