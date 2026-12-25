## Context

`StaffPainter` receives a flat list of `TimedNote`s, each with its staff, voice, beam states and clef. It keyed open beam groups by staff, and used the clef only to place notes and to pick the clef at the head.

## Goals / Non-Goals

**Goals:** correct cross-staff beams and visible clef changes in the Staff view, from data the notes already carry.

**Non-Goals:**
- The position of a clef change inside a bar. The parsed document records clef changes per bar, so a change written on beat 3 applies from the start of its bar, in the Staff view as in the Partition. The clef and the notes agree with each other; fixing the position needs a parser and bridge change.
- Cross-staff beams in the engraved Partition view, which splits such a group at the staff change.

## Decisions

- **Group by voice, preferring the same staff.** MusicXML beams belong to a voice. Some files number the voices of each staff from 1, so a note first looks for an open group of its voice on its own staff, then on the other one. The Partition's staff-and-voice key would still split cross-staff groups.
- **Bound a group that lost its end.** The hand filter can hide the end of a group. A beam start closes any open group of that voice on that staff, and a note only joins a group in the same bar or directly adjoining it.
- **Beam between the staves only when the stems face each other** and there is room for them. Otherwise the existing rule applies: a flat beam on the side of the first stem.
- **Derive clef changes from the notes.** A change is where a note's clef differs from the previous note on its staff. The clef can then never disagree with where the notes are placed.
- **No extra horizontal space.** Horizontal position is time in this view, so the clef uses the gap before the note: left of the bar line or accidental if there is one. It is drawn at 70% and shrinks to 50% when the previous note is close.

## Risks / Trade-offs

- In very dense bars the smallest clef can touch the stem of the previous note. Moving notes apart would break the link between position and time.
