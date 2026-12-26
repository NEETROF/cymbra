# Spec Delta

## ADDED Requirements

### Requirement: Season boards per instrument
The system SHALL provide the tempo and reaction boards of a season for the piano and for the drums.
A board SHALL count only pieces of its instrument, with the same score, best-N and tie-break rules.
A request without an instrument SHALL get the board of all instruments, as before.

#### Scenario: A player of both instruments
- **WHEN** a player has season results on two piano pieces and one drum piece
- **THEN** the piano board counts two pieces and the drum board one

#### Scenario: An older app
- **WHEN** an app that does not know the instrument asks for a board
- **THEN** it gets the ranking of all instruments

### Requirement: Season archives per instrument
At the end of a season the system SHALL record the final standings of each instrument besides the
common ones. The seasons closed before this change SHALL be completed from their kept results, with
the listing consent recorded when they closed. The common archives SHALL NOT be changed.

#### Scenario: A past season
- **WHEN** a player reads the drum board of a season closed before this change
- **THEN** it ranks the drum results of that season

#### Scenario: Consent given later
- **WHEN** a player was private when a season closed and is public today
- **THEN** the completed archive does not list them to others

#### Scenario: Season badge
- **WHEN** a player finished a season first on the drum board and tenth in the common ranking
- **THEN** the season badge is not awarded
