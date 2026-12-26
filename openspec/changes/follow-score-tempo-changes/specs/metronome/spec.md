## ADDED Requirements

### Requirement: Beats follow a changing tempo

Metronome beats SHALL fall on the written beats of the bar when the tempo changes, including when it
changes inside the bar; a bar's beats SHALL NOT be assumed equal in duration.

#### Scenario: The tempo halves mid-bar
- **WHEN** a 4/4 bar starts at 120 and changes to 60 on its third beat
- **THEN** its beats fall at 0, 500, 1,000 and 2,000 ms from the start of the bar

### Requirement: The Tempo chip shows the tempo being played

The Tempo chip SHALL show the score's tempo at the playhead, as a whole number, and SHALL update when
playback, a seek or a loop reaches another tempo. Its width SHALL NOT change with the number.

#### Scenario: Playback reaches a new tempo
- **WHEN** the playhead moves from a passage at 80 to one at 144
- **THEN** the chip changes from 80 to 144 without moving its neighbours
