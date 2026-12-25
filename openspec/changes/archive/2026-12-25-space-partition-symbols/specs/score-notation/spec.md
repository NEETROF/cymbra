## ADDED Requirements

### Requirement: Partition Onset Spacing

The Partition SHALL keep a minimum distance between consecutive onsets of a measure, so that the heads, accidentals, dots, flags and rests of one staff do not overlap from one onset to the next, nor touch the opening bar line. Where the measure has more room, distance SHALL stay proportional to time. Both staves SHALL share the same positions.

#### Scenario: Accidental in a run of sixteenths
- **WHEN** a sharp stands before the third note of a run of sixteenths on a tight line
- **THEN** the third note moves right until the sharp is clear of the second note, and the notes of the other staff at that onset move with it

#### Scenario: Accidental on the other staff only
- **WHEN** the previous onset has notes on staff 1 only and an accidental stands on staff 2
- **THEN** no extra room is kept between the two onsets for that accidental

#### Scenario: Loose measure
- **WHEN** every onset of a measure already has more than its minimum distance
- **THEN** the notes are placed in proportion to time

### Requirement: Partition Measure Width Follows Its Symbols

The Partition SHALL give each measure of a line at least the width its onsets need, and the measure's selection area SHALL match its drawn width. When a single measure needs more than the whole line, its distances SHALL be reduced by one common factor.

#### Scenario: Dense measure next to a sparse one
- **WHEN** a line holds a dense measure and a sparse one
- **THEN** the dense measure is at least as wide as its symbols need, and a tap on either selects the measure drawn there

#### Scenario: Measure wider than the line
- **WHEN** one measure needs more than the available width
- **THEN** it is alone on its line, and all its notes stay inside its bar lines

### Requirement: Line Breaking Counts Header And Symbols

The geometry engine SHALL also begin a new system when the system's header (clef, key signature and opening time signature) and the tightest onset spacing of its measures would not fit the available width together, even if their `min_width` does.

#### Scenario: Symbols need more room than the comfortable width
- **WHEN** two measures fit the line by their `min_width`, but not once the header and the room of their accidentals are counted
- **THEN** the second measure starts a new system

### Requirement: Partition Rests In Polyphony

The Partition SHALL move a rest from the middle of the staff toward the side of its own voice when another voice of that staff is active during the rest, by whole staff spaces, until it is clear of the notes, stems, flags and beams around it. It MAY take the other side when that one is much closer. Otherwise the rest SHALL stay in the middle. Percussion rests keep their own rule.

#### Scenario: Rest over a held note
- **WHEN** voice 1 rests while voice 2 holds a half note with its stem down, and the next note of voice 1 has its stem up
- **THEN** the rest is drawn above the held note, without touching it

#### Scenario: Single voice
- **WHEN** a staff has one voice
- **THEN** its rests are drawn in the middle of the staff

### Requirement: Partition Shared Rests

The Partition SHALL draw once the rests of several voices that have the same onset and value on one staff, except on a percussion staff.

#### Scenario: Two voices rest together
- **WHEN** two voices of a staff have the same rest at the same time and no other voice sounds
- **THEN** one rest is drawn, in the middle of the staff

### Requirement: Partition Facing Stems

The Partition SHALL shorten the stems of two voices when a beam or flag hanging from the upper notes would touch one rising from the lower notes, provided that a moderate shortening is enough to separate them. Otherwise both stems SHALL keep their length.

#### Scenario: Flag above a beam
- **WHEN** a flagged note of the upper staff hangs into the beam of the lower staff by less than one staff space
- **THEN** the stems are shortened so that the flag and the beam no longer touch

#### Scenario: Notes too close
- **WHEN** the notes are too close for a moderate shortening to separate the beams
- **THEN** the stems keep their length

## MODIFIED Requirements

### Requirement: Partition Playhead Cursor

In Partition mode the painter SHALL draw a playhead cursor — a vertical line spanning the system's staves — at the current playback position. Within the measure it SHALL use the mapping of the notes: on a note column at that column's onset, and in proportion to elapsed time between two columns. It SHALL move as the playhead advances and freeze when Wait Mode freezes the playhead.

#### Scenario: Cursor placed at the playback position
- **WHEN** Partition mode is shown and the playhead is partway through a measure
- **THEN** a vertical cursor is drawn on that measure at the matching position between its note columns, spanning the system's staves

#### Scenario: Cursor on a note of a dense measure
- **WHEN** the playhead reaches the onset of a note that was moved to make room for its accidental
- **THEN** the cursor is drawn on that note

#### Scenario: Cursor advances with playback
- **WHEN** the playhead advances across measures and systems
- **THEN** the cursor moves to the measure/system containing the new position

#### Scenario: Cursor freezes with Wait Mode
- **WHEN** Wait Mode freezes the playhead at an awaited note
- **THEN** the cursor stops at that position until playback advances
