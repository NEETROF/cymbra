# Spec Delta

## ADDED Requirements

### Requirement: A listed score says its collections
The list of a player's own scores SHALL carry, for each score, the collections that hold it. The app
SHALL show the newest one on the card.

#### Scenario: One collection
- **WHEN** a score is in the collection "Concert de juin" only
- **THEN** its card shows "Concert de juin"

#### Scenario: Several collections
- **WHEN** a score is in three collections
- **THEN** its card shows the newest one 

#### Scenario: No collection
- **WHEN** a score is in no collection
- **THEN** its card shows nothing in that place
