# Spec Delta

## ADDED Requirements

### Requirement: The kit page says which kit it is about
Opened from the home, the kit page SHALL show the whole kit, whatever piece was opened before.
Opened from a piece, it SHALL say so, list only the parts that piece uses, and draw the others
barely visible.

#### Scenario: From the home after a piece
- **WHEN** a drummer opens a piece that uses three parts, returns to the home and opens the kit page
- **THEN** the page lists the whole kit, and setting up again covers the whole kit

#### Scenario: From a piece
- **WHEN** a drummer opens the kit page from a piece that uses six parts, all set
- **THEN** the page says that the six parts of this piece are set, and the other parts are barely drawn

### Requirement: The drawn floor tom is the one that is set
The picture of the kit has one floor tom. It SHALL take the name and the tick of the floor tom that is
set, and SHALL light for either. The list SHALL show both when both are set.

#### Scenario: Only the high floor tom is set
- **WHEN** the high floor tom is set and the low one is not
- **THEN** the drawn floor tom carries the name of the high one and its tick

#### Scenario: Both are set
- **WHEN** both floor toms are set and either is struck
- **THEN** the drawn floor tom lights
