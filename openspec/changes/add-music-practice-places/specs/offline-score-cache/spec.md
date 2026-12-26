# Spec Delta

## ADDED Requirements

### Requirement: Played pieces stay playable offline
Where the offline cache is available to the player, the app SHALL keep on the device the pieces
holding a place, the favourites and the 200 pieces played most recently. The limit SHALL count played
pieces only: a place or a favourite SHALL never be removed because of it.

#### Scenario: Replaying a mastered piece without a network
- **WHEN** a signed-in player opens offline a mastered piece played last week, never marked as a favourite
- **THEN** it opens and can be played, and its score is sent when the network returns

#### Scenario: More than 200 pieces
- **WHEN** a 201st piece is played, and the oldest one holds no place and is not a favourite
- **THEN** the oldest copy leaves the device, and its score stays in My scores

### Requirement: Pieces in progress follow the player before a disconnection
When online, the app SHALL download in the background the pieces that hold a place and are missing
from the device, for example because they were started on another one. A failure SHALL be silent and
retried later.

#### Scenario: Started on the tablet, continued on the phone
- **WHEN** a piece took a place on the tablet and the phone has been opened online since
- **THEN** the phone can play it offline

### Requirement: The app says when a piece is not on the device
Offline, a played piece without a local copy SHALL stay listed with its score and SHALL be marked as
needing the network. It SHALL NOT fail to open without an explanation.

#### Scenario: An older piece, offline
- **WHEN** the player selects offline a piece whose copy left the device
- **THEN** the app says that it will be playable when the network returns

### Requirement: A withdrawn piece leaves the device
When the server answers that a piece has been withdrawn from the catalogue, the app SHALL delete its
local copy. Its score SHALL stay in My scores.

#### Scenario: Withdrawn after it was played
- **WHEN** a kept piece has been withdrawn and the player opens it online
- **THEN** the copy is deleted, the app says that the piece is no longer available, and the score stays
