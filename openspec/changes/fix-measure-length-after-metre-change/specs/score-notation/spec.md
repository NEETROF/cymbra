## ADDED Requirements

### Requirement: Per-Measure Time Signature

The parser SHALL record on each measure the time signature in force there, carried
forward from the last declared change. The playback timing SHALL give each measure
the length of its own time signature, or the length of its content when that runs
longer. A later time signature SHALL NOT change the length of an earlier measure.

#### Scenario: Metre change keeps every bar at its own length
- **WHEN** a 2/4 bar is followed by a 4/4 bar and the score is derived for playback
- **THEN** the second bar starts two quarter notes after the first, with no added
  silence

#### Scenario: Content longer than the signature
- **WHEN** a measure's notes run past the length its time signature gives
- **THEN** the measure lasts as long as its notes

#### Scenario: Head of the scrolling staff
- **WHEN** the playhead enters a measure with a new time signature
- **THEN** the head of the scrolling staff shows that time signature

#### Scenario: Notes and cursor share the bar's own length
- **WHEN** a page view draws a measure of a piece that changes metre
- **THEN** its notes and its playhead cursor are placed by that measure's own length
