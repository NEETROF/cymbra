## ADDED Requirements

### Requirement: Falling notes show their names in time to be read

When the note names are on, the name of a falling note SHALL stay readable above the hit line until the
note ends, whether or not Wait Mode blocks. On a phone, only the notes being played and the ones that come
next SHALL show their names; on a tablet and a computer every falling note SHALL.

#### Scenario: A long note on a phone
- **WHEN** a note goes under the hit line and is still held
- **THEN** its name stays just above the line until the note ends

#### Scenario: Names switched off
- **WHEN** the note names are off
- **THEN** no falling note shows a name

### Requirement: A name never changes its falling note

A name SHALL stay inside its falling note, with a margin on both sides. The width of the note SHALL stay
that of its key. When a name does not fit on one line, its accidental SHALL be written under the letter.
A note too small for its name SHALL stay bare.

#### Scenario: A black key on a phone
- **WHEN** the next note is a C sharp and the whole keyboard is on screen
- **THEN** its name is written on two lines inside the note, whose width is unchanged
