# music-data-erasure Specification

## Purpose
TBD - created by archiving change add-music-data-erasure. Update Purpose after archive.
## Requirements
### Requirement: A player can erase their Music data and keep their account
The app SHALL let a signed-in player erase all their Music data without deleting their Cymbra account. The
action SHALL be shown in the settings directly above the account deletion, and SHALL NOT be shown to a guest.
It SHALL ask for a confirmation that names what is erased, says that it is final and applies to every device,
and says that published content, the Cymbra account and the other apps do not change.

#### Scenario: Confirmed erasure
- **WHEN** a signed-in player confirms "Erase my data"
- **THEN** the server holds no Music data of that player, the device shows the emptied state, a short message
  confirms it, and the player is still signed in

#### Scenario: Not confirmed
- **WHEN** the player chooses "Keep my data"
- **THEN** nothing is erased on the server or on the device

#### Scenario: The server cannot be reached
- **WHEN** the erasure fails for any reason
- **THEN** nothing is erased on the device and a clear message says so, without a technical error

### Requirement: The server erases only the caller's Music data
The server SHALL erase, in one transaction, every Music record of the authenticated caller and queue the
removal of their stored private files. It SHALL NOT take the player's identity from the request, and SHALL
leave the account, the public profile, the sessions, the plans and the other apps' data unchanged. Repeating
the erasure SHALL succeed.

#### Scenario: Other players and other modules
- **WHEN** one player erases their Music data
- **THEN** the Music data of every other player and the account records of that player are unchanged

#### Scenario: Private files
- **WHEN** the player had private scores and private sounds
- **THEN** one removal job per file is queued, for the store that holds that file

#### Scenario: A failure part-way
- **WHEN** one step of the erasure fails
- **THEN** nothing is erased and no mark is recorded

### Requirement: Published and moderation records survive the erasure
The server SHALL keep the catalogue scores and sounds the player published, attributed as before, and the
moderation records, including the takedown fingerprints. A content report made by the player SHALL be kept
without their identity.

#### Scenario: A published score
- **WHEN** a player who published a score in the catalogue erases their Music data
- **THEN** the score is still listed and playable

#### Scenario: A removed upload
- **WHEN** an upload of the player was taken down before the erasure
- **THEN** its fingerprint is still recognised afterwards

### Requirement: Every Music table that names a user has a stated treatment
The erasure and the account deletion SHALL read the same list of Music tables. An automated check SHALL fail
when a migration adds a column that names a user and the list neither erases it nor gives a reason to keep it.

#### Scenario: A forgotten table
- **WHEN** a migration adds a Music table with a user column and nobody updates the list
- **THEN** the check fails and names the table and its column

### Requirement: Erased data does not come back
The server SHALL record the time of the erasure and SHALL acknowledge, without storing or rewarding it, any
play or practice session dated at or before it. It SHALL do the same with a course completion from a device
that has not seen the erasure.

#### Scenario: An offline queue delivered late
- **WHEN** an app sends a session played before the erasure
- **THEN** the server acknowledges it, and no session, points, streak or engagement is recorded

#### Scenario: Playing again
- **WHEN** the player plays a piece after the erasure
- **THEN** the session is recorded and rewarded as for a new player

#### Scenario: An installed app that does not know the erasure
- **WHEN** an app without this change sends its old course completions after the erasure
- **THEN** the server acknowledges them and records none

### Requirement: Every device empties itself at its next contact
The app SHALL compare the server's erasure time with the one it has seen before it sends any Music data, at
launch, at sign-in and when it returns to the foreground. When the server's is newer it SHALL first empty its
local Music data. It SHALL keep the session and the device settings.

#### Scenario: A second device
- **WHEN** a second signed-in device contacts the server after the erasure
- **THEN** its queued sessions, courses, imported sounds and offline scores are emptied before anything is sent

#### Scenario: Device settings
- **WHEN** a device empties itself
- **THEN** the language, theme, calibration, instrument choices and usage consent are unchanged

#### Scenario: The state cannot be read
- **WHEN** the device cannot read the erasure time
- **THEN** it sends nothing and empties nothing, and tries again at the next contact

### Requirement: Screens show the emptied state at once
After an erasure the app SHALL show every Music screen in its empty state without a restart.

#### Scenario: Going back to the home page
- **WHEN** the player erases their data and returns to the home page
- **THEN** the favourites, courses, streak, points and rankings are those of a new player

