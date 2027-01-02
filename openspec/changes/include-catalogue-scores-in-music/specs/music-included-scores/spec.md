## ADDED Requirements

### Requirement: Included pieces are catalogue scores

The app SHALL ship five piano pieces and five drum pieces, playable without a network or an account.
Each SHALL be a copy of an accepted catalogue score and SHALL use its catalogue id.

#### Scenario: First launch without a network

- **WHEN** a new player opens the app offline and picks an instrument
- **THEN** the included pieces of that instrument can be played

#### Scenario: Leaderboard

- **WHEN** a signed-in player finishes an included piece
- **THEN** the run counts for the leaderboard of that catalogue score

#### Scenario: Shown once

- **WHEN** the catalogue also returns an included piece
- **THEN** it appears once

### Requirement: Included pieces have a verified licence

A piece SHALL be included only when its source is recorded and its licence is public domain, CC0 or
CC-BY. The credits SHALL name the composer, the arranger and the licence, and an automated check
SHALL refuse an included file without a recorded source, an allowed licence or a matching checksum.

#### Scenario: Missing source

- **WHEN** an included file has no recorded source
- **THEN** the check fails and names the file

### Requirement: An included score is protected on the server

While a catalogue score is marked as included, the server SHALL refuse to reject it, hide it, replace
its file or delete it, whoever asks. An admin MAY lift the mark with a reason, which SHALL be audited.

#### Scenario: Trimming the catalogue

- **WHEN** a moderator rejects an included score
- **THEN** the server refuses, the score stays accepted, and the back office says why

#### Scenario: Rights claim

- **WHEN** an admin lifts the mark with a reason and then rejects the score
- **THEN** it leaves the catalogue, and both actions are in the audit log
