# Design

## Context

The deck is the only place where players rate a score that is not in the catalogue yet (`pending`).
The summary offers a rating for published scores only.

## Decisions

1. **The two server reads stay.** Removing them would break installed apps; they can go once usage of
   those versions is negligible, in a change of its own.
   No other client calls them, so that change deletes `ListRatingDeck`, `GetRatingPreviewBytes` and their
   code, with a breaking marker on its title (product decision, 2026-12-26).
2. **Moderators sort pending scores alone.** The review queue already works without ratings: it lists
   pending scores first, then published scores that players rated down.
3. **No replacement for the points of the deck.** Playing, practising and rating after a piece still
   earn points. The daily cap and the amounts do not change.
4. **The exit sheet goes** (product decision, 2026-12-26). Fewer ratings are expected; the summary
   keeps the offer at the moment the player has an opinion.

## Risks / Trade-offs

- A player who earned points mostly by rating loses that way. → The points page lists the remaining
  ways, as drawn.
- Rating counts used by the review flag grow more slowly. → Compare the number of ratings per week
  before and after the release.
