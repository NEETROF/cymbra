# Proposal

## Why

Three details of the approved drawings are missing from what the server returns: the name of the piece
in the points history, the collection of one's own score in the lists, and the number of measures of a
catalogue piece.

## What Changes

- **Points history**: each movement about a piece carries its title, and a played piece its score.
- **Own scores**: each score carries the collections it belongs to.
- **Catalogue**: each result carries its number of measures, already stored.

## Capabilities

### Modified Capabilities
- `music-play-rewards`: a movement names its piece.
- `music-private-collections`: a listed score names its collections.
- `score-facets`: the number of measures is returned with the lists.

## Impact

- **Music backend**: additive fields only, one nullable column on the points ledger; `buf breaking` clean.
- **Music** (`apps/music`): shows the details when they are present, the plain wording otherwise.
- **ID / Live / back office / site**: none.
- Deployed with `add-music-opening-notes`, before the redesign release.
