# music-sync-status Specification

## Purpose
TBD - created by archiving change add-music-sync-line. Update Purpose after archive.
## Requirements
### Requirement: The profile says what is still to send
The player's own profile SHALL say how many things done on this device the account does not have:
plays, finished lessons, activities of the day, the goal and the placement, and one for the
pieces in progress. Those of another account SHALL NOT count. It SHALL say nothing when there is
none, nor for a guest, nor on the profile of another player.

#### Scenario: A lesson finished without an answer of the server
- **WHEN** a lesson was finished, the server did not get it, and the player opens their profile
- **THEN** the line says that one item is still to send

#### Scenario: A play that leaves at once
- **WHEN** something is sent within three seconds
- **THEN** the line does not show

#### Scenario: Restarted without network
- **WHEN** the app restarts before a finished lesson was sent
- **THEN** it still counts

### Requirement: A tap sends it at once
The line SHALL send everything when it is pressed. While that is under way it SHALL say so and
SHALL NOT start another sending. Once everything was sent it SHALL say so for a moment, then go
away.

#### Scenario: Pressed ten times
- **WHEN** the line is pressed ten times in a row
- **THEN** each thing is sent once

### Requirement: The line says why it waits
Without network the line SHALL say that the items leave when it returns, and SHALL NOT be a
button. When the server did not answer a sending asked for, it SHALL say that the app tries again
by itself, and SHALL offer to try again.

#### Scenario: The network returns
- **WHEN** the network returns while the line waits for it
- **THEN** the line can be pressed again, unless everything left by itself

