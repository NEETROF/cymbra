# Spec Delta

## MODIFIED Requirements

### Requirement: Pre-Start Countdown

The system SHALL show a 3 → 2 → 1 → GO countdown over the player when **free-run** playback
(Wait Mode off) starts from the beginning of a piece **with the play control**. The playhead
SHALL stay frozen until it ends, and GO SHALL disappear before the first note. The countdown
SHALL last the same **wall-clock** time at any speed. Presses made during it SHALL NOT be
scored. It SHALL NOT be shown in Wait Mode, when resuming mid-piece, or when the first note
starts the piece.

#### Scenario: Countdown precedes a free-run fresh start

- **WHEN** the player starts free-run playback from the beginning with the play control
- **THEN** a 3…2…1…GO countdown is shown, the playhead stays at the start until it ends, and
  playback begins when it reaches zero

#### Scenario: Countdown duration is independent of the transport speed

- **WHEN** the player starts free-run playback from the beginning at a transport speed
  other than 1x — at either the slowest or the fastest setting
- **THEN** the countdown takes the same wall-clock time to reach zero as it does at 1x,
  and this holds for each lap of a measure-range practice loop that re-arms it

#### Scenario: Wait Mode skips the countdown

- **WHEN** the player starts playback from the beginning with Wait Mode on
- **THEN** no countdown is shown (the cascade waits at the first onset instead)

#### Scenario: Warm-up presses during the countdown are not scored

- **WHEN** the player presses a key while the countdown is running
- **THEN** the press is not recorded as a judgment by the scorer

#### Scenario: Resuming mid-piece skips the countdown

- **WHEN** the player resumes playback after pausing mid-piece
- **THEN** no countdown is shown and playback continues immediately

#### Scenario: The first note replaces the countdown

- **WHEN** Wait Mode is off and the player starts an armed piece by playing its first note
- **THEN** no countdown is shown and the piece starts on that note

#### Scenario: Each step animates

- **WHEN** the countdown runs
- **THEN** each step fades and scales in, centred over the player
