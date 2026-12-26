# Spec Delta

## MODIFIED Requirements

### Requirement: Countdown And Scored Run Anchor To The Effective Start

The countdown and the opening of a scored run SHALL be triggered by a fresh start at the
effective start position, not only at absolute zero. The countdown SHALL apply only to a start
from the play control, with the playhead frozen at the effective start until it ends. A piece
started by its first note SHALL open its scored run on that note.

#### Scenario: Countdown and run open for a trimmed start
- **WHEN** Wait Mode is off, the piece has leading rests, and the player starts playback from
  the top with the play control
- **THEN** the get-ready countdown runs with the playhead frozen at the effective start, a
  scored run opens, and the first note begins after the countdown reaches zero

#### Scenario: Scored run opens even though the playhead is not at zero
- **WHEN** a run starts from the top with the playhead seeded at a non-zero effective start
- **THEN** the scored run still opens (the run-start condition keys off the effective start,
  not absolute zero)

#### Scenario: Wait Mode still skips the countdown
- **WHEN** Wait Mode is on and playback starts from the top of a piece with leading rests
- **THEN** no countdown is shown and the gate freezes at the first note's onset after the
  lead-in

#### Scenario: The first note opens the run
- **WHEN** a piece with leading rests is armed and the player plays its first note
- **THEN** no countdown is shown and the scored run opens on that note
