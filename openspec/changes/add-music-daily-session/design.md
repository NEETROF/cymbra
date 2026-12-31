# Design

## Context

The path, the lesson player, the three practice places and the synchronisation of the course
progress exist. The session adds no exercise of its own: it chooses among them.

## Goals / Non-Goals

**Goals:** the same three activities on every device of an account; nothing to declare by
hand; usable offline and without an account.

**Non-Goals:** reminders, rewards or celebrations; a session for the drums; a server that
composes the session.

## Decisions

### D1. The app composes, the server only keeps facts
The server stores the goal and the activities done per day. The three activities are derived
from the progress, the places and the date by a pure function, so two devices with the same
facts show the same session, and a rule can change without a migration. *Alternative:* store
the composed session; it would need a rule for two devices that compose offline.

### D2. One call that joins
`SyncDay` sends what the server does not have and returns the whole day. Activities are only
ever added, and the goal with the latest change wins, so sending twice or late is harmless.

### D3. A day is the learner's local day
The device names the day of each activity. It is the day the practice streak uses.

### D4. What was done keeps its place
An activity done today stays in the session even when it would not be chosen any more: the
lesson is no longer the next one, the piece has freed its place.

### D5. A review is one exercise of a lesson
The lesson turns with the date, block after block, and its exercise with the week. Lessons
that only play pieces are left out. *Alternative:* review a whole unit; too long for a day.

### D6. A piece counts once played to its end
Whatever its score, and only if it held a place when the run ended: the session is about
pieces in progress. A lesson run or a passage does not count.

### D7. Guest and account are kept apart
As for the rest of the Music data, what a guest did stays on the device and is not carried
into the account.

### D8. An erasure wins
A call says the last erasure the device has applied. What dates from before is ignored.

## Risks / Trade-offs

- *An older server does not know the call* → the error is logged and the device goes on
  alone; what is unsent is kept.
- *Two devices with different lessons in their cache* → an activity unknown on a device is
  not listed there, and shows up once its catalogue is up to date.

## Migration Plan

The server goes first, with migration 0043, which only creates tables. Rolling back the app
leaves unused rows; rolling back the server leaves the session on each device.
