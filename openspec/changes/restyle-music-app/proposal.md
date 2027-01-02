# Proposal

## Why

The app reads as a technical tool: one dark navy theme, the system font, and secondary screens
reached through icons in a bar. The redesign gives it warmth and one clear navigation, with a
light theme as well as a dark one.

## What Changes

- **Two themes, dark and light**, following the device by default, with a manual choice.
- **A new visual language**: warm neutrals, one violet accent, sheet music on paper, two
  bundled font families, one set of sizes, radii and spacings.
- **One navigation rail**: Play, Path, Catalogue, Community, Sounds, then the piano / drums
  switch and the profile. It replaces the icons in the library bar.
- **Community** holds the Discord invitation first, then the season rankings. The home and the help also
  lead to Discord (`add-discord-notifications`, capability `music-community-invite`).
- **One settings page** replaces the account menu: appearance, account, privacy, about. A guest
  reaches it too.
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
- `music-app-settings`: one settings page, with or without an account.
- `music-sound-pictures`: the picture and the title shown for each sound, and the default ones.
- `music-home`: what the first screen shows, and the pieces suggested to a new player.
- `music-ornaments`: trills, mordents and turns are drawn, explained and never punished.

### Modified Capabilities

- `session-summary`: the summary names the passage to practise and no longer shows the best combo.
- `reward-unlocks`: at the end of a piece, the score is seen before a badge or level is announced.
- `metronome`: the tempo is shown with the speed, and the metronome switch moves from the player
  header to the play settings.

- `notation-courses`: the first piano lessons are also shipped in the app.
- `account-management`: deletion states its consequences and is confirmed first, then the identity is
  checked. Both stay required.
- `app-localization`: the language is chosen in the settings page, by name instead of by flag.
- `legal-links`: the legal links move to the settings and are open to guests.
- `soundfont-catalog-admin`: a catalogue font records its picture model.
- `feature-discovery`: a new guided tour, offered at the second piece, and a help made of questions.
- `score-library`, `score-hub`: the library page gives way to the home and to a catalogue open to guests.
- `practice-streak`: the streak opens from the week card or the flame.

Other screen behaviours stay as specified.

## Impact

- **Music** (`apps/music`): theme, about 90 Dart files that use colours directly, painters,
  golden images, store screenshots.
- **site**: the showcase video and images show the old look and need a refresh afterwards.
- **Music catalogue** (`backend/music`): one optional field on a font, added to the listing and to the
  admin update; a migration. Additive for installed apps.
- **Collections** (`backend/music`): catalogue pieces filed in them, with three calls and a migration of
  their own. Additive too, and deployed before the app that uses them.
- **Back office**: a picture choice in the sound form.
- **ID / Live**: no server change; the Music app words the actions on the shared account differently.
- Needs `remove-music-rating-deck` first, and `add-music-opening-notes` for the cards. Independent of `open-music-pieces-directly`;
  `add-music-practice-places` builds on it. See design, "Order of the redesign".
