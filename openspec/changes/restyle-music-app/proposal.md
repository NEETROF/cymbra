# Proposal

## Why

The app reads as a technical tool: one dark navy theme, the system font, and secondary screens
reached through icons in a bar. The redesign gives it warmth and one clear navigation, with a
light theme as well as a dark one.

## What Changes

- **Two themes, dark and light**, following the device by default, with a manual choice.
- **A new visual language**: warm neutrals, one violet accent, sheet music on paper, two
  bundled font families, one set of sizes, radii and spacings.
- **One navigation rail**: Play, Path, Catalogue, Leaderboards, Sounds, then the piano / drums
  switch and the profile. It replaces the icons in the library bar.
- **Every screen takes the new look**, including those not drawn yet (see design, "Screens
  without a drawing").

- **Each sound has a picture of its kind**, drawn by the app from a fixed set of models. The model
  is chosen in the back office; a sound without one gets the default picture of its instrument.
- **The design comes first.** Every screen change is drawn and approved before it is coded, the
  app matches the drawing, and the approved design is synchronised into the repository.
- **Elements are built once.** What the theme can style stays a Flutter widget; anything else used
  twice becomes a shared component, and an automated check asks for it.

## Capabilities

### New Capabilities
- `music-visual-theme`: the two themes, their choice and their legibility guarantees.
- `music-app-navigation`: the rail and what it reaches.
- `music-design-source`: a screen is drawn and approved first, the app matches the drawing, and
  the approved design is kept in the repository.
- `music-ui-components`: theme first, one shared component from the second use, and an automated
  check that asks for it.
- `music-sound-pictures`: the picture shown for each sound, and the default one.

### Modified Capabilities

- `reward-unlocks`: at the end of a piece, the score is seen before a badge or level is announced.
- `metronome`: the tempo is shown with the speed, and the metronome switch moves from the player
  header to the play settings.

- `notation-courses`: the first piano lessons are also shipped in the app.
- `soundfont-catalog-admin`: a catalogue font records its picture model.

Other screen behaviours stay as specified.

## Impact

- **Music** (`apps/music`): theme, about 90 Dart files that use colours directly, painters,
  golden images, store screenshots.
- **site**: the showcase video and images show the old look and need a refresh afterwards.
- **Music catalogue** (`backend/music`): one optional field on a font, added to the listing and to the
  admin update; a migration. Additive for installed apps.
- **Back office**: a picture choice in the sound form.
- **ID / Live**: none.
- Needs `add-music-opening-notes` for the cards. Independent of `open-music-pieces-directly`;
  `add-music-practice-places` builds on it. See design, "Order of the redesign".
