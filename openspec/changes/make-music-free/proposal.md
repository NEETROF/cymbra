# Proposal

## Why

Cymbra Music becomes free. A subscription would return only if paid pieces exist one day. Until
then no screen should offer Premium, and nothing should be locked behind it. Whether anyone
has to be migrated or refunded is checked before the subscriptions are withdrawn from sale.

## What Changes

- **Premium is no longer offered**: no paywall, no upsell, no plan entry for a player without a
  plan. The offer sits behind a server switch, off, so it can come back.
- **No daily limit on pieces**, and the free quotas for uploads and imported sounds take the
  former Premium values.
- **Premium sounds** become free or unlockable with points, one by one.
- **Offline pieces** stop depending on a plan.
- **Points and beta programmes are untouched.**

## Capabilities

### New Capabilities
- `music-free-offer`: what being free guarantees.

### Modified Capabilities

- `offline-score-cache`: the plan condition applies only while the offer is on.
- `music-premium-paywall`: downloads are no longer deleted when a plan ends while the offer is
  off. The other paywall requirements apply when the offer is switched on.

## Impact

- **Music** (`apps/music`): places that lead to the paywall.
- **platform**: one new flag; existing quota flags change value.
- **back office**: consumed as is, to set flags and sound prices.
- **site**: checkout, prices and terms that mention Premium.
- **Stores**: subscriptions withdrawn from sale by hand; descriptions updated.
- Independent of the other redesign changes.
