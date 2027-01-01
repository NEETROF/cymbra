# Spec Delta

## Purpose

A short session for each day on the learning path: what to do now, how much makes a day,
and what was already done.

## ADDED Requirements

### Requirement: The path proposes three activities a day
The learning path of the piano SHALL propose three activities for today: the next lesson, a
piece in progress taken from the practice places, and a review.
A kind with nothing to propose SHALL leave its place to another. Once every lesson is done,
the session SHALL be two pieces and a review.
Among the pieces in progress the easiest SHALL come first, then the shortest.

#### Scenario: In the middle of the path
- **WHEN** a learner has done some lessons and has a piece in progress
- **THEN** the session lists the next lesson, that piece and a review

#### Scenario: A hard piece played last
- **WHEN** a learner last played a long advanced piece and has an easy one in progress
- **THEN** the session proposes the easy one

#### Scenario: The very first day
- **WHEN** a learner has done no lesson and has no piece in progress
- **THEN** the session lists the first three lessons, with their numbers

#### Scenario: Every lesson is done
- **WHEN** every lesson is done and two pieces are in progress
- **THEN** the session lists both pieces and a review

### Requirement: A review is one exercise of a lesson already done
A review SHALL open a single exercise of a lesson done before today, and SHALL return to the
path at its end without completing the lesson again.
The lesson SHALL change from day to day, and SHALL be the same on every device.

#### Scenario: Doing the review
- **WHEN** the learner succeeds in the exercise and goes on
- **THEN** the path is back and the review is ticked

#### Scenario: Skipping the exercise
- **WHEN** the learner skips the exercise
- **THEN** the path is back and the review is not ticked

### Requirement: The paper shows the activity to do now
The foot of the path SHALL show the first activity not done yet, with a button that starts
it. Every activity of the day SHALL also open by touching it, in any order.

#### Scenario: One activity is done
- **WHEN** the lesson of the day is done
- **THEN** the paper shows the piece, and the lesson is ticked in the list

### Requirement: An activity ticks itself
An activity SHALL count as done when it is done, wherever it was opened from: a lesson
completed for the first time, a piece in progress played to its end whatever the score or
for three minutes in the day, an exercise reviewed.
The three minutes SHALL be those when the piece is under way on this device, in one go or
several, at any speed and on any passage. The paper of a piece SHALL say how long is left.

#### Scenario: A piece opened from the home
- **WHEN** the learner plays to its end a piece that holds a place, opened from the home
- **THEN** a piece is ticked in today's session

#### Scenario: A long piece
- **WHEN** the learner plays a piece of a quarter of an hour for two minutes, pauses, and plays
  one minute more
- **THEN** a piece is ticked in today's session

#### Scenario: A lesson taken again
- **WHEN** the learner goes through a lesson that was already done
- **THEN** nothing is ticked

### Requirement: A ring shows how long the piece of the day was played
While the piece of today's session is played, the bar of the player SHALL show a ring that
fills over the three minutes, from what was already played today, beside the settings whatever
the format. It SHALL NOT be there for
another piece, or in a lesson.
Once the piece is done a check SHALL take its place for the rest of the day, without stopping
the piece or moving the controls.
The paper of the path SHALL show the same ring for a piece already begun today.

#### Scenario: Pausing
- **WHEN** the learner plays the piece of the day for one minute and pauses
- **THEN** a third of the ring is filled, and it does not move until the piece goes on

#### Scenario: Three minutes are reached
- **WHEN** the learner reaches the third minute while playing
- **THEN** the ring becomes a check, which stays, and the piece goes on

#### Scenario: Opening a piece already done today
- **WHEN** the learner opens the piece of the day after it was ticked
- **THEN** the check is there from the start

### Requirement: The ring explains itself
A long press on the ring SHALL pause the piece and say what the ring is, with the minutes
left. On the check it SHALL say that the piece already counts for today and can go on.
A short touch SHALL do nothing.

#### Scenario: Asking what the ring is
- **WHEN** the learner holds a finger on the ring
- **THEN** the piece pauses and an explanation opens under the ring, closed by its cross or by
  a touch beside it

### Requirement: The learner sizes the day
The learner SHALL choose how many activities make a day, from one to three, two to begin
with. The three activities SHALL stay proposed whatever the goal.
The goal shown SHALL NOT be more than the number of activities proposed.

#### Scenario: Changing the goal
- **WHEN** the learner touches the count of the day and picks three
- **THEN** the count is out of three, today and the days after

### Requirement: Reaching the goal closes the day without closing the session
Once the goal is reached the path SHALL say that it is done for today, with the days in a
row when they are known, and SHALL offer what is left without asking for it.

#### Scenario: One activity is left
- **WHEN** two activities out of three are done with a goal of two
- **THEN** the day is said to be done, and the third activity can still be started

#### Scenario: Nothing is left
- **WHEN** the three activities are done
- **THEN** the learner is invited to come back tomorrow

### Requirement: Each local day has its own session
A new session SHALL start at midnight on the clock of the device, even while the app is open.
A day without any activity SHALL cost nothing.

#### Scenario: Midnight
- **WHEN** the day changes while the path is open
- **THEN** nothing is ticked any more and the activities are those of the new day

### Requirement: The session is the same on every device of an account
With an account, the goal and the activities done SHALL be kept on the server and joined
between devices. Without the network they SHALL be kept and sent once it is back, asking
again with growing delays while the server does not answer. So SHALL a finished lesson.
However often the network comes and goes, one question at most SHALL be under way and one
more at most SHALL follow it.
Without an account they SHALL stay on the device. The latest goal chosen SHALL win.

#### Scenario: Two devices
- **WHEN** a lesson is done on the phone and the tablet opens the path the same day
- **THEN** the lesson is ticked on the tablet and both propose the same activities

#### Scenario: Offline
- **WHEN** an activity is done without the network
- **THEN** it is ticked at once, and sent when the network is back

#### Scenario: The network is announced too early
- **WHEN** the device says the network is back and the first try fails
- **THEN** the activity and the lesson are sent by a later try, without the player doing anything

#### Scenario: The network comes and goes
- **WHEN** the network is lost and found ten times while the server has not answered yet
- **THEN** one question is under way and a single one follows it, not ten

### Requirement: An erasure of the Music data erases the session
Erasing the Music data or the account SHALL erase the goal and the activities done, on the
server and on the devices. What a device sends from before the erasure SHALL be ignored.

#### Scenario: Another device was offline
- **WHEN** a device sends activities done before an erasure asked for elsewhere
- **THEN** the server keeps none of them

### Requirement: The home leads to the next activity
For the piano, the home SHALL show the next activity of today's session and how many are
done, and its button SHALL open that activity.
Before the first piece and the first lesson it SHALL show the first lesson instead. Once the
goal is reached it SHALL say so and lead to the path.

#### Scenario: Coming back during the day
- **WHEN** one activity out of two is done and the learner opens the home
- **THEN** the card names the next one and says one out of two

#### Scenario: Goal reached
- **WHEN** the goal of the day is reached and the learner opens the home
- **THEN** the card says that today is done, and its button names the path and opens it
