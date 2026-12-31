# Design

## Context

The path has seven units of seven lessons. The progress lists the lessons completed, and
today's session is already shared between devices by one call, `SyncDay`.

## Goals / Non-Goals

**Goals:** find a sensible first lesson in two minutes; never make a beginner feel tested;
never erase or invent progress.

**Non-Goals:** a mark, points or a certificate; a precise measure of the level; a test for
the drums; exercises edited from the back office.

## Decisions

### D1. The starting point is kept apart from the progress
A single record says which lesson the path starts at. Acquired lessons are derived from it:
those before it that are not completed. *Alternative:* mark them completed; the progress
would then say something false, and taking the test again could not undo it.

### D2. It travels with today's session
`SyncDay` gains one optional field each way. The latest answer wins, as for the goal of the
day. *Alternative:* a new service; it would repeat the offline queue, the erasure and the
account rules for one row.

### D3. The exercises are in the app
Each one belongs to a unit by its slug. The test is offered only if the path starts with
those six units, in that order, and another one follows. A server with another path simply
does not offer it.

### D4. The first failure places
The learner starts at the unit of the first exercise failed, even when a later one is right:
a gap in the middle is better filled. Six exercises passed lead to the last unit.

### D5. One mistake is forgiven
One wrong note, or one beat missed or added, does not fail an exercise. "I do not know" and
a second mistake do. Nothing is said about a failure.

### D6. Two hands are read, not timed
Both notes of a chord are awaited, in any order. A computer without a piano has one pointer
and cannot press two keys at once.

### D7. The question is asked once
Any answer is recorded, the cross included, with an empty lesson when the test was not
taken. The path waits for the first exchange with the server before asking, so a second
device of the account does not ask again.

## Risks / Trade-offs

- *An older server ignores the field* → the starting point stays on the device, and is sent
  again until the server says it knows it.
- *Two devices take the test offline* → the latest one wins.
- *Units reordered later* → the test stops being offered until it is updated.

## Migration Plan

The server goes first, with migration 0044, which only creates a table. Rolling back the app
leaves unused rows.
