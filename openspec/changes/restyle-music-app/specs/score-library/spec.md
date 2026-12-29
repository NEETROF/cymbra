# Spec Delta

## REMOVED Requirements

### Requirement: Library Start Screen

**Reason**: the app opens on the home, and pieces are chosen in the catalogue.
**Migration**: see `music-home`. Included pieces are listed in the catalogue.

### Requirement: User's Contributed Scores In Library

**Reason**: the player's own scores move to the catalogue, under "Mes partitions".
**Migration**: same scores, same owner-only rule, see the requirement below.

### Requirement: Saved Catalog Scores In Library

**Reason**: a saved catalogue score is a favourite, listed under "Mes partitions".
**Migration**: scores already saved are the favourites. No data changes.

### Requirement: Score Hub Entry Point From The Library

**Reason**: the catalogue is an entry of the rail.
**Migration**: see `music-app-navigation` and `score-hub`.

## ADDED Requirements

### Requirement: The player's own shelf is in the catalogue
Under "Mes partitions", the catalogue SHALL list the scores the player added and the catalogue scores
they marked as favourite or filed in a collection. The favourites SHALL NOT take a practice place. In the panel of a
score, the heart SHALL only mean "favourite", full or empty, and "Supprimer", with a bin, SHALL only be
offered for a score the player added, which it deletes for good once confirmed.

#### Scenario: A favourite
- **WHEN** a player marks a catalogue score as favourite
- **THEN** it is listed under "Mes partitions" and under "Favoris", and no place is taken

#### Scenario: Taking a catalogue score off the shelf
- **WHEN** a player opens a catalogue score of the shelf and presses its full heart
- **THEN** it leaves the favourites and the shelf, and no other button of the panel does the same

#### Scenario: Deleting an added score
- **WHEN** a player presses "Supprimer" on a score they added
- **THEN** the app asks for a confirmation before deleting it, whether it is a favourite or not

#### Scenario: Scores saved before the update
- **WHEN** a player who had saved catalogue scores updates the app
- **THEN** those scores are listed under "Favoris"

#### Scenario: No account
- **WHEN** a guest opens "Mes partitions"
- **THEN** the app explains what it is for and proposes to sign in

### Requirement: A score is taken out of a collection where the collection is shown
While a collection is on screen, the panel of a score SHALL offer to take the score out of it, by its name,
without asking first and with a way to take it back. The panel SHALL name the collection a score is in, and
only count them from two.

#### Scenario: Taking a score out of a collection
- **WHEN** a player looks at a collection and presses "Enlever de « Concert de juin »" on one of its scores
- **THEN** the score leaves that collection only, stays in "Mes partitions", and a message offers "Annuler"

#### Scenario: Taking a score out without a network
- **WHEN** the server cannot be reached as the player takes a score out of a collection
- **THEN** the score stays in the collection and a short message says that it did not work

#### Scenario: A score in ten collections
- **WHEN** a player opens a score filed in ten collections
- **THEN** the panel says "Dans 10 collections", and "Ranger" lists them ticked, with a bar when the list scrolls

### Requirement: A catalogue score can be filed in a collection
The panel of a catalogue score SHALL offer "Ranger", as for a score the player added. Filing SHALL NOT make
the score a favourite, and SHALL list it under "Mes partitions". Taken out of its last collection, a score
that is not a favourite SHALL leave "Mes partitions". It SHALL always stay in the catalogue.

#### Scenario: Filing a catalogue score
- **WHEN** a player files a catalogue score in "Concert de juin"
- **THEN** it is listed in that collection and under "Mes partitions", and its heart stays empty

#### Scenario: Out of its last collection
- **WHEN** a player takes a catalogue score that is not a favourite out of its last collection
- **THEN** it leaves "Mes partitions" and is still found in the catalogue

#### Scenario: Out of its last collection, but a favourite
- **WHEN** a player takes a favourite catalogue score out of its last collection
- **THEN** it stays under "Mes partitions" and under "Favoris"

#### Scenario: Deleting the collection of a filed score
- **WHEN** a player deletes a collection holding catalogue scores that are neither favourites nor in another one
- **THEN** the window says first how many leave "Mes partitions" and stay in the catalogue
