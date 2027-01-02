# music-path-celebrations Specification

## Purpose
TBD - created by archiving change add-music-path-celebrations. Update Purpose after archive.
## Requirements
### Requirement: A finished lesson is celebrated on its staff
The app SHALL turn the note of the lesson just finished green, make the lines of the staff vibrate, and then light up the note of the next lesson.

#### Scenario: A lesson in the middle of a unit
- **WHEN** the learner finishes a lesson and others of its unit are left
- **THEN** its note turns green, the lines vibrate, and the note of the next lesson lights up

### Requirement: A finished unit has a screen of its own
The app SHALL say that the unit is finished when its last lesson left is done for the first time, close the staff with a double bar, and offer the next unit.

#### Scenario: The last lesson of a unit
- **WHEN** the learner finishes the only lesson left in a unit
- **THEN** the screen names the unit, its notes hop in turn, a double bar closes the staff, and one button goes on with the next unit

#### Scenario: A lesson taken again
- **WHEN** the learner finishes again a lesson of a unit already finished
- **THEN** the screen says that the lesson is finished, not the unit

### Requirement: A finished path has a screen of its own
The app SHALL say that the path is finished when no lesson is left, close the staff with the final bar, and offer to choose a piece.

#### Scenario: The last lesson of the path
- **WHEN** the learner finishes the only lesson left and touches "choose a piece"
- **THEN** the catalogue opens

### Requirement: The goal of the day is celebrated on the path
The app SHALL close the ring of the day and make the check land once, the first time the path is on screen after the activity that reached the goal.

#### Scenario: The last activity
- **WHEN** the learner comes back to the path from the activity that reached the goal
- **THEN** the ring closes, turns green, and the check of the day lands

#### Scenario: A day already full
- **WHEN** the app starts on a day whose goal is reached, or the goal is lowered to what is done
- **THEN** the ring is full and nothing moves

### Requirement: A celebration never holds the learner back
The app SHALL keep a celebration under two seconds, without sound, with every button answering from the start and at most one light vibration.

#### Scenario: Going on at once
- **WHEN** the learner touches a button while the celebration plays
- **THEN** the button does what it says at once

#### Scenario: Animations reduced
- **WHEN** the device is set to reduce animations
- **THEN** the final picture shows directly

