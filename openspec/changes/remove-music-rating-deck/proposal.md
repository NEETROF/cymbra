# Proposal

## Why

The swipe screen that rates scores in a row asks players for an opinion on pieces they have not
played. It is not part of the redesign and gets no drawing. The small window that asks for a rating
when a player leaves a piece early interrupts them for the same reason.

## What Changes

- **The rating deck leaves the app**, with its invitation on the home, its first-run hints and its
  entry in the help. To ship before the redesign starts.
- **Leaving a piece early asks nothing.** The rating is offered on the end-of-piece summary only.
- **Everything already earned stays**: ratings, points, badges, level.
- **The server keeps answering** the deck of apps already installed.

## Capabilities

### Modified Capabilities
- `swipe-rating-deck`: removed.
- `post-play-rating`: no offer on early exit; the summary offer no longer refers to the deck.
- `feature-discovery`: no first-run hint for the deck.

## Impact

- **Music** (`apps/music`): the deck screen, its cards, its controls, its notifier, the home
  invitation and the exit sheet are deleted. `rating_card` parts used elsewhere are kept.
- **Music backend**: no change. `ListRatingDeck` and `GetRatingPreviewBytes` stay for installed apps.
- **Back office**: no change, but pending scores no longer receive player ratings, see design.
- **ID / Live / site**: none.
