# Spec Delta

## MODIFIED Requirements

### Requirement: Sync Gauge Display
While a scored run is active, the player SHALL show the share of right notes. Over the piano cascade, the
drum cascade and the stage of a tablet or a computer it SHALL be a large figure in the top left corner,
with the notes right in a row under it from the second one. In the staff and the full score, in
every view mode on a phone, and for the drums under 900 points wide, it SHALL be a figure in the top bar. It SHALL NOT take a touch meant for
the play surface nor reserve width in the engraving. When no scored run is active it SHALL be hidden.

#### Scenario: Chip visible during a scored run
- **WHEN** a scored run is active in any view mode
- **THEN** the current percentage is shown once

#### Scenario: Chip hidden when not scoring
- **WHEN** no scored run is active
- **THEN** no percentage is shown

#### Scenario: Chip visible in Wait Mode
- **WHEN** a scored run is active with Wait Mode on
- **THEN** the percentage is shown and follows the run

#### Scenario: Nothing floats over the play surface
- **WHEN** a scored run is active in the full score
- **THEN** the percentage is in the top bar and the engraving uses the full width
