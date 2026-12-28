# Spec Delta

## Purpose

One persistent rail gives access to the main areas of the Music app.

## ADDED Requirements

### Requirement: A persistent rail reaches the main areas
Outside the player and lessons, the app SHALL show a rail with Play, Path when the instrument has
lessons, Catalogue, Community and Sounds, the instrument switch, the profile and the settings. On a
phone, the header of the home SHALL hold the profile and the settings instead. The current area SHALL be
marked by more than its colour. The app SHALL open on Play.

#### Scenario: Moving between areas
- **WHEN** the player selects Catalogue in the rail
- **THEN** the catalogue is shown, the rail stays in place and Catalogue is marked as current

#### Scenario: Full screen while playing
- **WHEN** a piece is open in the player
- **THEN** the rail is not shown

### Requirement: The rail respects what the player can use
The instrument switch SHALL appear only when drums are visible to the player. An area that
needs an account SHALL stay visible to a guest and SHALL offer sign-in.

#### Scenario: Drums switched off
- **WHEN** drums are not visible to the player
- **THEN** the rail shows no instrument switch

#### Scenario: A guest opens the community
- **WHEN** a guest selects Community
- **THEN** the rankings part explains what it offers and proposes to sign in, and the Discord invitation can be used without an account

### Requirement: Path is shown only for an instrument that has lessons
Path SHALL be in the rail only when the current instrument has at least one lesson, among those
shipped in the app or in the last list received from the server. The other areas SHALL close the gap.
Losing the network SHALL NOT change the rail. When the player changes instrument while in Path and
the new one has no lesson, the app SHALL show Play.

#### Scenario: Drums without a lesson
- **WHEN** the current instrument is the drums and no drum lesson exists
- **THEN** the rail shows Play, Catalogue, Community and Sounds, without a gap or a greyed entry

#### Scenario: The first drum lesson goes online
- **WHEN** the app receives a list with a drum lesson
- **THEN** Path appears for the drums without an app update

#### Scenario: Offline after a drum lesson was received
- **WHEN** the device goes offline after receiving a list with a drum lesson
- **THEN** Path stays in the rail for the drums

#### Scenario: Switching to the drums from Path
- **WHEN** the player is in Path for the piano and switches to drums that have no lesson
- **THEN** the app shows Play

### Requirement: Community gathers the Discord invitation and the rankings
The Community area SHALL show the season rankings of the current instrument, and the Discord invitation
whenever that invitation is available. When it is not available, the rankings SHALL use the freed room
and the area SHALL keep its name and its place in the rail.

#### Scenario: Opening the community
- **WHEN** a signed-in player selects Community and the invitation is available
- **THEN** the Discord invitation and the season rankings are on the same screen, without scrolling to find either

#### Scenario: The invitation is withdrawn
- **WHEN** the Discord invitation is switched off
- **THEN** Community shows the rankings alone, without an empty space

### Requirement: Nothing reachable before is lost
Every destination reachable from the former library bar and account menu SHALL remain reachable
in at most two steps from the rail: help, score upload, language, plan or account
management, legal pages and licences.

#### Scenario: Finding the help
- **WHEN** the player looks for the help from the home
- **THEN** it is reached in at most two steps
