# Design

## Context

Design source: the private design document "Cymbra Music, écrans et refonte" (pages "Refonte" and "Refonte batterie"). Piano columns 41 to 47, drums columns 20 to 25. The opening was validated on video for
both instruments.

Play settings are already persisted (`pre-play-setup`). The countdown is armed by the
transport in `apps/music/lib/state/player_notifier.dart`; Wait Mode already skips it.

## Goals / Non-Goals

**Goals:** reach the first note in one tap from any piece; keep one settings panel.

**Non-Goals:** the new colours and typography (`restyle-music-app`); any scoring change.

## Decisions

1. **"Already set up" is stored per instrument, on the device.** Not per piece (it would ask
   too often) and not once for the app (a drum kit needs its own mapping).
   A player updating from an earlier version who already has a persisted settings record is
   considered set up for the piano; drums ask once.
2. **Closing the first-time panel also counts as set up.** The player saw it; asking again
   would punish the close button.
3. **Only an expected note starts an armed piece.** Any other press sounds but neither starts
   the piece nor counts as a mistake. With Wait Mode off, time runs from that first note.
4. **Practice loops keep their countdown between laps only with Wait Mode off.** Today they
   always have one. This follows the same rule as the play button.
5. **Lessons are out of scope.** A lesson imposes its settings and never shows the panel.

## Risks / Trade-offs

- A chord as first onset: with Wait Mode off, the first expected key starts the clock and the
  other keys are judged normally.
- Microphone input can detect a note from room noise and start the piece. → Same confidence
  threshold as judging, checked on a device before release.
- Players may not find the settings any more. → The settings button stays on the player.
