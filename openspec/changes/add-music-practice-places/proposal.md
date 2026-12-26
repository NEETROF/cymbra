# Proposal

## Why

Players open many pieces and finish few. Keeping three pieces in progress gives a reason to
come back to the same one, and a clear moment when it is good enough to move on. Today the app
shows neither which pieces are in progress nor the score reached on each.

## What Changes

- **Three places per instrument.** At most three pieces in progress for the piano, and three
  for the drums.
- **A place frees itself at 60 %** on the whole piece, at any speed.
- **Free swap at any time.** A swapped piece keeps its score and can come back later. This is
  a practice aid, never a limit to buy out of.
- **"Mastered" at 90 %**, at normal speed. A piece at 60 % or more can be replayed at any time
  without taking a place.
- **My scores**: every piece played, grouped as In progress, To polish, Set aside, Mastered,
  with the best score, the tries and their curve.
- **What you played stays playable without a network**: places, favourites and the last 200 pieces.
- **Scores in the catalogue and the end-of-piece summary**, with the step just reached.

## Capabilities

### New Capabilities
- `music-practice-places`: places, their release, the swap and the two steps.
- `music-my-scores`: the per-piece history and its screen.

### Modified Capabilities

- `offline-score-cache`: played pieces are kept on the device, not only the favourites.

The home content of `score-library` (favourites, own scores) stays reachable.

## Impact

- **Music** (`apps/music`): home, catalogue, summary, a new screen, local storage.
- **Music backend**: a per-piece progress record and an additive RPC. Existing leaderboard
  bests are kept per mode and carry no speed, so they cannot provide these steps.
- **ID / Live / back office / site**: none. Consumes the existing account and play sync.
- Needs `restyle-music-app` for its screens, and `make-music-free` for the offline copies: until the
  offer is off, catalogue copies still depend on the plan.
