# Spec Delta

## Purpose

A lesson can hand the learner to the real score player on a chosen piece with imposed
settings and a bar to clear, then take them back with the result, so the piano learning
path leads to playing pieces and not only to reading them.

## ADDED Requirements

### Requirement: A piece block opens the player with imposed settings
A course block of type `piece` SHALL open the score player on the referenced bundled or catalogue piece with the hands, the playback speed and the Wait Mode the block imposes, and with its metronome and reading aid to begin with.
Neither the first settings nor the guided tour SHALL be shown before such a run, and only the
notes of the hand asked for SHALL be drawn. The player's own saved preferences SHALL NOT be
modified by a lesson run.

#### Scenario: The run starts with the block's settings
- **WHEN** the learner starts a piece step imposing the right hand at 50 % speed with Wait Mode on
- **THEN** the player opens on the staff of that piece, at 50 % speed, with only the right hand drawn and awaited, and no first settings

#### Scenario: Free play is untouched afterwards
- **WHEN** the learner leaves the lesson run and opens a score from the library
- **THEN** that run starts from the player's own saved preferences, not the lesson's

#### Scenario: The imposed settings are visible but locked
- **WHEN** the learner opens the play settings during a lesson run
- **THEN** the hand, the speed and the waiting are shown as chosen by the lesson, and neither they nor a passage can be chosen

#### Scenario: The metronome and the names stay free
- **WHEN** the learner turns the metronome on or the names of the notes off during a lesson run
- **THEN** it applies to that run and the saved preferences do not change

### Requirement: A piece step has a goal that never blocks
Each `piece` block SHALL carry a goal as an overall synchronisation percentage, defaulting to 60 when absent.
The step SHALL be **passed** when the whole percentage shown to the learner meets the goal.
A step SHALL be skippable from the start and SHALL never block the lesson.

#### Scenario: Meeting the goal passes the step
- **WHEN** a run on a piece step with goal 60 ends at 84 %
- **THEN** the step says it is passed with 84 %, and offers to play again or to go on

#### Scenario: Missing the goal lets the learner choose
- **WHEN** a run ends at 48 % on a step with goal 60
- **THEN** the step is not passed, and playing again and going on are both offered

#### Scenario: Leaving the player without finishing
- **WHEN** the learner quits the player before the end of the piece
- **THEN** the step stays in its previous state and the lesson is shown again where it was

#### Scenario: Skipping at once
- **WHEN** the learner skips the step without playing
- **THEN** the lesson goes on to its next block

### Requirement: The end of a run in a lesson says the goal and the way back
During a lesson run the player SHALL say that it is a lesson, and the end of the run SHALL show the score, the goal and the first measures with the notes to work on in red.
Its main action SHALL be to go on with the lesson when the goal is reached, and to play again when
it is not. Both SHALL be offered in each case, with the notes to work on.

#### Scenario: Goal reached
- **WHEN** a lesson run ends at or above the goal
- **THEN** the main action goes back to the lesson with the result applied to the step

#### Scenario: Goal missed
- **WHEN** a lesson run ends under the goal
- **THEN** the page says how much is missing, its main action plays again with the same imposed settings, and going on stays available

### Requirement: A lesson run is not a run of a piece
A lesson run SHALL NOT take or free a practice place, enter a ranking, award points, ask for a rating, or appear among the played pieces.
It SHALL count as practice for the day. The pieces added for the lessons SHALL appear in no list of
the app.

#### Scenario: The three places are left alone
- **WHEN** a learner whose three places are held plays the piece of a lesson
- **THEN** the lesson opens, and the places and the scores of the pieces do not change

#### Scenario: The day counts
- **WHEN** a signed-in learner finishes a lesson run on a day without other practice
- **THEN** the day counts for the streak

### Requirement: Passed state and best result are persisted across devices
The app SHALL persist, per course, whether its piece steps have been passed and the best
overall synchronisation percentage reached on them. When signed in these SHALL be recorded
server-side and read back on other devices; a guest MAY keep them locally until sign-in.
Passed SHALL be set on the first pass and kept; the best percentage SHALL only ever rise.
Recording SHALL NOT block the lesson. A result sent by a device that has not applied the last erasure
of Music data SHALL be ignored.

#### Scenario: A pass shows on another device
- **WHEN** a signed-in learner passes a course's piece step on one device
- **THEN** the path on another device shows that course as passed

#### Scenario: The best never regresses
- **WHEN** a learner who reached 90 % on a piece step later ends a run at 75 %
- **THEN** the recorded best stays 90 and the course stays passed

#### Scenario: Erased data does not come back
- **WHEN** a device that missed an erasure of Music data sends the result of a piece step
- **THEN** the server acknowledges it and records nothing

#### Scenario: Each step keeps its own result
- **WHEN** a lesson has two piece steps and only the first was passed
- **THEN** the second is not shown as passed

#### Scenario: A course without piece steps records nothing new
- **WHEN** a course with no piece step is completed
- **THEN** only its completion is recorded, as before

### Requirement: The path presents the piece to play
On the learning path, the lesson that closes a unit SHALL be one of its lessons, and when it is next the path SHALL show the title and the first measures of its piece.
The unit SHALL count as finished only with that lesson. Lessons already completed SHALL stay completed.

#### Scenario: A unit finished before this change
- **WHEN** a learner had completed the six lessons of a unit before its piece was added
- **THEN** the path says six lessons out of seven and presents the piece as the next lesson

### Requirement: Each unit closes with a piece lesson it has prepared
The piano path content SHALL end each unit with a piece lesson whose piece uses only
notes, clefs, rhythmic figures and accidentals already taught in that unit or earlier.
Pieces SHALL come from the bundled scores or from catalogue pieces whose licence allows
redistribution. A chain of steps on one piece SHALL end with a free-run step at full tempo
with Wait Mode off.

#### Scenario: A unit's closing piece fits its content
- **WHEN** the content corpus is validated
- **THEN** every unit's closing piece lesson references a piece whose notes and rhythms are within that unit's taught set, and the validation fails otherwise

#### Scenario: Older apps skip piece blocks
- **WHEN** an app that predates this change opens a lesson containing a piece block
- **THEN** the block is skipped and the rest of the lesson runs

#### Scenario: A piece unavailable offline does not trap the learner
- **WHEN** the device is offline and the step's piece is not cached
- **THEN** the step shows that the piece is not available offline and still offers to continue
