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
