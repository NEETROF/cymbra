# Spec Delta

## MODIFIED Requirements

### Requirement: Adaptive Player Chrome
The player SHALL have a single bar at its top, holding the way back, the title, the transport, the speed
with its tempo, Wait Mode, the view modes and the settings. On phones, and in a window too narrow for
the words, Wait Mode and the view modes SHALL show icons only. On phones the bar SHALL be lower and use
smaller type. No control SHALL overflow or disappear at any supported size.

#### Scenario: Compact top bar on phones
- **WHEN** the player renders on a phone-class viewport
- **THEN** the bar is lower than on a tablet, its type is smaller, and Wait Mode and the view modes are
  icons with a spoken label

#### Scenario: Tablet/desktop chrome preserved
- **WHEN** the player renders on a tablet- or desktop-class viewport wide enough for the words
- **THEN** the bar keeps its full height and type, and Wait Mode and the view modes show their names

#### Scenario: Narrow window
- **WHEN** a desktop window is too narrow for the words
- **THEN** the same icons replace them and every control stays reachable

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
