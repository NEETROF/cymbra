# Proposal: one look, light or dark, on the whole site

## Why

The Music page follows the visitor's device, light or dark, while every other page of cymbra.app is
dark only: going from one to the other flips the look.

## What Changes

- Every page exists in light and in dark, and follows the visitor's device.
- A button in the header switches between them; the choice is kept on the device, for every page.
- The Lingua page's opening picture is centred on a wide window.

## Capabilities

### New Capabilities

- `site-theme`: the site's light and dark looks, and the button that switches them.

### Modified Capabilities

(none; the wording of `restyle-music-page`, still open, is aligned)

## Impact

- `apps/site`: `Base.astro`, `global.css`, `music.css`. Drawing: `design/site/theme/`.
