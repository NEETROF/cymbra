# Spec Delta

## ADDED Requirements

### Requirement: Catalogue pieces in collections
The backend SHALL let a player file a piece of the public catalogue in one of their own collections and take
it out, idempotently both ways. Filing SHALL NOT save the piece as a favourite. A piece the caller cannot see,
or a collection that is not theirs, SHALL be answered as unknown. The filed pieces SHALL be listed once each,
last filed first, with the collections each is in.

#### Scenario: Filed on one device, seen on another
- **WHEN** a player files a catalogue piece on their phone, then opens the app on their tablet
- **THEN** the piece is in the same collection there, and is not a favourite

#### Scenario: Not the player's collection
- **WHEN** a caller files a piece in a collection they do not own
- **THEN** the call answers that it does not exist, and nothing is filed

#### Scenario: A piece withdrawn from the catalogue
- **WHEN** a filed piece is no longer in the catalogue
- **THEN** it is absent from the list, and the collection stays

#### Scenario: An erased player
- **WHEN** a player erases their Music data or deletes their account
- **THEN** what they filed goes with their collections, and the catalogue is untouched

#### Scenario: An app installed before the update
- **WHEN** an older app lists the collections or the scores of one
- **THEN** the answers are the ones it received before
