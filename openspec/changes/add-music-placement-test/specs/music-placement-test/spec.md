# Spec Delta

## Purpose

A short test that finds the lesson a learner should start at on the learning path of the
piano, without a mark and without touching the progress.

## ADDED Requirements

### Requirement: The path asks once whether the learner has played before
The first opening of the learning path SHALL ask whether the learner has played the piano
before, when no lesson is done and the question was never answered on any device.
Closing the question SHALL count as being a beginner.

#### Scenario: A beginner
- **WHEN** the learner says they are a beginner, or closes the question
- **THEN** the path starts at the first lesson and the question does not come back

#### Scenario: Lessons already done
- **WHEN** a learner who has completed a lesson opens the path
- **THEN** nothing is asked

#### Scenario: A second device
- **WHEN** the question was answered on another device of the account
- **THEN** it is not asked again

### Requirement: The test has six short exercises
The test SHALL give one exercise for each of the first six units, the easiest first, with
the number of the exercise and without a timer, a score or points.
It SHALL last two minutes at most, and SHALL stop after two failures in a row.

#### Scenario: Two failures in a row
- **WHEN** the learner fails two exercises one after the other
- **THEN** the test ends and shows where to start

#### Scenario: Time is up
- **WHEN** two minutes have passed
- **THEN** the test ends and places the learner by what was passed

### Requirement: An exercise forgives one mistake
An exercise SHALL be passed with one wrong note at most. A second mistake, or saying that
one does not know, SHALL go on to the next exercise without any reproach.

#### Scenario: One wrong key
- **WHEN** the learner presses one wrong key, then plays every note
- **THEN** the exercise is passed

#### Scenario: Not knowing
- **WHEN** the learner says they do not know
- **THEN** the next exercise is shown and no message speaks of a failure

### Requirement: The first exercise failed says where to start
The learner SHALL start at the first lesson of the unit of the first exercise failed, even
when a later one is passed. With the six passed, they SHALL start at the last unit.

#### Scenario: Failing the fourth exercise
- **WHEN** the first three are passed and the fourth is failed
- **THEN** the path starts at the first lesson of the fourth unit

#### Scenario: Failing the first one
- **WHEN** the first exercise is failed
- **THEN** the path starts at the first lesson

### Requirement: Lessons before the starting point are already acquired
The lessons before the starting point that are not completed SHALL be shown as already
acquired. They SHALL stay open, SHALL NOT count as completed, and SHALL NOT be proposed as
the next lesson by the path, the home, today's session or the end of a lesson.

#### Scenario: The next lesson
- **WHEN** the path starts at the fourth unit
- **THEN** the home and today's session propose its first lesson

#### Scenario: Doing an acquired lesson
- **WHEN** the learner completes an acquired lesson
- **THEN** it is shown as done, like any other

### Requirement: The test can be taken again and erases nothing
The path SHALL offer to take the test at any time, or to take it again. Leaving it before
its end SHALL change nothing, and its result SHALL never undo a completed lesson.

#### Scenario: Leaving the test
- **WHEN** the learner closes the test before the end
- **THEN** the path starts where it did before

#### Scenario: A lower result
- **WHEN** a learner with lessons done takes the test again and starts lower
- **THEN** every lesson done stays done

### Requirement: The starting point follows the account
The starting point SHALL be the same on every device of the account, the latest answer
winning, and SHALL work offline. That of a guest SHALL stay on the device.
Erasing the Music data SHALL erase it.

#### Scenario: Offline
- **WHEN** the test is taken without a network
- **THEN** the path starts at the right lesson, and the account receives it later
