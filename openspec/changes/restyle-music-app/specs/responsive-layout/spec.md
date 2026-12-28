# Spec Delta

## ADDED Requirements

### Requirement: Piece And Measure In The Player Bar
The line under the title SHALL hold the composer, except on phones, and the measure being played. When
they do not fit together, the composer SHALL leave, not the measure; when "Measure 41 of 41" does not fit
either, "41 / 41" SHALL stand for it, and a screen reader SHALL still say the whole sentence. A title
SHALL never be cut inside a number.

#### Scenario: Little room for the piece
- **WHEN** the player renders a drum piece on a phone 667 points wide, in the last of 41 measures
- **THEN** the line under the title reads "41 / 41", and a screen reader says "Measure 41 of 41"

### Requirement: Player Bar On Two Lines
On a tablet or in a desktop window under 900 points wide, the bar SHALL take two lines, in every view and
for both instruments: the way back, the title, the line under it, the score and the settings above; the
transport, the speed, Wait Mode and the view modes below. Wait Mode SHALL keep its name there while it
fits.

#### Scenario: Upright small tablet
- **WHEN** the player renders on a tablet 744 points wide and 1133 high, in the full score of a drum piece
- **THEN** the title, the composer, the measure and the score are whole, above the buttons

## MODIFIED Requirements

### Requirement: Adaptive Player Chrome
The player SHALL have a single bar at its top, holding the way back, the title, the transport, the speed
with its tempo, Wait Mode, the view modes and the settings. On phones, and in a window under 1100 points
wide, Wait Mode and the view modes SHALL show icons only, except Wait Mode in a bar on two lines. On phones the bar SHALL be lower and use
smaller type. No control SHALL overflow, touch another or disappear at any supported size.

#### Scenario: Compact top bar on phones
- **WHEN** the player renders on a phone-class viewport
- **THEN** the bar is lower than on a tablet, its type is smaller, and Wait Mode and the view modes are
  icons with a spoken label

#### Scenario: Tablet/desktop chrome preserved
- **WHEN** the player renders on a tablet- or desktop-class viewport wide enough for the words
- **THEN** the bar keeps its full height and type, and Wait Mode and the view modes show their names

#### Scenario: Narrow window
- **WHEN** a tablet or a desktop window is less than 1100 points wide
- **THEN** the same icons replace the words and every control stays reachable

#### Scenario: Controls never overflow
- **WHEN** the player renders on the smallest supported phone landscape viewport
- **THEN** back, back to the start, play, speed, Wait Mode, view modes and settings are all visible
  without horizontal overflow

#### Scenario: Instrument state
- **WHEN** no instrument is connected
- **THEN** the dot on the settings button changes colour and its spoken label says so

## REMOVED Requirements

### Requirement: Adaptive Transport Bar
**Reason**: the redesigned player has no separate transport bar.
**Migration**: its controls are in the top bar, under "Adaptive Player Chrome"; on phones the keyboard
still reaches the bottom edge.
