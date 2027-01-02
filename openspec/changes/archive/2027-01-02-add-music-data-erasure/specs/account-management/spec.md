# Spec Delta

## ADDED Requirements

### Requirement: Account deletion covers every Music record
The account deletion SHALL erase the same Music data as the Music-only erasure, including the ratings the
player gave, and SHALL remove the player's identity from the content reports they made. It SHALL also remove
the record of an earlier Music erasure. What the player published in the catalogue SHALL stay online.

#### Scenario: Ratings and reports
- **WHEN** a player who rated a score and reported another deletes their account
- **THEN** the rating is gone, and the report remains without a reporter

### Requirement: The account deletion window points to the Music-only erasure
The account deletion window SHALL say that the account is deleted in every Cymbra app, and SHALL name the
action to use to start again in Music only.

#### Scenario: A player who only wants to start again
- **WHEN** a player opens the account deletion window
- **THEN** the text names "Erase my Music data" as the way to start again in Music only
