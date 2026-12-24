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
