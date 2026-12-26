# Design

## Context

A parsed drum note already carries its General MIDI number, and 46 is already read as the open
hi-hat, so both facets can be computed without a new parse. In production on 2026-12-24 there are
177 published drum scores and 1,520 piano scores. Johann Sebastian Bach is written in more than ten
ways, most of them differing only by dates in brackets, capitals or accents.

The app has a composer field today, without help. It filters on a part of the name.

## Goals / Non-Goals

**Goals:** a drummer with a small kit finds what can be played on it; a composer is found in three letters.

**Non-Goals:** a page per composer; a table of composers; guessing that "J.S. Bach" is Johann
Sebastian Bach.

## Decisions

1. **What counts as one kit piece.** The kick drum; the snare with its side stick; the hi-hat closed,
   open or by foot; each tom; each cymbal; any other instrument. It is what a player must own, so the
   foot hi-hat is not a second piece here, although the player screen draws it apart. For the same
   reason the bell of the ride counts with the ride.
2. **Store the number of pieces, not the three groups**, so the limits can move without another pass.
3. **"Full kit" means more than five pieces.** The three choices then say different things.
4. **An unknown value never matches**, as for the other facets. A drum score with an unresolved note
   has an unknown number of pieces.
5. **Suggestions come from the server**: the app holds one page of results, not the catalogue. At most
   five names, for the current instrument, from two letters, 300 ms after the last one. An answer to an older
   entry is ignored.
6. **Grouping by the written name**: capitals, accents, punctuation, dates and text in brackets are
   ignored; the most frequent spelling is shown. Choosing it sends the plain name to the existing
   filter, which finds every spelling containing it. The few others are corrected in the back office.
   The answer carries both: the spelling to show and the plain name to send, since the most frequent
   spelling may hold dates that the others lack.
7. **No number of scores next to a name.** It would disagree with the result as soon as another
   filter is active.
8. **The field takes the whole panel while it is used.** On a phone in landscape the keyboard covers
   half of the screen; the names stay above it. Same layout in the three formats.
9. **The player's own scores carry both facets too**, because the app filters them itself.

## Risks / Trade-offs

- The limits 3 and 5 may put most pieces in one group. → Count the 177 pieces before release.
- An older server does not know the filters or the suggestions. → Server first; the field still works
  as plain text when no suggestion arrives.
