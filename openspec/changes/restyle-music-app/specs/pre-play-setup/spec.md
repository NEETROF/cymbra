## MODIFIED Requirements

### Requirement: Setup modal contents

The modal SHALL show the score's information — title, composer, difficulty, and
the key signature, time signature and tempo when known (missing values are
omitted, not shown as defaults). It SHALL let the user choose which hands to play
(left / right / both), adjust the playback tempo, toggle the metronome, choose the
note reading aid level (off / note name), and see and
select the MIDI input device. The hand choice SHALL be offered only when the piece
has more than one staff; for a single-staff piece it SHALL be omitted and the
selection stays at both.

#### Scenario: Score information is shown

- **WHEN** the modal is shown for a score with a known composer, difficulty, key,
  time signature and tempo
- **THEN** those details are displayed, and any detail the score does not carry is
  omitted rather than shown as a placeholder/default

#### Scenario: Hand choice hidden for a single-staff piece

- **WHEN** the modal is shown for a single-staff piece
- **THEN** the hand chooser is not offered and the selection stays at both

#### Scenario: MIDI device is shown and selectable

- **WHEN** the modal is shown
- **THEN** an auto option and a row per available MIDI input port are shown and
  can be selected; when no device is detected the platform-appropriate guidance
  is shown (the Android USB-OTG / charge-only-cable advice, otherwise a plain
  no-device state)

#### Scenario: Reading aid level is shown and selectable

- **WHEN** the modal is shown
- **THEN** the note reading aid offers the two levels (off / note name), with the currently persisted level preselected
