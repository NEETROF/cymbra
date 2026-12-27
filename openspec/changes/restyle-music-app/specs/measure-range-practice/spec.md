# Spec Delta

## MODIFIED Requirements

### Requirement: In-game transport measure rewind
Holding down the control that goes back to the start SHALL move the playhead to the start of the measure
containing it when the playhead is meaningfully past that start, and otherwise to the start of the
previous measure, so repeated presses stack one measure at a time. The rewind SHALL be clamped at the
run's **effective start** (the active range's first measure on a selective run, else the top of the
piece). Each rewind SHALL silence held voices, reset Wait-Mode gate state, and discard any in-flight
scored run; a run that was rewound SHALL NOT produce a score, summary, or upload. The playing/paused state
SHALL be preserved across a rewind. Holding SHALL do nothing when the piece has no measure table.

#### Scenario: Tap mid-measure returns to the top of that measure
- **WHEN** the playhead is meaningfully inside measure `m` and the user holds the control
- **THEN** the playhead moves to the start of measure `m` and playback state is unchanged

#### Scenario: Taps stack back one measure at a time
- **WHEN** the playhead sits at the start of measure `m` and the user holds the control
- **THEN** the playhead moves to the start of measure `m − 1`

#### Scenario: Rewind clamps at the effective start
- **WHEN** the playhead is at the run's effective start and the user holds the control
- **THEN** the playhead stays at the effective start

#### Scenario: A rewound run is never scored
- **WHEN** a scored full run is in flight and the user holds the control
- **THEN** the in-flight scored run is discarded and playback continues unscored

#### Scenario: Wait-Mode gate state resets on rewind
- **WHEN** Wait Mode is blocked on an onset and the user holds the control
- **THEN** held-note and gate latches are cleared and the cascade resumes from the rewound position

#### Scenario: A tap still goes back to the start
- **WHEN** the user taps the control
- **THEN** the piece goes back to its start, waiting for the first note

#### Scenario: Disabled without a measure table
- **WHEN** the piece has no measure table and the user holds the control
- **THEN** nothing happens
