# music-sign-out

## ADDED Requirements

### Requirement: Signing out sends what is left first
Signing out SHALL first send what the account does not have, for a few seconds at most, saying how
many items are left, and SHALL then sign out by itself. With nothing left it SHALL sign out at once.
The player SHALL be able to give up meanwhile, and then stays signed in.

#### Scenario: Nothing left
- **WHEN** the account has everything and the player signs out
- **THEN** they are signed out without a window

#### Scenario: A lesson left
- **WHEN** a finished lesson was not sent and the player signs out with network
- **THEN** it is sent, and they are signed out without another tap

#### Scenario: Given up
- **WHEN** the player cancels while it is sent
- **THEN** they stay signed in

### Requirement: The player chooses when it cannot be sent
When the server does not answer, or without network, the app SHALL say how many items were not sent
and that they stay on the device for this account. It SHALL offer to sign out all the same and to
stay; it SHALL offer to try again when there is network.

#### Scenario: The server does not answer
- **WHEN** the sending ends without an answer
- **THEN** the player can try again, sign out all the same, or close the window and stay

#### Scenario: Without network
- **WHEN** the player signs out without network and something is left
- **THEN** the window says so at once

### Requirement: Nothing sent stays on the device
Signing out SHALL erase from the device what the account has: pieces in progress, finished lessons and
their scores, activities of the day. Imported sounds SHALL stay, for their account. What was not sent
SHALL stay too, and SHALL leave the next time this account is opened there.

#### Scenario: Left without sending
- **WHEN** the player signs out all the same, then signs in again with network
- **THEN** what was left is sent to their account

### Requirement: Each account sees its own
Lessons, scores, activities and imported sounds kept on a device SHALL show only to the account they
belong to. Those of a guest, or kept before this rule, SHALL go to the first account that signs in.

#### Scenario: Two players on a tablet
- **WHEN** a player signs out with a lesson not sent and another one signs in
- **THEN** the other does not see that lesson, and it is not sent to their account

#### Scenario: Started without network
- **WHEN** the app starts without network with a session kept
- **THEN** it shows what the device keeps for that account
