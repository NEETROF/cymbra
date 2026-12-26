# Design

## Context

A season result is one row per player, season, piece and mode, and the ranking already joins the
piece, whose instrument is known. The live ranking therefore needs a condition, not new data. The
archive of a closed season holds one total per player and mode, without instrument.

On 2026-12-24 the current season has three players on the piano and one on the drums. The separate
drum board will look empty at first; the product owner chose fairness over a fuller board.

## Goals / Non-Goals

**Goals:** compare players of the same instrument, now and in past seasons.

**Non-Goals:** changing how a score is computed; separating the badges; a ranking by level.

## Decisions

1. **Instrument in the archive**: `keyboard`, `percussion` or `all`, part of the key. Existing rows
   become `all`.
2. **`all` stays written and served.** A request without an instrument gets it, so installed apps see
   what they see today.
3. **Closed seasons are rebuilt once** from the results, which are not deleted. Whether a player
   agreed to be listed is copied from the `all` row, never read again from today's profile.
4. **The badge for a season in the top three keeps reading `all`.** With one drummer, a drum podium
   would be automatic. To revisit when the drum board has enough players.
5. **A piece of unknown instrument counts in `all` only.**

## Risks / Trade-offs

- Every reader of the archive must now name an instrument, otherwise a player is counted three times.
  → The badge query and the list of seasons get a test with rows of all three kinds.
- A piece later removed from the catalogue took its results with it. → A rebuilt season can differ
  slightly from the common archive, which is left untouched.
