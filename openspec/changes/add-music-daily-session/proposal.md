# Proposal

## Why

The learning path says which lesson comes next, but not how much makes a good day, nor
that a piece already started or a lesson already done deserves another look. A learner who
opens the app without a plan either repeats the same piece or stops after one lesson. A
short session, the same on every device, gives each day a beginning and an end.

## What Changes

- **Today's session on the path.** At its foot, a paper shows the activity to do now and a
  card lists the three of the day: the next lesson, a piece in progress, and one exercise of
  a lesson already done. Any of them opens at once, in any order.
- **A goal the learner sizes.** One, two or three activities a day, two to begin with. The
  three stay proposed whatever the goal.
- **Activities tick themselves**, wherever they were done in the app.
- **The home leads to it.** The card of the next lesson becomes the next activity of the day.
- **The same on every device.** The goal and what was done are kept with the account, work
  offline, and go with an erasure of the Music data.

The drums are not concerned: they have no lessons yet.

## Capabilities

### New Capabilities
- `music-daily-session`: what today's session proposes, its goal, how an activity counts as
  done, and how it is shared between devices.

### Modified Capabilities

None. The card of the home is described in `music-home`, still in the change
`restyle-music-app`, and is updated there.

## Impact

- Server: migration 0043 and a new service with one call, `SyncDay`; both tables are part
  of the erasure of the Music data and of the account.
- App: the foot of the path, the card of the home, a review mode of the lesson player, and a
  local record of the day.
- No existing contract changes. An app that meets an older server keeps the session on the
  device and sends it later.

## Drawings

`Refonte-seance`, `-en-cours`, `-faite`, `-premier-jour`, `-parcours-fini`, `-objectif` and
`Refonte-accueil-seance`, in three formats and both themes.
