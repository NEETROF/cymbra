## Why

The rating deck offers `pending` scores and serves their full bytes to any signed-in
user. PDMX licences are declared by the uploader and not independently verified, so its
scores should be reviewed by a moderator before the community can reach them.

## What Changes

- A `pending` score whose source is review-first (`pdmx`) is no longer dealt by the deck.
- The same rule refuses its preview bytes and its rating, so a known id is not a way in.
- `accepted` scores, `pending` scores from other sources and user proposals are unchanged.
- The back office is unchanged: moderators still list, open and evaluate every score.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `score-rating`: the deck and the rating exclude unreviewed review-first scores.
- `score-moderation`: the rating-preview byte path refuses them too.

## Impact

- `backend/music`: the shared rateable rule and the deck query. No migration, no `.proto`
  change, no app update.
- The deck becomes much shorter until PDMX scores are accepted.
- A rating already given to a `pending` PDMX score is kept, and reads back once accepted.
