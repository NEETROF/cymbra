# music-offline-profile Specification

## Purpose
TBD - created by archiving change keep-music-profile-offline. Update Purpose after archive.
## Requirements
### Requirement: The last profile is shown without network
The player's own profile SHALL be shown as it was last read on the device when there is no network,
with the day and the time it was read. That of another player SHALL NOT be kept. When none was read on
the device, the page SHALL say that it cannot be shown.

#### Scenario: Opened in airplane mode
- **WHEN** the player read their profile yesterday and opens it without network
- **THEN** it is shown, with the line that says there is no network and that it is from yesterday

#### Scenario: Things are still to send
- **WHEN** there is no network and three things are still to send
- **THEN** the line that counts them also says when the profile was read

#### Scenario: The choice of who sees it
- **WHEN** the kept profile is shown
- **THEN** who sees the profile cannot be changed from its page

### Requirement: The profile is read again when the network returns
The app SHALL read the profile again by itself when the network returns while the kept one is shown,
and SHALL keep showing that one until the answer. It SHALL try a few times, then say that the profile
cannot be loaded.

#### Scenario: The network returns
- **WHEN** the network returns and the server answers
- **THEN** the profile of now replaces the kept one and the line goes away

### Requirement: The kept profile belongs to its account
The kept profile SHALL be shown to its account alone, and SHALL be erased when that account signs out
or erases its Music data.

#### Scenario: Signed out
- **WHEN** the player signs out
- **THEN** their profile is no longer on the device

