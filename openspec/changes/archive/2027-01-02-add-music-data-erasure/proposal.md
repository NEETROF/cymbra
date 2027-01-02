# Add Music data erasure

## Why

Today a player can only delete the whole Cymbra account, which removes every Cymbra app with it. Someone who
wants to start Music again from zero has no way to do so. The approved drawings (#1179) add a second,
smaller deletion to the settings, and `restyle-music-app` leaves it to its own change because it needs a
server function that does not exist.

Writing down what is erased also showed that the account deletion misses two places: the ratings a player
gave (`music.score_ratings`), and the name of the reporter on content reports.

## What Changes

- **New action "Erase my Music data"** in the settings, above "Delete my Cymbra account". It erases every
  Music record of the player and keeps the Cymbra account, its sessions and the other apps.
- **New `MusicDataService`** with `EraseMyData` and `GetDataState`. An erasure leaves a mark, the server time
  of the erasure, so an old device or an offline queue cannot send erased data back.
- **One list of what is erased**, in `cymbra-music`, used by both deletions. A test fails when a new Music
  table names a user and is neither in the list nor in the justified exceptions.
- **The account deletion now also erases the ratings and unnames the content reports** of the player.
- **Other devices empty themselves** at their next contact with the server, before they send anything.
- **The account deletion window** says that it covers every Cymbra app and points to the Music-only erasure.
- `RecordCourseCompletionRequest` gains an optional field: the mark the device has seen.

## Capabilities

### New Capabilities
- `music-data-erasure`: erasing a player's Music data alone, on the server and on every device.

### Modified Capabilities
- `account-management`: the account deletion erases every Music record that names the player, and its window
  points to the Music-only erasure.

## Impact

- **Backend**: `backend/music` (new proto, migration 0039, erasure module, late-data checks), `backend/worker`
  (account purge uses the shared list), `backend/server` (wiring).
- **App**: `apps/music` settings, account deletion window, local stores, sync gates, four languages.
- **Contract**: additive only. Installed apps keep working; the one limit is described in the design.
- **Not affected**: Cymbra ID, plans, notifications, Lingua.
