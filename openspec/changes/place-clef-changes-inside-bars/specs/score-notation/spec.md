## ADDED Requirements

### Requirement: Clef Changes Carry Their Position

The parser SHALL record, for each clef change of a measure, the position in divisions at which it takes effect. Changes SHALL be ordered by position, and a staff MAY change clef several times in one measure. When a staff has several clefs at one position, the last one written SHALL be kept.

#### Scenario: Change in the middle of a bar
- **WHEN** a staff declares a new clef after its second quarter note in a 4/4 measure with `divisions` of 4
- **THEN** the measure records that clef at position 8

#### Scenario: Several changes in one bar
- **WHEN** a staff changes to treble on the second beat and back to bass on the fourth
- **THEN** the measure records both changes, each at its own position

#### Scenario: Change at the start of a bar
- **WHEN** a measure declares a clef before its first note
- **THEN** the measure records that clef at position 0

### Requirement: Notes Are Placed By The Clef At Their Position

The Partition and Staff modes SHALL place each note by the last clef change of its staff at or before the note's position. Notes before a change inside a measure SHALL keep the previous clef.

#### Scenario: Notes on both sides of a change
- **WHEN** the left hand changes from bass to treble clef on the third beat
- **THEN** its notes on beats 1 and 2 are placed by the bass clef and those on beats 3 and 4 by the treble clef

#### Scenario: Change written after the last note
- **WHEN** a clef change is written after the last note of a measure
- **THEN** that measure keeps the previous clef and the next measure uses the new one

### Requirement: Partition Mode Draws Clef Changes Inside A Bar

The Partition painter SHALL draw a small clef between the last note before a change and the first note after it, without covering a note, a rest or that note's accidental. A change after the last note SHALL be drawn before the bar line. The clef at the head of a system SHALL be the one in force at the start of its first measure. A clef restated without a change SHALL NOT be drawn inside a measure.

#### Scenario: Clef between two notes
- **WHEN** a staff changes clef on the third beat
- **THEN** the new clef is drawn between the notes of beats 2 and 3, and the playhead still lands on each note

#### Scenario: Line that opens on the bar
- **WHEN** the measure with the change is the first of its system
- **THEN** the head of the system shows the previous clef and the new one is drawn inside the measure

#### Scenario: Collapsed staff
- **WHEN** only the right hand is shown and the left hand changes clef
- **THEN** no clef is drawn for it

#### Scenario: Dense line
- **WHEN** a measure with a clef change shares a full line with other measures
- **THEN** the clef still stands clear of the notes on both sides, and the measure is at least as wide as that needs

#### Scenario: Help on the clef
- **WHEN** the user long-presses a clef drawn inside a measure
- **THEN** the help explains a clef change
