# Spec Delta

## REMOVED Requirements

### Requirement: Authenticated-only hub entry point

**Reason**: a guest now reaches the catalogue, limited to the included pieces.
**Migration**: replaced by the requirement below. A guest still makes no call to the server.

### Requirement: Hub constrains by instrument

**Reason**: the menu's instrument switch decides for the whole app, so the catalogue has no instrument
filter of its own.
**Migration**: replaced by "The catalogue follows the menu's instrument" below.

## ADDED Requirements

### Requirement: The catalogue is open to everyone, limited without an account
The catalogue SHALL be reachable by every player. Without an account it SHALL list the pieces shipped in
the app for the current instrument, without a request to the server, followed by an invitation to create
an account.

#### Scenario: A guest opens the catalogue
- **WHEN** a guest opens the catalogue for the piano
- **THEN** the included piano pieces are listed and playable, and the invitation follows them

#### Scenario: Signed in
- **WHEN** a signed-in player opens the catalogue
- **THEN** the whole catalogue is listed and searchable

### Requirement: The account offer stays whole on a small screen
The catalogue without an account SHALL show the words and both buttons of the account offer whole on
every supported screen. With little room the drawing of the offer SHALL shrink, then leave; on a small
tablet the offer SHALL also be narrower. The title SHALL stay on one line, with the count under it on a
small tablet. On phones the count SHALL be short, as in "5 included".

#### Scenario: Common phone
- **WHEN** a guest opens the catalogue on a phone 844 points wide and 390 high
- **THEN** the sentence of the offer and both buttons are whole, under smaller notes

#### Scenario: Small tablet
- **WHEN** a guest opens the catalogue on a tablet 960 points wide and 600 high
- **THEN** the title is on one line, the count is under it, and the offer is whole

### Requirement: The filters set are visible on the player's shelf
Under "Mes partitions", the filters set in the catalogue SHALL keep applying, and each one SHALL be shown
and removable there. A filter the app cannot judge for the player's scores (chords, tuplets, dotted notes)
SHALL be left out of the shelf, neither applied nor shown.

#### Scenario: A level set in the catalogue
- **WHEN** a player sets a level, then opens "Mes partitions"
- **THEN** only their scores of that level are listed, and the level can be removed there

#### Scenario: Coming from an import
- **WHEN** a player goes from a finished import to their scores
- **THEN** the whole shelf is listed, without the search, filters, favourites or collection shown before

### Requirement: The catalogue follows the menu's instrument
The catalogue and "Mes partitions" SHALL list the scores of the instrument chosen in the menu, and SHALL
offer no instrument filter of their own. A player's score whose instrument is unknown SHALL be listed
under the piano. While drums are not visible to the player, no instrument SHALL be asked for: the server
already withholds them.

#### Scenario: The menu's instrument is followed
- **WHEN** a player for whom the drum feature is visible switches the menu to the drums
- **THEN** the catalogue and "Mes partitions" list drum scores only

#### Scenario: The drum feature is not visible
- **WHEN** a player for whom the drum feature is not visible browses the catalogue
- **THEN** results are not constrained by instrument, and no instrument is offered

### Requirement: A shelf empty for one instrument only says so
When all the scores of a shelf are for the other instrument, the app SHALL say that there is nothing for
the current one, and SHALL NOT say that the player has no scores.

#### Scenario: Scores for the other instrument only
- **WHEN** a player who only added piano scores opens "Mes partitions" with the drums chosen
- **THEN** the app says there is nothing for the drums, not that they have no scores

### Requirement: The places of the catalogue are one press away
The catalogue SHALL show its three places, "Catalogue", "Favoris" and "Mes partitions", on one row, in every
format. The collections SHALL be chosen in the "Filtres" panel, first, with "Gérer" beside them, and SHALL
NOT add a row of their own. On a phone, "Filtres" SHALL count the filters set.

#### Scenario: Reaching the favourites
- **WHEN** a player on the catalogue presses "Favoris"
- **THEN** their favourites are listed, without going through "Mes partitions"

#### Scenario: Choosing a collection on a phone
- **WHEN** a player chooses "Concert de juin" in the "Filtres" panel
- **THEN** its scores are listed, and "Concert de juin", with a cross, takes the place of "Mes partitions"

#### Scenario: Leaving a collection
- **WHEN** a player presses the cross of the collection shown
- **THEN** the whole of "Mes partitions" is listed again
