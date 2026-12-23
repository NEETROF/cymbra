# Spec Delta

## Purpose

One persistent rail gives access to the main areas of the Music app.

## ADDED Requirements

### Requirement: A persistent rail reaches the main areas
Outside the player and lessons, the app SHALL show a rail with Play, Path, Catalogue,
Leaderboards and Sounds, the instrument switch and the profile. The current area SHALL be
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

#### Scenario: A guest opens the leaderboards
- **WHEN** a guest selects Leaderboards
- **THEN** the area explains what it offers and proposes to sign in

### Requirement: Nothing reachable before is lost
Every destination reachable from the former library bar and account menu SHALL remain reachable
in at most two steps from the rail: help, score upload, language, plan or account
management, legal pages and licences.

#### Scenario: Finding the help
- **WHEN** the player looks for the help from the home
- **THEN** it is reached in at most two steps
