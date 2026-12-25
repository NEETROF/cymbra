## ADDED Requirements

### Requirement: Staff Mode Beams Follow The Voice Across Staves

The scrolling Staff mode SHALL join each beamed group of a voice with one beam that ends at the group's last note, even when the group starts on one staff and ends on the other. When the upper notes stem down and the lower notes stem up, with room between them, the beam SHALL run between the staves.

#### Scenario: Group ending on the other staff
- **WHEN** a beamed group has two notes on staff 2 and its last note on staff 1
- **THEN** one beam joins the three notes, and the last note carries no flag

#### Scenario: Two voices on one staff
- **WHEN** two voices on the same staff have overlapping beamed groups
- **THEN** each voice's notes are joined by their own beam

#### Scenario: End of the group is hidden
- **WHEN** only one hand is shown and a group's last note is on the hidden staff
- **THEN** the beam stops at the last shown note of the group and never reaches a
  later bar

### Requirement: Staff Mode Shows Upcoming Clef Changes

The scrolling Staff mode SHALL draw a small clef in the scrolling music just before the first note placed by a new clef, on that note's staff. At the start of a bar the clef SHALL sit before the bar line, and it SHALL leave room for the note's accidental. The clef at the head of the staff SHALL still be the one in force at the playhead.

#### Scenario: Clef change ahead of the playhead
- **WHEN** a staff changes from treble to bass clef at an upcoming bar
- **THEN** a small bass clef is drawn before that bar's first note while the head still shows the treble clef

#### Scenario: Playhead reaches the change
- **WHEN** the playhead reaches the first note under the new clef
- **THEN** the head of the staff shows the new clef

#### Scenario: No clef change
- **WHEN** a staff keeps the same clef throughout
- **THEN** no clef is drawn in the scrolling music

### Requirement: Clef Change Help Explains The Change

Long-pressing a small clef that announces a clef change in the scrolling Staff mode SHALL open a help bubble saying that the notes on that staff are read in the new clef from there on. The bubble SHALL name the new clef and SHALL NOT say which hand the clef usually carries. Its text SHALL exist in every supported language.

#### Scenario: Long-press on a clef change
- **WHEN** the user long-presses a small bass clef in the scrolling music of the right-hand staff
- **THEN** the bubble is titled as a clef change and says the staff is read in the bass clef from there on

#### Scenario: Long-press on the head clef
- **WHEN** the user long-presses the clef at the head of a staff
- **THEN** the bubble still explains that clef as before
