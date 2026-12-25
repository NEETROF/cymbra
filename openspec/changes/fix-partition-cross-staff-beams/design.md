## Context

`PartitionPainter` keyed open beam groups, and open tuplets, by staff and voice inside each bar. The Staff view already groups by voice.

## Goals / Non-Goals

**Goals:** the same beam groups in both views, from one implementation.

**Non-Goals:**
- Beams that cross a bar line. The Partition still draws each bar on its own.
- Tuplets with a rest, whose number is still placed from the sounding notes only.
- The back office renderer.

## Decisions

- **Share the grouping and the height of a beam between the staves** in `beam_groups.dart`. The grouping is generic, because one view holds timed notes and the other parsed ones. Drawing stays in each painter: their units and stem rules differ.
- **Read only the first beam state.** The parser keeps the states in file order, where the primary beam comes first. Hooks are not kept, so they cannot be mistaken for an end.
- **Group before hiding a hand.** The Partition has the whole bar, so it groups every note and then draws the shown members. This is exact, where the Staff view has to infer that an end is missing.
- **Tie the tuplet number to a cross-staff beam.** The staff-and-voice key would print a number over each part of the triplet. Other tuplets keep their placement.
- **Extend stems to the secondary beam.** Secondary beams sit on one side of the primary one, so a stem that arrives from the other side runs on to reach them.

## Risks / Trade-offs

- When the stems do not face each other or the notes are too close, the beam falls back to one side, and every stem of the group takes that side.
