# Design

## Context

Premium spans the app (plan screen, store package), the site (checkout, account page) and the
server (plan ledger, payment notifications). `plans.enabled` also gates every beta programme.
Versions of the app already installed keep calling the server as they were built.

## Goals / Non-Goals

**Goals:** nobody meets a price; no code for selling is left in the app or on the site; installed
versions keep working.

**Non-Goals:** removing the plan ledger, the payment notifications or any call an installed
version makes; designing a future paid offer.

## Decisions

1. **The offer is deleted, not switched off.** A hidden offer has to be maintained and tested,
   and a paid offer would be designed anew. There is no `music.premium_offer.enabled` setting.
2. **The server keeps its contract and answers "nothing to buy".** `GetMyPlan` always answers
   `can_purchase_here = false`, no channel and no product; `CreateWebCheckout` and
   `POST /web/plans/checkout` are always refused. No message, call or route is removed, so an
   installed version shows its plan screen without a purchase button instead of failing.
3. **A plan that ends takes nothing back.** The server no longer rotates the offline secret and the
   new app deletes nothing. The daily `plans_withdraw` job stays registered and does nothing, because
   the schedule in the database still starts it.
4. **A running subscription stays manageable without the plan screen.** One bought in a store is
   managed on the store's own subscription page. One bought on the web is managed from the site's
   account page, which opens the provider's portal and also links the two store pages. The server
   settings that let payment notifications through (`billing.*.enabled`) stay on meanwhile.
5. **The list of betas is on the site's account page only.** The app keeps reading the
   memberships, because they decide which beta features it shows.
6. **The checkout addresses redirect to the account page.** The payment provider keeps them as its
   payment link and return address, so they stay in the pinned routes with a permanent redirect.
   Installed versions open `/account` and the legal pages, which do not move.
7. **Quotas are raised, not removed.** They also protect storage from abuse.
8. **Withdraw from sale first, publish second.** In the opposite order a player could still be
   charged for something the app no longer mentions.

## Access codes

A code can grant a Premium trial, which no longer brings anything a free player does not have.
**Proposal:** create no new Premium-trial code; codes for beta programmes stay. Codes already given
out keep working. The back office is unchanged until the owner decides.

## Follow-up change

A later change removes what is kept here: the purchase calls and fields, the plan ledger, the
payment notifications and reconciliation, the `plans_withdraw` job and its schedule, and the
remaining `plans.*` and `billing.*` settings. It starts once all three hold:

1. the subscriptions are withdrawn from sale on every channel;
2. a check shows that none is running;
3. the installed versions that make those calls have faded.

Beta programmes and their codes live in the same module and have to be kept apart from it.

## Other open changes

`open-app-without-sign-in-wall` and `swap-store-billing-to-revenuecat` modified requirements of
`music-premium-paywall`. Those deltas are dropped, so the three changes can be archived in any order.
`add-site-account-pages`, `pin-music-site-url-contract` and `add-music-download-page` described the
checkout pages; their text now says what is served.

## Risks / Trade-offs

- Installed versions still limit offline pieces and delete downloads when a plan ends: that is
  decided in the app itself. → Updating the app ends it.
- Points lose one use if every sound becomes free. → Keep a set unlockable with points.
- Higher quotas cost storage. → Values stay in configuration.
