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

### Requirement: An exercise accepts what the learner did right

A lesson exercise SHALL NOT refuse a right answer because of how it was given. A tap within the
tolerance of the first note counts even when it comes before the start. A chord played on an
instrument adds to the notes already found and takes none away. When a step asks
for middle C, the on-screen keyboard SHALL show it as the C nearest the middle.

#### Scenario: First tap a little early

- **WHEN** the first note of a rhythm is tapped slightly before the count-in ends
- **THEN** it counts as that note, while taps earlier in the count-in are ignored

#### Scenario: Whole chord played again

- **WHEN** a wrong chord was played on the instrument and the player then plays the right one whole
- **THEN** the chord is accepted at once

#### Scenario: Middle C on the screen

- **WHEN** a step asks for middle C, alone or among other notes
- **THEN** no other C of the on-screen keyboard is nearer its middle

### Requirement: An answer is not given away

The place or the look of an answer SHALL NOT tell that it is the right one. The answers of a
question are shown in an order that does not depend on which one is right, the same each time. A
note with a sharp or a flat SHALL NOT be the only name offered with that sign.

#### Scenario: Questions written with the right answer first

- **WHEN** a player takes the shipped lessons, whose right answers are written first
- **THEN** the right answers appear in different places from one question to another

#### Scenario: Naming F sharp

- **WHEN** the note to name is F sharp
- **THEN** F and another sharp are among the names offered

### Requirement: A lesson staff cancels a sharp or a flat

A lesson staff SHALL draw a natural sign in front of a plain note when the same line or space was
altered earlier on that staff. A note the key signature already describes gets no sign.

#### Scenario: B, B flat, then B

- **WHEN** a staff shows B, B flat and B again
- **THEN** the last B carries a natural sign, and the first one none

### Requirement: A picture and its words stand together

A diagram MAY carry a localized sentence over it and another under it. A question about the length of
notes MAY show one note for each answer, over the answers and in their order. The notes SHALL NOT tell
the right answer before the player has answered. A lesson written without these fields SHALL work as
before.

#### Scenario: Diagram with its explanation

- **WHEN** a lesson opens on the diagram of the five lines
- **THEN** the sentence that explains it is on the same step

#### Scenario: Notes over the answers

- **WHEN** a question asks which note lasts the longest
- **THEN** each note is over its name in the same colour, and the right one lights up once answered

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
