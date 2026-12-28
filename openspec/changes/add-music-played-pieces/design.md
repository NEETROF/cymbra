# Design

## Context

`music.play_sessions` holds each scored run with its overall percentage and, for 90 days, its detail, which
names the hands played. `music.practice_sessions` holds the runs that are never scored: a range of bars, and
drum runs with part of the kit muted. Both name the piece by an opaque `score_id`: a catalogue id, the id of
one of the player's uploads, or the slug of a piece included in the app. Runs recorded before 2026-08-05 may
hold a title instead.

## Decisions

1. **Computed when read, no migration.** One aggregate per piece over the runs of one player, through the
   existing `(user_id, played_at)` and `(user_id, practiced_at)` indexes. The measurement is in `tasks.md`.
   When practice places add their progress record, the same call reads it instead.
2. **Both tables say that a piece was played, only scored runs give a best.** The app never submits a drum
   run with part of the kit as a scored run: reading `play_sessions` alone would lose it.
3. **A run whose detail is gone counts as whole.** This is decision 5 of `add-music-practice-places`: what is
   not known to be partial is not. A one-hand run older than the retention may therefore become the best.
   The other choice would erase every best after 90 days.
4. **A piece is resolved as the caller may open it, now.** Catalogue pieces must be accepted, uploads must
   belong to the caller, drum pieces need the drum audience. What does not resolve is left out before the
   limit is applied, with no trace of it in the answer.
5. **Included pieces travel as their id.** Their name, level and notes are in the app, which leaves out an id
   it does not know. The server accepts only the shape of a slug, so that a title recorded as an id is
   not sent.
6. **An upload accepted into the catalogue is one piece.** The answer gives both ids; the app finds the
   piece under either. A piece included in the app and also present in the catalogue stays two
   pieces until `include-catalogue-scores-in-music` gives them one id.
7. **The device keeps what it has.** Merging only adds: the highest best, the latest date. An entry of the
   device that the server does not return stays, since it may be a run not sent yet. A piece withdrawn since
   therefore stays on a device that had it, as it does today, and says so when opened.
8. **An erasure wins over any answer in flight.** The app asks for the erasure mark first. An answer is
   kept only if no erasure started since the question: the epoch now also says so *while* the device is
   being emptied, not only once it is.
9. **The home waits with the page it already shows while it reads the device**: nothing but the navigation.
   Only for a signed-in player whose device knows no piece, and never offline. After two seconds the home is
   shown, and the pieces take their place when they arrive. No loading state of the home is
   drawn; the ghosts of the catalogue (column 84) are the approved form if one is wanted.

## Risks / Trade-offs

- A new player on a slow network sees an empty page for two seconds at each launch until their first piece.
- Bests older than the retention may come from one hand (decision 3).
