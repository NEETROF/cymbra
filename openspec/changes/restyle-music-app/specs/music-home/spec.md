# Spec Delta

## Purpose

The first screen of the Music app: what to play now, for the current instrument.

## ADDED Requirements

### Requirement: The home shows what to play now
The home SHALL show, for the current instrument, the piece played last with a way to resume it, the
other recent pieces, the next activity of today's session when the instrument has lessons, and the week
of practice. For the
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

### Requirement: The card of the latest piece stays whole in a narrower window
On a tablet or a computer, the card of the latest piece SHALL show its title beside its composer, and
the composer under the title when one line does not hold both. It SHALL show the button to resume on
the line of the score, and under the score, as wide as the card, when that line has no room for a
readable score and the button. The page SHALL get taller rather than crush the staff.

#### Scenario: Small tablet
- **WHEN** a player whose latest piece is « Arabesque n° 1 » opens the home on a tablet of 1024 by 768
- **THEN** the whole title is shown with its composer beside it, and the button is on the line of the score

#### Scenario: Long title
- **WHEN** the title and the composer do not hold on one line
- **THEN** the composer is under the title, and only a title longer than the card is cut

#### Scenario: Narrow window
- **WHEN** the window leaves the card no room for the score and the button on one line
- **THEN** the score and its bar have their own line, and the whole button is under them

### Requirement: The home is in one column on a small tablet held upright
When the page is too narrow for two columns, the home SHALL place its cards one under the other: the
latest piece or the first choice over the whole width, then the other pieces side by side or the first
lesson or the kit, the pieces to play again, the week and the community. The page SHALL scroll when the
screen is too low. A card of the kit too narrow for its picture beside its button SHALL leave it out.

#### Scenario: Small tablet held upright
- **WHEN** a player who has played five pieces opens the home on a tablet of 744 by 1133
- **THEN** the latest piece takes the whole width, and every small piece shows the start of its title and its score

#### Scenario: First pieces on a small tablet held upright
- **WHEN** a player who has played one piece opens the home on that tablet
- **THEN** the lesson or the kit shows its picture over the whole width, and the week is under it

### Requirement: The home says what waits for the network or the pieces
While the pieces of the account arrive, the home SHALL keep the places of its cards, empty, and SHALL say
to a screen reader that they are on their way. Without a network, a piece that is not on the device SHALL
say that it waits for the network, in place of its button. When none of the pieces shown on the home is
on the device, the row under the cards SHALL hold pieces that can be played at once.

#### Scenario: Pieces on their way
- **WHEN** the home opens before the pieces of the account have arrived
- **THEN** the places of the cards are shown empty, without the count of the streak

#### Scenario: Nothing recent on the device
- **WHEN** the player is offline and none of the six latest pieces is on the device
- **THEN** the latest piece says that it waits for the network, and the row offers three pieces that open without it

### Requirement: The home says that every lesson is done
Once every lesson of the instrument is done and today's session has nothing to propose, the card SHALL
say so and lead to the learning path, rather than offer a lesson again.

#### Scenario: Last lesson done
- **WHEN** the player has done every piano lesson, has nothing to do today and opens the home
- **THEN** the card says that all the lessons are done, and its button opens the path
