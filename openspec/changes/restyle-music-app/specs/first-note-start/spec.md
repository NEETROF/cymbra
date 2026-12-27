## ADDED Requirements

### Requirement: The opening message never covers the notes to read first

Before a piece starts, the message saying how to start SHALL leave the first notes readable in every view.
On the staff of the piano and, on a tablet or a computer, of the drums, it SHALL be a strip at the bottom
of the sheet that crosses no staff. On the drum staff of a phone it SHALL be a bar at the bottom of the
screen, over the kit. On the full page it SHALL be a bar at the bottom of the screen that leaves the first
line entirely visible. It SHALL leave as soon as the piece starts.

#### Scenario: Piano staff without a keyboard
- **WHEN** a piece opens on the staff and no keyboard is connected
- **THEN** the message and its actions stand under the staves, and no note is covered

#### Scenario: Full page
- **WHEN** a piece opens on the full page
- **THEN** the message stands at the bottom and the first line is entirely visible

### Requirement: The opening message of the piano cascade is an opaque bar

Before a piece starts on the piano cascade, the message saying how to start SHALL be an opaque bar at the
top of the cascade, over the farthest notes only. No note SHALL show through its text or its actions, and
the first notes SHALL stay uncovered.

#### Scenario: Piano cascade
- **WHEN** a piece opens on the piano cascade, with or without a keyboard
- **THEN** the message stands in an opaque bar at the top, and the first notes above the keys are visible

### Requirement: The hand buttons never cover the notes of the cascade

On the piano cascade, the buttons that choose the hands SHALL be shown only before the piece starts and
while it is paused, at the top of the cascade, below the opening message and the score when they are
there. While the piece plays, count-in included, they SHALL NOT be shown; the settings SHALL still let
the player choose the hands.

#### Scenario: The piece plays
- **WHEN** the count-in or the piece runs on the cascade, even while it waits for a note
- **THEN** no hand button is shown over the falling notes

#### Scenario: Paused
- **WHEN** the player pauses the piece on the cascade
- **THEN** the hand buttons are back at the top, and the notes just above the keys stay uncovered
