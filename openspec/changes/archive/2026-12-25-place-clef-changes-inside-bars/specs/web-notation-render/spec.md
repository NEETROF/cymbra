## ADDED Requirements

### Requirement: Clef changes inside a bar in the browser

The browser view SHALL place each note by the clef in force at its position, and SHALL draw a clef change written inside a measure at that place, following the same rules as the app's Partition mode.

#### Scenario: Change in the middle of a bar
- **WHEN** a staff changes clef on the third beat of a measure
- **THEN** the notes before it are placed by the previous clef, and a small new clef is drawn before the note on the third beat

#### Scenario: Geometry without positions
- **WHEN** the geometry carries a clef change with no position
- **THEN** the change applies from the start of its measure
