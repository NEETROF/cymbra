# Proposal

## Why

Cymbra Music becomes free, with its redesign. A paid offer, if one exists one day, would be
designed anew, so today's subscription is removed instead of being kept hidden.

## What Changes

- **Premium is removed from the app and the site**: the plan screen, the purchase flow and its
  store package, every upsell, the web checkout and the copy that goes with them.
- **The server sells nothing**: it answers "nothing to buy" to every version of the app, refuses
  every checkout, and takes nothing back when a plan ends. No setting changes that.
- **No daily limit on pieces**, and the free quotas for uploads and imported sounds take the
  former Premium values.
- **Premium sounds** become free or unlockable with points, one by one.
- **Offline pieces** stop depending on a plan.
- **Points, beta programmes, code redemption and accounts are untouched.**
- **Kept for the installed versions**: the calls they make, the plan ledger and the payment
  notifications. Their removal is a later change (see the design).

## Capabilities

### New Capabilities
- `music-free-offer`: what being free guarantees.

### Modified Capabilities

- `music-premium-paywall`: removed entirely.
- `offline-score-cache`: catalogue pieces are kept offline without a plan.
- `backend-offline-key`: the secret no longer rotates when a plan ends.
- `music-plan-entitlements`: a plan that ends takes nothing back; no purchase is ever offered.
- `music-subscription-billing`: the web checkout is refused; the portal stays.
- `music-score-daily-access`: the daily limit no longer leads to a paywall.
- `reward-unlocks`: a sound nobody can unlock is left out instead of shown as Premium.
- `backend-score-storage`, `user-soundfont-library`: the free quotas take the former Premium values.

## Impact

- **Music** (`apps/music`): screens, state, store package, copy in four languages.
- **Music, server** (`backend/plans`, consumed by `server` and `worker`): no `.proto` change.
- **platform**: consumed as is; existing quota settings change value.
- **back office**: consumed as is, to set sound prices.
- **site** (`apps/site`): checkout pages removed, their addresses redirected to the account page.
- **Stores**: subscriptions withdrawn from sale by hand; descriptions updated.
- **Other open changes** whose specs described the paywall or the checkout are amended here:
  `open-app-without-sign-in-wall`, `swap-store-billing-to-revenuecat`, `add-site-account-pages`,
  `pin-music-site-url-contract`, `add-music-download-page`.
