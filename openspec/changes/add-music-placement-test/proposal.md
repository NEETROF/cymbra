# Proposal

## Why

The learning path starts at middle C for everybody. Someone who already reads the treble
clef has to go through some twenty lessons they know, or to look for theirs one by one. Most
give up before they find it.

## What Changes

- **A question at the first opening of the path**: have you played the piano before? A
  beginner starts at the first lesson, with nothing else to do.
- **A placement test of six short exercises**, one for each of the first six units, two
  minutes at most. It stops after two failures in a row and gives no score.
- **The path starts at the right unit.** The lessons before it are shown as already
  acquired: they stay open, and do not count as done.
- **The test can be taken later, or again**, from the path.
- **The same on every device.** Where the path starts is kept with the account, works
  offline, and goes with an erasure of the Music data.

The drums are not concerned: they have no lessons yet.

## Capabilities

### New Capabilities
- `music-placement-test`: when the test is offered, what it asks, where it places the
  learner, and what an acquired lesson is.

### Modified Capabilities

None. Today's session (`music-daily-session`) proposes the next lesson of the path as
before; which one is next is defined here.

## Impact

- Server: migration 0044 (one table) and one additive field in each message of `SyncDay`;
  the table is part of the erasure of the Music data and of the account.
- App: the learning path, the next lesson everywhere it is proposed, a new full-screen test.
- No existing contract changes. An app that meets an older server keeps the starting point
  on the device and sends it later.

## Drawings

`Refonte-test-question`, `-notes`, `-rythme`, `-deux-mains`, `-alterations`, `-resultat`,
`-debut` and `Refonte-parcours-acquis`, in three formats and both themes.
