# Spec Delta

## REMOVED Requirements

### Requirement: Authenticated-only hub entry point

**Reason**: a guest now reaches the catalogue, limited to the included pieces.
**Migration**: replaced by the requirement below. A guest still makes no call to the server.

## ADDED Requirements

### Requirement: The catalogue is open to everyone, limited without an account
The catalogue SHALL be reachable by every player. Without an account it SHALL list the pieces shipped in
the app for the current instrument, without a request to the server, followed by an invitation to create
an account.

#### Scenario: A guest opens the catalogue
- **WHEN** a guest opens the catalogue for the piano
- **THEN** the included piano pieces are listed and playable, and the invitation follows them

#### Scenario: Signed in
- **WHEN** a signed-in player opens the catalogue
- **THEN** the whole catalogue is listed and searchable
