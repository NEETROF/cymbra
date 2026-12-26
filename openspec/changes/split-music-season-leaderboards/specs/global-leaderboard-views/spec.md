# Spec Delta

## ADDED Requirements

### Requirement: The season views follow the current instrument
The season screen and the standing on the profile SHALL show the board of the current instrument.
Changing instrument SHALL keep the chosen mode and season. A board without any player SHALL show its
empty state.

#### Scenario: Switching to the drums
- **WHEN** a player on a past season's piano board switches to the drums
- **THEN** the drum board of the same season and mode is shown

#### Scenario: Nobody yet
- **WHEN** no player has a drum result this season
- **THEN** the empty state invites the player to be the first

### Requirement: The player can read a past season
The season screen SHALL let the player choose the current season, with the days left, or any closed
season, newest first, named by its first day. A closed season SHALL show its final ranking, the player's
own final place, and a sentence saying that it no longer changes. A season without a result on the
current instrument SHALL stay in the list and SHALL show the empty state.

#### Scenario: Choosing a past season
- **WHEN** the player chooses the season of 2 November
- **THEN** the final ranking of that season is shown, with the place they finished at

#### Scenario: The player did not take part
- **WHEN** the player chooses a closed season in which they have no result
- **THEN** the ranking is shown and says that they did not play that season

#### Scenario: Back to the current season
- **WHEN** the player leaves the leaderboards and comes back
- **THEN** the current season is shown
