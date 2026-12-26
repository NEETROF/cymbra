# Design

## Context

Plans, the paywall and the daily quota are all live code driven by flags. The daily quota is
off by default. `plans.enabled` also gates every beta programme.

## Goals / Non-Goals

**Goals:** nobody meets a price; the subscription can return without rewriting it.

**Non-Goals:** deleting the plan or billing code; pricing future paid pieces.

## Decisions

1. **A new flag, `music.premium_offer.enabled`, off by default**, hides the offer. Turning
   `plans.enabled` off instead would also close every beta programme.
2. **Quotas are raised, not removed.** They also protect storage from abuse.
3. **Withdraw from sale first, hide second.** In the opposite order a player could still be
   charged for something the app no longer mentions.
4. **The locked-piece screen stays drawn and unused**, in reserve.

## To check before starting

- Whether there is an active subscriber, once the subscriptions are withdrawn from sale. If
  there is one, handle that person by hand.
- Installed older versions still show the paywall: it must state that nothing is for sale
  instead of failing.

## Risks / Trade-offs

- Points lose one use if every sound becomes free. → Keep a set unlockable with points.
- Higher quotas cost storage. → Values stay in configuration.
