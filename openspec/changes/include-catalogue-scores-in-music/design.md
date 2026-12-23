# Design

## Context

Included pieces have text ids (`ode-to-joy`). The server knows a piece by its catalogue UUID, so
boards and ratings ignore them. Points and the streak already work.

No server route deletes a catalogue score today. It leaves the catalogue when its status stops being
accepted, which is also how the catalogue is trimmed. A direct deletion in the database would take
its leaderboard, ratings and favourites with it (`ON DELETE CASCADE`).

## Decisions

1. **Copy, not download.** The files stay in the app: the first launch and guests need no network,
   and the ten files weigh very little.
2. **The app uses the catalogue id.** An included piece found in the catalogue is the same piece, shown
   once, and opens from the app's copy.
3. **The mark is kept for as long as a released version ships the piece.** Replacing the set in a new
   version does not lift the protection of the former pieces.
4. **Two levels of protection**: the server refuses the action with a clear message, and the database
   refuses the deletion of a marked row, so a manual command cannot bypass it.
5. **The mark can be lifted on purpose, by an admin, with a reason kept in the audit log.** A rights
   claim must always be answerable. The piece then leaves the catalogue, and the next app version.
6. **The file is frozen, its texts are not.** Titles, composer and level can still be corrected.
7. **Runs on the former pieces are not converted.** It is no longer the same score. Points, streak and
   activity already earned stay.

## Selection

Five per instrument: two beginner, two intermediate, one advanced. Public domain or CC0 first; a CC-BY
score only with its credit shown. Checked one by one: licence, source, playable from start to end,
readable on a phone, right tempo, correct fingering range for the level. The product owner approves
the list. The drum grooves written for the project can join the catalogue and be chosen.

## Risks / Trade-offs

- An app older than the switch keeps its nine pieces without a board. Nothing breaks.
- A corrected file on the server would differ from the copy. → The file is frozen; a correction is a
  new score, included in a later version.
