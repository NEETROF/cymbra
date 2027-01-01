# Spec Delta

## Purpose

A player finds the pieces they have played, and their best scores, on every device.

## ADDED Requirements

### Requirement: The server lists the pieces a player has played
The server SHALL return to the signed-in player, and to nobody else, the pieces they have played, latest
first, at most 200. Each piece SHALL carry the last date played, the best score on the whole piece when there
is one, and its names in every language, level, instrument, opening notes and time signature. A piece included
in the app SHALL be given by its id alone. The call SHALL change nothing.

#### Scenario: A player on a second device
- **WHEN** a player who has played a piece at 45 % and then at 72 % asks for their pieces
- **THEN** the piece is listed once, with 72 % and the date of the latest run

#### Scenario: Someone else's runs
- **WHEN** two players have played the same piece
- **THEN** each one receives their own best and date only

### Requirement: Only a run of the whole piece gives a best
A run known to be of one hand or of part of the kit SHALL NOT count for the best score, and SHALL count as
played. So SHALL a practice run, which has no score. A run whose detail is no longer kept SHALL count as a
run of the whole piece.

#### Scenario: One hand only
- **WHEN** a player has finished a piece only with the right hand, at 85 %
- **THEN** the piece is listed without a best score

#### Scenario: Part of the kit
- **WHEN** a player has played a drum piece only with some pads muted
- **THEN** the piece is listed without a best score

#### Scenario: An old run
- **WHEN** the detail of a run at 64 % was removed after its 90 days
- **THEN** 64 % counts for the best

### Requirement: A piece that cannot be opened is not listed
The answer SHALL leave out, without its name, any piece the player can no longer open: removed, withdrawn
from the catalogue, the private score of someone else, or a drum piece without access to the drums. Such a
piece SHALL NOT use one of the 200.

#### Scenario: Withdrawn since
- **WHEN** a piece the player has played is no longer accepted in the catalogue
- **THEN** it is absent from the answer, and so is its name

#### Scenario: Another player's private score
- **WHEN** a recorded run names the private score of another player
- **THEN** it is absent from the answer

### Requirement: A piece known under two ids is listed once
A player's own score that was accepted into the catalogue and its catalogue piece SHALL be one piece, with
both ids, the highest best and the latest date.

#### Scenario: Proposed then accepted
- **WHEN** a player has played their own score at 80 %, and its accepted catalogue piece at 60 %
- **THEN** one piece is listed, at 80 %

### Requirement: The device and the server lists meet
At launch, at sign-in and when the network returns, the app SHALL merge the pieces of the server into those
the device holds for that account: the highest best, the latest date, each piece once. No piece of the device
SHALL be lost. When there is no answer, including from a server without this call, the list of the device
SHALL stay as it is, without a message. A piece kept before its opening
notes were known SHALL take those of the server.

#### Scenario: Played on both
- **WHEN** the device has a piece at 50 % played today and the server has it at 70 % played last week
- **THEN** it shows 70 %, played today

#### Scenario: Opening notes known since
- **WHEN** the device kept a piece without opening notes and the server now gives them
- **THEN** its card shows them, also offline at the next launch

#### Scenario: Not sent yet
- **WHEN** a piece was played offline and its run was not sent yet
- **THEN** it is still listed after the answer

#### Scenario: Older server
- **WHEN** the server does not know the call
- **THEN** the home shows the pieces of the device

### Requirement: Played pieces belong to one account
The pieces of an account SHALL NOT appear for another account or for a guest, even when the account changes
while the answer is on its way. The pieces a guest has played SHALL NOT be added to an account.

#### Scenario: The account changes meanwhile
- **WHEN** a player signs out and another signs in before the answer to the first one arrives
- **THEN** the second one does not see the pieces of the first one

#### Scenario: Guest signs in
- **WHEN** a guest who has played a piece signs in
- **THEN** the pieces of the account are shown, without the one played as a guest

### Requirement: Erased pieces do not come back
After an erasure of the Music data, no erased piece SHALL be listed again, on any device of the account. An
answer to a question asked before the erasure SHALL be dropped, even when it arrives while the device is being
emptied.

#### Scenario: An answer on its way
- **WHEN** the player erases their data while the answer is on its way
- **THEN** the list stays empty when it arrives

#### Scenario: Another device
- **WHEN** the data was erased on another device, and this one contacts the server
- **THEN** its own list is emptied, and stays empty

### Requirement: A known player is not welcomed as a new one
When a signed-in player is online and the device knows no piece of the account, the home SHALL wait for the
first answer before it welcomes a new player, for two seconds at most. It SHALL NOT wait for a guest,
offline, or when the device already has pieces.

#### Scenario: First launch after the update
- **WHEN** a player who has played on the former version opens the new one, and the server answers in time
- **THEN** the first home they see has their latest piece

#### Scenario: No answer
- **WHEN** the server has not answered after two seconds
- **THEN** the home for a new player is shown, and the pieces appear if the answer comes later
