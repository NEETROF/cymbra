# Proposal

## Why

The nine pieces shipped in the app exist nowhere else: they have no leaderboard, no rating and a
title in one language. Shipping copies of catalogue scores gives a piece one identity, with or
without a network, and one record of its source and licence.

## What Changes

- **Ten included pieces, five per instrument**, replace the nine current ones. Each is a copy of an
  accepted catalogue score and keeps its catalogue id.
- **Only scores whose licence and source are recorded and verified** can be included.
- **An included score cannot disappear by accident**: the server refuses to reject, hide, replace or
  delete it as long as it is marked as included.

## Capabilities

### New Capabilities
- `music-included-scores`: which pieces the app ships, their identity and their protection.

### Modified Capabilities

None.

## Impact

- **Music** (`apps/music`): the included files, their list and their credits.
- **Music backend**: a mark on catalogue scores and its checks; no change for installed apps.
- **Back office**: the mark is shown, with the reason when an action is refused.
- **ID / Live / site**: none.
- Independent of the redesign, and best done before it.
