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

8. **An admin sets and lifts the mark from the score's page in the back office.** Marking needs an
   accepted score with a recorded source and an allowed licence. Both actions, and every moderation
   decision, go to an append-only log that outlives the score.
9. **Maintenance passes may complete derived columns of an included score** (tempo, opening notes,
   instrument) but no longer rewrite its title or its level.

## Selection

Five per instrument: beginner to intermediate for the piano, beginner to advanced for the drums. Public
domain or CC0 first; a CC-BY
score only with its credit shown. Checked one by one: licence, source, playable from start to end,
readable on a phone, right tempo, correct fingering range for the level. The product owner approves
the list.

### Piano: approved on 2026-12-24

| Piece | Level | Catalogue id | Licence |
|---|---|---|---|
| Ah ! vous dirai-je, maman (Twinkle, Twinkle, Little Star) | beginner | to be created | project's own |
| Ode to Joy, Beethoven, arr. Daniele Sartor | beginner | `01a2a827-6782-71a3-8fa4-37b4e780d276` | CC0 |
| Minuet in G major, BWV Anh. 114, Petzold | beginner | `01a2a826-90f6-75a3-b0e8-e16f0bbcf6f3` | CC0 |
| Gymnopédie No. 1, Satie | intermediate | `019f7098-be70-7eb3-b25f-173c9a6d0691` | public domain |
| Für Elise, Beethoven | intermediate | `01a2a826-62ff-76f2-abc7-cd76cefa0e21` | CC0 |

The first is written for the project from the traditional tune: about twelve bars, two very simple
hands, fingering on every note. It is released under CC0 and enters the catalogue through the usual
review before it is included. The source files of the other four were read: complete, both hands
present. The copies stored by the server still have to be compared with them and listened to.

The product owner listened to this first piece and approved it on 2026-12-26. The score is in
`scores/ah_vous_dirai_je_maman.musicxml`. The app does not draw fingering yet, so the fingering is
in the file but not on screen.

### Drums: approved on 2026-12-24

| Piece | Level | State |
|---|---|---|
| Premiers pas | beginner | written, shipped today |
| Rock basique | beginner | written, shipped today |
| Groove ouvert | intermediate | written, shipped today |
| Douze mesures de blues | intermediate | written, approved on 2026-12-26 |
| Autour des fûts | advanced | written, shipped today |

All five are the project's own work, released under CC0. They enter the catalogue through the usual
review and get their catalogue id there; the app then ships them under that id.

The product owner listened to the blues shuffle, approved it and chose its title on 2026-12-26. The
score is in `scores/douze_mesures_de_blues.musicxml`.

### Titles of the six pieces to add to the catalogue

The French titles are the approved ones; the other languages are proposed translations, to be
checked when the pieces are added.

| French | English | Spanish | Italian |
|---|---|---|---|
| Ah ! vous dirai-je, maman | Twinkle, Twinkle, Little Star | Estrellita, ¿dónde estás? | Brilla, brilla la stellina |
| Premiers pas | First Steps | Primeros pasos | Primi passi |
| Rock basique | Basic Rock | Rock básico | Rock di base |
| Groove ouvert | Open Groove | Groove abierto | Groove aperto |
| Douze mesures de blues | Twelve-Bar Blues | Blues de doce compases | Blues in dodici battute |
| Autour des fûts | Around the Drums | Alrededor de los tambores | Intorno ai tamburi |

## Risks / Trade-offs

- An app older than the switch keeps its nine pieces without a board. Nothing breaks.
- A corrected file on the server would differ from the copy. → The file is frozen; a correction is a
  new score, included in a later version.
