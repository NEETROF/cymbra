## ADDED Requirements

### Requirement: Beats Follow The Metre Of The Bar Being Played

The metronome SHALL divide each bar by the number of beats of the time signature
in force in that bar, so the beat spacing stays correct when a piece changes metre.

#### Scenario: A piece moves from 3/4 to 4/4
- **WHEN** a 3/4 bar is followed by a 4/4 bar at the same tempo
- **THEN** the first bar produces three beats and the second four, all equally
  spaced, with an accent on each bar's first beat
