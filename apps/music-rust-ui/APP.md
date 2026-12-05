# The app prototype — the library and the player, in nsh

The play prototype ([PLAY.md](PLAY.md)) showed that nsh can carry the hard part:
a score that follows a USB piano, on macOS and iOS. This third step asks what the
developer asked next: **what does the app itself look like in nsh — the screens a
guest sees today, the library of bundled scores and the player with its settings —
without accounts, subscriptions, notifications or profiles?** Written on
2026-12-05, outside OpenSpec at the developer's request.

Short answer: **both screens are there and work from one code base on macOS, the
iPad and the iPhone**: pick a score, set the game up in the same dialog as the app,
play it at the piano with the notes falling onto a keyboard or on the engraved page.

| | |
|---|---|
| ![The library](docs/nsh-app-library.png) | ![The settings dialog over the player](docs/nsh-app-settings.png) |
| ![Notes falling onto the keyboard](docs/nsh-app-cascade.png) | ![The page, paper theme, both hands](docs/nsh-app-partition-paper.png) |

## What was recreated

Taken from the Flutter sources, colours and sizes included
(`apps/music/lib/screens/library_screen.dart`, `widgets/score_card.dart`,
`screens/pre_play_setup_modal.dart`, `screens/player_screen.dart`, the painters and
`theme/cymbra_theme.dart`):

- **The library**: the app bar, the Piano / Drums switch, the scores grouped by
  level, and the cards — the generated cover (gradient, soft discs, wave, notes,
  drawn from the same random draws as the app's, recorded once), the level badge,
  title and composer. The grid follows the app's rule (cards at most 320 points
  wide). The nine bundled scores are listed; the five piano ones play.
- **Opening a score** goes to the player and opens **the settings dialog by
  itself**, as the app does: the score's key, time signature and tempo, then *Play
  with* (left, right, both), *Metronome*, *Tempo* (¼× to 2×), *Note names*,
  *My instrument makes its own sound*, *Keyboard size* (fitted to the piece, 25, 49,
  61, 88), *Score size*, *Score theme* (dark, paper), and the MIDI device heard. It edits a draft: *Play* keeps it, ✕
  drops it. The same dialog comes back from the top bar, where it pauses the piece
  and says *Apply*.
- **The player**: the top bar (back, what is playing, the MIDI status, the tempo
  chip that toggles the metronome, the speaker that mutes the written part, the
  settings, the view), the view, the progress
  line, the keyboard, and the transport rail on the right — play / pause, back one
  bar, back to the top, faster / slower, wait mode.
  - **Cascade** (the default): notes fall for three seconds onto an on-screen
    keyboard, the right hand in blue and the left in orange; the keys to play light
    up, with their names, and turn green when held.
  - **Partition**: the engraved page, scrolling with the music, the cursor on the
    notes to play and their heads in each hand's colour, in the dark or the paper
    theme, at three sizes.
- **The game** is now the app's, not only the play prototype's wait mode: a clock
  runs at the chosen speed. With *Wait* on it stops at each note until its keys are
  down (in any order, a little early counts); with *Wait* off it counts in — 3, 2,
  1, GO — and runs on, a note counting when it is struck within a sixth of a second.
  A finished piece ends on its summary: the share of notes played right, in the
  app's colour for that share, and *Retry*.

On a phone held upright the top bar takes two rows; everything else is the same
layout at every size. Every screen keeps clear of the camera, the rounded corners
and the home indicator, on all four sides and in both orientations: the bars and
the dialogs are padded by the safe area nsh reports, and only backgrounds run to
the edge.

## Sound

Added the same day, after the first run on a phone. It is the app's recipe:
`rustysynth` playing the app's own piano SoundFont (Upright Piano KW, CC0, read
from `apps/music/assets/soundfonts`), sent to the default output with `cpal`, asked
for a 6 ms buffer. Three things are heard, as in the app:

- **The keys played** on the MIDI keyboard — unless *My instrument makes its own
  sound* is on, for a piano that already sounds.
- **The written part**: the notes of the chosen hands as the playhead goes over
  them. The speaker in the top bar mutes it.
- **The metronome**: the app's click (a 35 ms burst, higher on the first beat of a
  bar), on every beat and on each number of the count-in.

The keys and the written part are two channels of the synthesizer, so muting or
stopping one never cuts the other. On iOS the app declares its sound as *playback*
(`AVAudioSession`) — without it iOS plays nothing — and `ios/bundle.sh` copies the
SoundFont, with its licence, into the bundle; on macOS it is read from the
repository, or from the path in `CYMBRA_SF2`. When no sound can be made (no
SoundFont, no output) the app says why in its log and plays on, silent.

## What was left out

- What the developer excluded: accounts, subscriptions, notifications, profiles —
  and with them everything that needs the backend (the online catalogue, rewards,
  leaderboards).
- The *Piano sound* and *Sound output* settings: one piano, on the device's
  default output.
- **Drums.** The four drum scores are listed and say they cannot be played here.
- The app's third view (*Staff*: one system scrolling sideways), the *Name + rhythm*
  option, practising a range of bars, fingering, the Help screen.
- Translations (English only) and remembering the settings between two launches.

The engraving is still the render spike's (the back office's painter ported to
Rust), not the Flutter app's.

## Where the code is

| | |
|---|---|
| `play/src/session.rs` | the game clock: wait mode, free run, count-in, the tally. No GUI |
| `play/src/keys.rs` | which keys the keyboard shows and where each one is |
| `nsh/src/catalog.rs`, `library.rs` | the bundled scores and the library screen |
| `nsh/src/player.rs`, `stage.rs` | the player; what its canvases draw (cascade, keyboard, icons) |
| `nsh/src/setup.rs`, `settings.rs` | the settings dialog; the settings |
| `nsh/src/sound.rs` | the piano and the click: the synthesizer, the mixer, the audio output |
| `nsh/src/app.rs` | the root: library ↔ player, and the one MIDI listener both share |

About 5 200 lines with their tests and comments. The controls (segmented buttons,
switch, slider, dialog) are plain views with a press handler: nsh's own headless
components were not needed.

## Running it

```bash
# from apps/music-rust-ui/nsh
cargo run                 # the app; plug a MIDI keyboard in
cargo run -- app demo     # no keyboard at hand: once Play is pressed, the score plays itself
```

On iOS it is the same bundle as the play prototype (`ios/bundle.sh`, see
[PLAY.md](PLAY.md#ios)); it now opens on the library. On a simulator, which no
keyboard can be plugged into, `SIMCTL_CHILD_CYMBRA_DEMO=1 xcrun simctl launch …`
starts it in demo.

## What was checked, and how

| What | How | Result |
|---|---|---|
| The game clock: waiting, early keys, repeated notes, free run, count-in, misses, speed, back one bar | unit tests in `play/src/session.rs` | pass |
| The keyboard's range and the place of each key | unit tests in `play/src/keys.rs` | pass |
| What the canvases draw: covers, falling notes, lit and named keys, the cursor's heads per hand | recorded canvas operations, unit tests in `nsh/src` | pass |
| Library → card → settings → Play → keys → summary → Retry | `nsh/tests/app.rs` on nsh's headless driver: keys and time both sent through the inbox a MIDI keyboard fills | pass |
| The settings change the hands, the tempo and the page; closing the dialog drops the draft | same | pass |
| Free run counts in and ends at 0 % when nobody plays | same | pass |
| Back to the library; a drum score says it is not played | same | pass |
| A phone held upright: nothing of the top bar is cut off | same, in a 390 × 844 window | pass |
| Nothing under the camera or the home indicator | same, in a 430 × 932 window with a phone's insets (59 on top, 34 at the bottom), then on its side (59 on both sides, 21 at the bottom) | pass |
| Which notes and beats the playhead went over | unit test in `play/src/session.rs` | pass |
| The written part sounds every note once and lets it go, with and without wait mode; muted, only the metronome is left | unit tests in `nsh/src/player.rs`, on the cues the clock gives | pass |
| A note sounds and dies away; silencing one voice leaves the other; the click is mixed in | unit tests in `nsh/src/sound.rs`, on the real SoundFont | pass |
| The audio output opens | the app's log on macOS and on the iPad Air simulator: `sound: 48000 Hz, 2 channels` | opens |
| The screens on iOS | the iPad Air simulator, in demo: the four pictures above, both orientations, a piece played to its 100 % summary | as pictured |
| A signed device build | installed with `devicectl` on an iPad Air 13-inch (M2) and an iPhone 15 Pro Max | installed |

## What only a person can check

1. **The piano**, on the Mac, the iPad and the iPhone: the play prototype was played
   on all three; this screen listens to the keyboard the same way but was only run
   in demo and in tests.
2. **The sound itself**: no test listens. That it comes out of the Mac, the iPad
   and the iPhone, how late it is after a key, and how the written part and the
   keys sit together.
3. **The margins on a real iPhone**: checked with a phone's insets in tests and on
   an iPad simulator, not on a phone's screen.
4. **How close it feels to the app** — the falling notes at speed, the timing
   window without wait mode, the dialog on a small phone.

## A note on hot reload

nsh does not keep Flutter's hot reload for an app written in Rust. `nsh run`
watches the sources, rebuilds and **relaunches** the app — about two seconds here —
so the app starts again from its first screen. The reload that keeps the app's
state is for nsh apps written in TSX.
