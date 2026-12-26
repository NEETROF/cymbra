# Proposal

## Why

The season ranking adds piano and drum scores together, while the redesigned app is always on one
instrument and shows the instrument switch on this screen. A pianist and a drummer cannot be
compared, and someone who plays both is ahead only because of that.

## What Changes

- **One season ranking per instrument**, each with its free-play and wait-for-me modes.
- **Past seasons are separated too**, from the results already kept.
- **The profile shows the rank of the current instrument.**
- Installed older versions keep the common ranking.

## Capabilities

### New Capabilities

None.

### Modified Capabilities
- `global-leaderboard`: boards and season archives per instrument.
- `global-leaderboard-views`: the screen and the profile follow the current instrument.

## Impact

- **Music backend**: an instrument in the season archive, one additive request field, the end-of-season
  job, a one-off pass over closed seasons.
- **Music** (`apps/music`): the season screen and the rank on the profile.
- **Rankings of a single piece, points and badges**: unchanged.
- **ID / Live / back office / site**: none.
