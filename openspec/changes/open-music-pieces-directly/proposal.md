# Proposal

## Why

Opening a piece today always goes through a settings window, then a 3-2-1-GO countdown, even
for a player who opens the same piece ten times a day with the same settings. Both steps
delay the only thing the player came for: the first note.

## What Changes

- **Settings first, once per instrument.** The first piece opened with the piano, and the
  first one opened with the drums, show the settings before playing. Every later piece opens
  directly on the player with the remembered settings.
- **The first note starts the piece.** The player opens armed at the first note; playing it
  starts the run and counts. The countdown disappears from this path.
- **One countdown remains.** With "Wait for me" off and the play button pressed, the hands
  are not on the instrument: 3-2-1-GO is kept there.
- **Settings in three tabs.** Play / Display / Sound, used as the titles of the panel, in the
  same order for piano and drums. Every setting reachable today stays reachable.
- **Unplugged instrument.** Opening directly with no input connected says so on the player,
  without blocking on-screen play.

## Capabilities

### New Capabilities
- `music-direct-opening`: when settings are shown first, how a piece starts, the unplugged
  notice and the layout of the settings panel.

### Modified Capabilities
- `pre-play-setup`: the modal is no longer shown on each opening.
- `gamified-feedback`: the countdown is limited to the play button with Wait Mode off.
- `first-note-start`: a scored run may open from the first note instead of the countdown.

## Impact

- **Music** (`apps/music`): player entry, transport, settings modal, local preferences.
- **ID / Live / back office / site**: none. No backend and no `.proto` change.
- Independent of the other redesign changes. See "Order of the redesign" in `restyle-music-app`.
