## ADDED Requirements

### Requirement: A card shows the real opening notes

The card of a piece SHALL show its real opening notes on a staff: the piano staff, or the drum
staff for a drum piece. The app SHALL draw them from the summary received with the list, without
downloading the score, and SHALL never show notes that are not in the piece.

#### Scenario: Catalogue

- **WHEN** the catalogue lists a piece whose opening notes are known
- **THEN** its card shows them with their clef, key and time signature

#### Scenario: Offline

- **WHEN** a piece kept on the device is listed offline
- **THEN** its card still shows its opening notes

### Requirement: Plain card without opening notes

When the opening notes are absent, or in a form the installed app does not know, the card SHALL
show the approved plain version, without notes and without an error.

#### Scenario: No summary

- **WHEN** a listed piece has no opening notes
- **THEN** its card is the plain one and the piece can be opened as usual

#### Scenario: Newer form

- **WHEN** the server sends a version the installed app does not know
- **THEN** the card is the plain one
