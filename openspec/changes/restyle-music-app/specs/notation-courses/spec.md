## ADDED Requirements

### Requirement: The first courses are shipped in the app

The first piano courses, and only them, SHALL also be shipped in the app, so a player without an
account or a network can take them. For a signed-in player the server's version SHALL prevail.

#### Scenario: First lesson without an account

- **WHEN** a player without an account opens the first piano course offline
- **THEN** it opens from the copy shipped in the app

### Requirement: An exercise shows what was missed

A lesson exercise SHALL tell the player what went wrong, not only that something did. From the
second miss on the same question, a wrong key SHALL be named and SHALL stay marked until the next
key. A rhythm to redo SHALL show which taps were missed. Both SHALL be told in words as well as by
colour. Neither SHALL undo the progress already made, and the way to skip an exercise is unchanged.

#### Scenario: Second wrong key

- **WHEN** the player presses a wrong key for the second time on the same note
- **THEN** the sentence names that key, and the key stays marked with its name until the next one

#### Scenario: First wrong key

- **WHEN** the player presses a wrong key for the first time on a note
- **THEN** the key is marked for a moment and is not named

#### Scenario: A rhythm with one missed tap

- **WHEN** a rhythm is not passed because one tap was missed
- **THEN** the note of that tap is marked on the written rhythm, and the sentence says which tap to take again

#### Scenario: A rhythm with too many taps

- **WHEN** a rhythm is not passed although every note was tapped
- **THEN** the sentence says that there were too many taps, and no note is marked

## MODIFIED Requirements

### Requirement: Courses are stored on the server and delivered to the app

Course content SHALL be stored **server-side in the database** as a manifest (a JSON blob) with
metadata, and delivered to the app over gRPC (a list endpoint and a fetch-by-id endpoint). The app
SHALL fetch courses from the server and MAY cache them locally for offline use. See "The first
courses are shipped in the app" for the one exception. First-party courses SHALL be provisioned by seeding the
database.

#### Scenario: The app lists courses from the server

- **WHEN** the home screen loads
- **THEN** the app obtains the available courses from the server (or its local cache), not from the shipped copies

#### Scenario: A course's content is fetched on demand

- **WHEN** the user opens a course
- **THEN** its manifest is fetched from the server (or cache) and run by the lesson player

#### Scenario: Cached courses work offline

- **WHEN** the device is offline and a course was previously fetched
- **THEN** the cached course can still be opened and taken
