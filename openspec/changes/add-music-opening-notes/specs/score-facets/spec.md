## ADDED Requirements

### Requirement: Opening notes derived and stored

The system SHALL derive, from the same parsed document as the other facets, a compact summary of
the opening notes of a score: clef, key signature, time signature, and the notes and rests of the
first bars, bounded in length. It SHALL start on the first note played, without the silence before
it. A client SHALL never supply it. A score whose opening cannot be
derived SHALL store no summary.

#### Scenario: Score added

- **WHEN** a piano score is uploaded or collected by the crawler
- **THEN** its record carries the notes of its first bars

#### Scenario: Piece that starts with a silence

- **WHEN** a score starts with empty bars or rests
- **THEN** its summary starts on the first note or hit played

#### Scenario: Drum score

- **WHEN** a drum score is added
- **THEN** its summary carries the hits of the first bar with their written positions

#### Scenario: Opening that cannot be derived

- **WHEN** the opening of an accepted score cannot be read
- **THEN** the score is stored without a summary, and the rest of its record is unaffected

### Requirement: Opening notes returned with the lists

Every list that returns catalogue scores or user scores SHALL return their opening notes when they
are known.

#### Scenario: Catalogue search

- **WHEN** a search returns a piece whose opening notes are stored
- **THEN** the result carries them, without another request

### Requirement: Existing scores completed once

Scores added before opening notes existed SHALL be completed by a one-off pass over their stored
files. The pass SHALL be repeatable and resumable without changing a summary already correct.

#### Scenario: Pass run twice

- **WHEN** the completion pass runs a second time
- **THEN** it reports every completed score as unchanged
