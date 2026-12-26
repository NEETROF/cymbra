# Proposal

## Why

The approved drawings show the real opening bars of each piece on its card, so a player can see
at a glance what the piece looks like. Nothing provides them today: the catalogue sends the
title, the level and the musical facets, and the app draws random notes as decoration.

## What Changes

- **The server keeps the opening notes** of every score: a small summary of the first bars, read
  when the score is added.
- **The existing scores are completed once**, by a pass over their stored files.
- **The lists carry them**: catalogue, saved pieces and the player's own scores.
- **The app draws them** on the cards, for the piano staff and the drum staff. A score whose
  opening cannot be read gets a plain card, never invented notes.

## Capabilities

### New Capabilities
- `music-opening-notes`: what a card shows, and the plain card.

### Modified Capabilities
- `score-facets`: the opening notes are derived and stored with the other facets.

## Impact

- **Score parser** (`crates/musicxml-core`): one more pure derivation from the parsed score.
- **Music backend**: a nullable column on catalogue and user scores, additive fields in the
  lists, a one-off completion pass like the one made for the instrument.
- **Score crawler**: writes the opening notes of new scores.
- **Music** (`apps/music`): the card painter. Used by the home, the catalogue, the swap window,
  My scores and the streak window.
- **ID / Live / back office / site**: none.
- First of the redesign changes: see "Order of the redesign" in `restyle-music-app`.
