# The pieces a player has played, from the server

## Why

The home of the redesign shows the pieces played on this device. A player who updates the app, changes
device or reinstalls would be welcomed as if they had never played, although the server has recorded their
runs since play activity exists.

## What Changes

- One new read-only call, `PlayService.ListPlayedPieces`: the pieces the signed-in player has played, with
  the best score on the whole piece, the last date, and what a card shows.
- The app merges that answer with the list of the device, at launch, at sign-in and when the network
  returns.
- On a device that knows no piece of the account, the home waits at most two seconds for the first answer
  before it welcomes a new player.
- What arrives while the Music data is being erased is dropped.

## Capabilities

### New Capabilities

- `music-played-pieces`: the pieces a player has played, on the server and on the device.

## Impact

- `backend/music`: `play.proto` (additive), `PlayModule`, `PlayRepo`; `backend/server` wiring. No migration.
- `apps/music`: `RecentPieces`, `PlaySyncService`, `MusicDataEpoch`.
- **The server is deployed before the app.** An app that meets an older server works as before.
- `add-music-practice-places` extends this call with its progress record instead of declaring another one.
