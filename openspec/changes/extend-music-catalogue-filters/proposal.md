# Proposal

## Why

The approved catalogue drawings offer three things the server cannot do: filter drum pieces by the
size of the kit, filter those with an open hi-hat, and help the player write a composer's name. With
298 different names for the piano, some of them the same person written differently, a blank field
is not enough and a full list is too long.

## What Changes

- **Two drum filters**: number of kit pieces (3 at most, 5 at most, more than 5) and "open hi-hat".
- **Composer suggestions**: names appear while the player types, a short moment after the last
  letter. Different spellings of one name are offered once.
- **The existing drum scores are completed once**, by a pass over their stored files.

## Capabilities

### New Capabilities
- `music-composer-suggestions`: the names offered while typing.

### Modified Capabilities
- `score-facets`: kit pieces and open hi-hat, derived for drum scores.
- `catalog-search`: the two matching filters.

## Impact

- **Score parser** (`crates/musicxml-core`): two more pure derivations.
- **Music backend**: two nullable columns, two additive filters, one additive read, a completion pass.
- **Score crawler**: writes the two facets of new scores.
- **Music** (`apps/music`): the filter panel and the composer page, drawn in the design.
- **Back office**: used as is, to correct composer names that cannot be grouped automatically.
- **ID / Live / site**: none.
