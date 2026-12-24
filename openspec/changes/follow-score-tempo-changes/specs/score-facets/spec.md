## ADDED Requirements

### Requirement: The tempo facet is the main tempo

The tempo facet SHALL hold the score's main tempo in quarter notes per minute (see `music-score-tempo`),
not the raw number of its first mark. It SHALL stay unknown when the score carries no usable tempo.

#### Scenario: A half-note mark
- **WHEN** a score marked half note = 84 is ingested
- **THEN** its tempo facet records 168

#### Scenario: A piece with a slow introduction
- **WHEN** a score with a short introduction at 40 and the rest at 160 is ingested
- **THEN** its tempo facet records 160

### Requirement: Existing scores receive the main tempo

The system SHALL provide a maintenance pass that recomputes the tempo facet of stored catalogue and user
scores from their files. It SHALL report its changes without writing by default, write only on explicit
request, change no other field, and skip a file it cannot read.

#### Scenario: Dry run
- **WHEN** the pass runs without the explicit request to write
- **THEN** it reports how many scores would change and changes none

#### Scenario: Running it twice
- **WHEN** the pass has been applied and runs again
- **THEN** it reports no change
