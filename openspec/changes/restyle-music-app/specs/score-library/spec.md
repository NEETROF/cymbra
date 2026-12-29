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
they marked as favourite, with a filter for the favourites and one for each collection. Each SHALL open,
be removed or be deleted as before. The favourites SHALL NOT take a practice place. In the panel of a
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
