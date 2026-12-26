# Design

## Decisions

1. **The title is read when the list is read**, not copied into the ledger: a corrected title shows at
   once. A played piece is a catalogue score, a score added by the player, or an included piece; an
   included piece is a copy of a catalogue score and uses that title.
   A catalogue title travels with its names in the app's languages, like everywhere else in the lists.
2. **The score of a played piece is stored on the movement** when the points are awarded, because old
   play sessions lose their detail. Earlier movements have none and show the title alone.
3. **A practised passage names its piece from now on.** It has no piece in the ledger today; older
   movements keep the wording "Passage travaillé".
4. **Collections travel as identifiers.** The app already holds the names, so a renamed collection needs
   no reload of the scores. A card shows the newest collection.
5. **A piece that can no longer be named** (deleted, or not visible to this player) sends no title, and
   the app uses the plain wording: "Morceau joué", "Avis donné", "Passage travaillé".

## Risks / Trade-offs

- A percussion score must not be named to a player who cannot see drums. → The title read applies the
  same visibility rule as the catalogue read, with a test.
