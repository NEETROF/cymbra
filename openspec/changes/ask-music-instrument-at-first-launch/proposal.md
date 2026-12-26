# Proposal

## Why

A first launch today shows a language page, three pages of text, then a piece to try. The
instrument is asked only later, on the home, a rule written while the drums were in beta. The
drums are now open to everyone, so the app can ask the one useful question first and lead
straight to a piece.

## What Changes

- **One first page**: "What do you want to play?", piano or drums. The language follows the
  device and is changed on that same page.
- **Three included pieces** for the chosen instrument, each opening the player in one tap.
- **Invitation after the first run**: the sign-in surface is offered once and can be declined. What
  was played before the account is not carried into it, and the offer does not claim otherwise.
- **BREAKING (first run)**: the separate language step and the three welcome pages disappear.
- Skipping, and signing in to an existing account, stay available from the first page.

## Capabilities

### New Capabilities

None.

### Modified Capabilities
- `welcome-onboarding`: language on the first page; the instrument question and the included
  pieces replace the welcome pages.
- `music-instrument-context`: the instrument choice is made at first launch when drums are
  visible, otherwise later on the home as today.

## Impact

- **Music** (`apps/music`): onboarding screens, instrument context, the four languages.
- **ID / Live / back office / site**: none. Sign-in is consumed unchanged.
- **Order**: archive after `open-app-without-sign-in-wall` and `add-instrument-context`, whose
  text it builds on. Best shipped with or after `open-music-pieces-directly`.
