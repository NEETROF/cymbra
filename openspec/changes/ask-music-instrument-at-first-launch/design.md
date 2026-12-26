# Design

## Context

The drawings are columns 67 to 73 of the redesign board, in three formats. Drum visibility
comes from an asynchronous flag, resolved without an account. Included pieces ship in the app
for both instruments.

## Goals / Non-Goals

**Goals:** play a first note within two taps of a first launch, with no account.
**Non-Goals:** a tutorial, a level test, any change to sign-in itself.

## Decisions

1. **The instrument choice seeds the existing instrument context.** No second stored value: the
   home, the catalogue and the lessons already read it.
2. **Drums not visible means no question.** The page goes straight to the piano pieces, which
   keep the language choice and the sign-in link. The app does not wait for the network.
3. **A choice made at first launch counts as the one-time offer.** If the question could not be
   asked, the later offer on the home still applies.
4. **Players who already completed the old welcome never see the new one.** The stored
   "onboarding done" marker is kept.
5. **The sign-in offer comes after the summary, once**, and only for a guest who finished a run.

## Risks / Trade-offs

- A flag that resolves just after the page is shown would make a choice appear under the
  finger. The page keeps what it first displayed; the home offers the choice later.
- Less explanation than before. The first piece opens with its settings, as specified in
  `open-music-pieces-directly`, and that is where the app explains itself.
