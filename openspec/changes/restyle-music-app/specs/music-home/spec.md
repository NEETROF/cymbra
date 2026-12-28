# Spec Delta

## Purpose

The first screen of the Music app: what to play now, for the current instrument.

## ADDED Requirements

### Requirement: The home shows what to play now
The home SHALL show, for the current instrument, the piece played last with a way to resume it, the
other recent pieces, the next lesson when the instrument has lessons, and the week of practice. For the
drums it SHALL show the state of the kit instead of the lesson.

#### Scenario: Coming back
- **WHEN** a player who has played three pieces opens the app
- **THEN** the last one is first, with its best score and a button to resume it

#### Scenario: Changing instrument
- **WHEN** the player switches to the drums
- **THEN** the home shows their drum pieces and the state of the kit

### Requirement: A first piece is suggested to a new player
While the player has played nothing on the current instrument, the home SHALL suggest three included
pieces, the easiest level first, then the shortest. The order SHALL NOT depend on the player, the date
or the network. The suggestions SHALL disappear after the first piece played on that instrument.

#### Scenario: First visit
- **WHEN** a player without any run on the piano opens the home
- **THEN** three included piano pieces are suggested, beginner pieces first

#### Scenario: After the first piece
- **WHEN** the player has finished or abandoned a first run on the piano
- **THEN** the suggestions give way to that piece

### Requirement: The first pieces are never cut on a small screen
The button that leads to the catalogue SHALL never be cut: when the screen is too low for it, the page
SHALL get taller and scroll. The picture of the first lesson or of the kit SHALL stay readable in the
same way, on the first day and with the first pieces played.

#### Scenario: First visit on a small screen
- **WHEN** a player who has played nothing opens the home on a phone of 667 by 375 or a tablet of 1024 by 768, in any language, with the device text at its normal size or at 130 %
- **THEN** the button to choose a piece is whole inside its card and can be reached, by scrolling if needed

#### Scenario: First pieces on a small tablet
- **WHEN** a player who has played one to four pieces opens the home on a tablet of 1024 by 768, with the device text at its normal size or at 130 %
- **THEN** the card of the lesson or of the kit shows its picture, and the invitation to the community shows all its words, by scrolling if needed
