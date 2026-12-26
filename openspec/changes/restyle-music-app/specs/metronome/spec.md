# Spec Delta

## ADDED Requirements

### Requirement: The tempo is shown with the speed
Wherever the player can change the speed, the app SHALL show the tempo that results from it, in beats
per minute, next to the speed. In the player bar and the passage chooser it is a short mark under the
speed (a note, an equals sign and the number); in the play settings it is written in words. Changing
the speed SHALL update both together. The number SHALL be the tempo the piece is really played at.

#### Scenario: Reading the tempo while playing
- **WHEN** a piece at 120 beats per minute is open at 100 %
- **THEN** the speed control shows 100 % and, under it, 120

#### Scenario: Slowing down
- **WHEN** the player lowers the speed of that piece to 50 %
- **THEN** the speed control shows 50 % and 60

#### Scenario: Understanding the number
- **WHEN** the player opens the play settings
- **THEN** the speed line gives the same tempo in words, as beats per minute

### Requirement: Metronome switch in the play settings
The play settings SHALL hold a labelled switch that turns the metronome on and off, for piano and
drums and in every view mode. It replaces the player header's Tempo chip as the control; the tempo
itself stays in the player bar, with the speed. The switch SHALL show the current on/off state. The
choice is a user preference and SHALL persist while playback is paused or stopped (it is not cleared
by pausing).

#### Scenario: The switch enables the metronome
- **WHEN** the metronome is off and the user turns its switch on in the play settings
- **THEN** the metronome becomes enabled and the switch shows its active state

#### Scenario: The switch disables the metronome
- **WHEN** the metronome is on and the user turns its switch off
- **THEN** the metronome becomes disabled and the switch shows its inactive state

#### Scenario: Available in every view mode
- **WHEN** the player opens the play settings from any view mode
- **THEN** the metronome switch is there and works the same way

#### Scenario: Enabled state survives pause
- **WHEN** the metronome is enabled and the user pauses playback
- **THEN** the metronome stays enabled (it resumes ticking when playback resumes)

## MODIFIED Requirements

### Requirement: Audible And Visual Beat
Each beat event SHALL be expressed both audibly and visually. Audibly, the beat SHALL sound a short
metronome click, with the accented downbeat distinct from normal beats. Visually, the speed and tempo
control of the player bar SHALL pulse on each beat (an accent pulse on the downbeat) so the beat is
visible in every view mode without depending on a mode-specific cursor.

#### Scenario: Beat clicks and pulses together
- **WHEN** a beat event fires with the metronome enabled
- **THEN** a click sounds and the speed and tempo control pulses for that beat

#### Scenario: Accent is distinguishable
- **WHEN** a downbeat fires
- **THEN** its click and pulse are distinct from those of a normal beat

#### Scenario: Visible in every view mode
- **WHEN** the metronome is enabled in any view mode
- **THEN** the pulse is visible the same way in each mode

## REMOVED Requirements

### Requirement: Metronome Toggle From The Tempo Chip
**Reason**: the redesigned player bar has no Tempo chip; a labelled switch says what it does.
**Migration**: "Metronome switch in the play settings" keeps the same preference and behaviour, and
"The tempo is shown with the speed" keeps the number in the player bar.
