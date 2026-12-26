# Spec Delta

## Purpose

Opening a piece leads straight to playing it: settings are asked once per instrument, and the
first note starts the piece.

## ADDED Requirements

### Requirement: Settings are shown first once per instrument
The app SHALL show the play settings before the first piece opened with a given instrument on
a device, and SHALL open every later piece for that instrument directly on the player, seeded
with the remembered settings. Validating or closing the settings SHALL both count as set up.

#### Scenario: First piano piece
- **WHEN** a player with no recorded setup opens a piano piece
- **THEN** the settings are shown before playing

#### Scenario: Next piano piece
- **WHEN** a player who has been through the piano settings opens another piano piece
- **THEN** the player opens directly, with the remembered settings

#### Scenario: First drum piece after piano
- **WHEN** a player set up for the piano only opens a drum piece
- **THEN** the drum settings are shown once

#### Scenario: Updating from an earlier version
- **WHEN** a player already has persisted play settings from an earlier version and opens a piano piece
- **THEN** the piece opens directly

### Requirement: The first expected note starts the piece
A piece opened directly SHALL be armed at its effective start, with no countdown. The first
press of an expected note SHALL start the piece and SHALL be judged as part of the run. A
press of any other note before the start SHALL neither start the piece nor be judged.

#### Scenario: The first note counts
- **WHEN** a piece is armed and the player plays its first expected note
- **THEN** the piece starts and that note is recorded as played

#### Scenario: A wrong key before the start
- **WHEN** a piece is armed and the player plays a note that is not expected
- **THEN** the piece stays armed and no mistake is recorded

### Requirement: An unplugged instrument is announced without blocking
When a piece opens directly and no input instrument is available, the player SHALL say so and
SHALL offer a way to the input settings. On-screen play SHALL remain available, and the notice
SHALL disappear when an instrument connects.

#### Scenario: The keyboard is connected late
- **WHEN** the notice is shown and a keyboard connects
- **THEN** the notice disappears and the piece can be started from that keyboard

### Requirement: Settings are grouped in three tabs
The settings panel SHALL group its settings under three tabs, Play, Display and Sound, in that
order, for the piano and for the drums. Every play, display, input and sound setting available
before this change SHALL remain reachable from the panel. The tabs SHALL expose their selected
state to assistive technologies.

#### Scenario: Nothing is lost
- **WHEN** a player looks for the drum calibration, the input device or the reading aid
- **THEN** each one is reachable from one of the three tabs

### Requirement: The instrument row says what the app listens to
The instrument row of the settings SHALL say which instrument is connected and SHALL open the choice of
input. The choice SHALL offer the automatic choice first, then each connected instrument. For the piano,
when the microphone is available to the player, the row SHALL first ask between a cable and the
microphone. A chosen instrument that is unplugged SHALL give way to the automatic choice.

#### Scenario: Two keyboards
- **WHEN** two keyboards are connected and the player chooses the second
- **THEN** only the second one is listened to, on this piece and the next ones

#### Scenario: Microphone not available
- **WHEN** the microphone is switched off for this player, or the piece is for drums
- **THEN** the row opens the list of connected instruments directly

#### Scenario: The chosen keyboard is unplugged
- **WHEN** the chosen keyboard is unplugged and another one is connected
- **THEN** the app listens to the other one, without a question
