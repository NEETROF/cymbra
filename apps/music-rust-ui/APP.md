# The app prototype — the library and the player, in nsh

The play prototype ([PLAY.md](PLAY.md)) showed that nsh can carry the hard part:
a score that follows a USB piano, on macOS and iOS. This third step asks what the
developer asked next: **what does the app itself look like in nsh — the screens a
guest sees today, the library of bundled scores and the player with its settings —
without accounts, subscriptions, notifications or profiles?** Written on
2026-12-05, outside OpenSpec at the developer's request.

Short answer: **both screens are there and work from one code base on macOS, the
iPad and the iPhone** (and, without piano or sound so far, [on Android](#android)):
pick a score, set the game up in the same dialog as the app, play it at the piano
with the notes falling onto a keyboard, scrolling along a staff or on the engraved
page — with the app's two aids for reading the notes.

| | |
|---|---|
| ![The library](docs/nsh-app-library.png) | ![The settings dialog over the player](docs/nsh-app-settings.png) |
| ![Notes falling onto the keyboard](docs/nsh-app-cascade.png) | ![The page, paper theme, both hands](docs/nsh-app-partition-paper.png) |
| ![The staff, the awaited key named, its figure, and the card of a note that was held](docs/nsh-app-staff-aids.png) | ![The page, and the card of a clef that was held](docs/nsh-app-partition-help.png) |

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
  with* (left, right, both), *Metronome*, *Tempo* (¼× to 2×), *Note names* (off,
  note name, name + rhythm), *My instrument makes its own sound*, *Keyboard size*
  (fitted to the piece, 25, 49, 61, 88), *Keyboard display* (shown, hidden — in the
  Staff view only), *Score size*, *Score theme* (dark, paper), and the MIDI device
  heard. It edits a draft: *Play* keeps it, ✕ drops it. The same dialog comes back from the top bar, where it pauses the piece
  and says *Apply*.
- **The player**: the top bar (back, what is playing, the MIDI status, the tempo
  chip that toggles the metronome, the speaker that mutes the written part, the
  settings, the view), the view, the progress
  line, the keyboard, and the transport rail on the right — play / pause, back one
  bar, back to the top, faster / slower, wait mode.
  - **Cascade** (the default): notes fall for three seconds onto an on-screen
    keyboard, the right hand in blue and the left in orange; the keys to play light
    up, with their names, and turn green when held.
  - **Staff**: one staff per hand played, the music scrolling along it from right
    to left under a line that is "now" — the clef, key and time signature stay put
    and the notes slide under them. Stems, flags, beams, accidentals, ledger lines,
    rests, ties and bar lines are drawn; a note brightens as it reaches the line and
    turns green when its key is down. How much music is in sight follows the app's
    rule: four seconds, fewer when the piece is dense, never more than two bars.
    The keyboard is under it, unless it is hidden in the settings.
  - **Partition**: the engraved page, scrolling with the music, the cursor on the
    notes to play and their heads in each hand's colour, in the dark or the paper
    theme, at three sizes. **Not on a phone** — a window whose shorter side is
    under 600 points: the page is not offered there and, if it was chosen on a
    larger window, the staff takes its place until there is room again. (The app
    applies this on phones only; the prototype goes by the window's size on every
    platform, so that a test can check it.)
- **The two reading aids**, added after the first run by the developer:
  - **Note names** — while the score waits for a note (and only then: nothing
    moves, so nothing competes with the music), each awaited key carries its
    note's name **as written** — an A♭ is not a G♯ — fitted inside the key and
    turned a quarter on a narrow one. With *Name + rhythm*, a card at the bottom
    of the view adds the figure in music type, its name and how long to hold it
    ("dotted quarter note · hold 1.5 beats"), when every awaited note has the same.
  - **Pressing and holding a symbol** of the Staff or the Partition view opens a
    card that explains it, with the app's wording: a note (which, and how long), a
    rest, a sharp, flat or natural, a clef, the key and the time signature, a dot,
    a flag, a beam, a ledger line, a bar line, a tie. The touch forgives — the
    nearest symbol within 14 points — and a tip says the gesture exists until it
    is used or dismissed.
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

## Android

The same code also runs on Android, from nsh's Android backend: the library, the
dialog, the views (Cascade and Staff on a phone, the page too on a tablet),
Bravura drawn as text, the name on the awaited key, the rhythm card, a card opened
by holding a symbol, both orientations. It was run on an emulator (a Pixel 3a,
Android 14) on 2026-12-05, not on a device — as a phone, then with its screen set
to a tablet's (2560 × 1600 at 320 dpi, `adb shell wm size` and `wm density`).

| | |
|---|---|
| ![The library on Android](docs/nsh-app-android-library.png) | ![The staff on Android, waiting for the first note of the Arabesque](docs/nsh-app-android-staff.png) |

![The page on an Android tablet, and the card of a clef that was held](docs/nsh-app-android-tablet.png)

What Android does **not** have yet:

- **No piano.** The keyboard is read through CoreMIDI, which is Apple's; Android
  needs its own listener (the Flutter app's engine has one). Without it the
  screen says *No MIDI device*, and only the demo plays.
- **No sound.** The synthesizer is portable but the output is opened on Apple
  platforms only.
- On a phone lying on its side (393 points high here) the column of transport
  buttons is taller than the room left for it: it touches the view switch and the
  system's home bar. An iPhone on its side is 430 high and fits.

`nsh/android/` is a small library crate — Android loads an nsh app as a shared
library its Java runtime calls into — and `nsh/android/bundle.sh`, which makes the
`.apk` with Cargo, a JDK and the Android SDK's own tools: the NDK's compiler,
`javac` on the Java runtime nsh's crate ships as sources, `d8`, `aapt2`,
`zipalign`, `apksigner` with the SDK's debug key. No Gradle, and no nsh
command-line tool, as on iOS.

## What was left out

- What the developer excluded: accounts, subscriptions, notifications, profiles —
  and with them everything that needs the backend (the online catalogue, rewards,
  leaderboards). One slice of it was tried since — reaching the backend, signing
  in with Google, listing the catalogue: see [HUB.md](HUB.md). Then buying a
  subscription, against Apple's local test store: see [SHOP.md](SHOP.md). Then
  receiving a push, in an iOS simulator: see [PUSH.md](PUSH.md).
- The *Piano sound* and *Sound output* settings: one piano, on the device's
  default output.
- **Drums.** The four drum scores are listed and say they cannot be played here.
- Practising a range of bars, fingering, the Help screen.
- On the Staff view: repeat signs and voltas (the music is drawn unrolled, as it
  is played), slurs, and tuplet numbers. Note names in solfège (do, ré, mi).
- Translations (English only) and remembering the settings between two launches —
  the tip about holding a symbol comes back at each launch.

The engraving is still the render spike's (the back office's painter ported to
Rust), not the Flutter app's.

## Where the code is

| | |
|---|---|
| `play/src/session.rs` | the game clock: wait mode, free run, count-in, the tally. No GUI |
| `play/src/keys.rs` | which keys the keyboard shows and where each one is |
| `play/src/roll.rs` | the Staff view: what to draw for an instant of the piece, as operations. No GUI |
| `play/src/aid.rs` | the reading aid: a note's name as written, its figure, the beats it lasts |
| `play/src/help.rs` | what a held symbol is and what its card says; where every symbol is on a view |
| `nsh/src/catalog.rs`, `library.rs` | the bundled scores and the library screen |
| `nsh/src/player.rs`, `stage.rs` | the player; what its canvases draw (cascade, staff, keyboard, icons) |
| `nsh/src/setup.rs`, `settings.rs` | the settings dialog; the settings |
| `nsh/src/sound.rs` | the piano and the click: the synthesizer, the mixer, the audio output |
| `nsh/src/app.rs` | the root: library ↔ player, and the one MIDI listener both share |
| `nsh/android/` | the library Android loads, its manifest, and the script that makes the `.apk` |
| `online/`, `nsh/src/hub.rs` | the backend (gRPC, sign-in) and its section of the library — a trial, see [HUB.md](HUB.md) |
| `nsh/src/shop.rs`, `storekit.rs`, `nsh/ios/store.swift`, `nsh/build.rs` | the Premium section and Apple's store behind it (StoreKit 2, through the app's one Swift file, which Cargo compiles) — a trial, see [SHOP.md](SHOP.md) |
| `nsh/src/notify.rs`, `apns.rs` | the Notifications section and iOS's pushes behind it — a trial, see [PUSH.md](PUSH.md) |
| `nsh/tests/app.rs`, `nsh/app.test.ts` | the whole app without a window, keys played; the same app driven on a real platform |

About 8 500 lines with their tests and comments. The controls (segmented buttons,
switch, slider, dialog) are plain views with a press handler: nsh's own headless
components were not needed.

## Running it

```bash
# from apps/music-rust-ui/nsh
cargo run                 # the app; plug a MIDI keyboard in
cargo run -- app demo     # no keyboard at hand: once Play is pressed, the score plays itself
```

On Android, with an emulator running or a device plugged in:

```bash
android/bundle.sh         # → target/android/ScoreSpike.apk (arm64, debug-signed)
adb install -r target/android/ScoreSpike.apk
adb shell am start -n com.example.cymbrascorespike/com.longbridge.nsh.AppActivity \
    --es nsh.env.CYMBRA_DEMO 1    # demo; leave the extra out for the app as it is
```

On iOS it is the same bundle as the play prototype (`ios/bundle.sh`, see
[PLAY.md](PLAY.md#ios)); it now opens on the library. On a simulator, which no
keyboard can be plugged into, `SIMCTL_CHILD_CYMBRA_DEMO=1 xcrun simctl launch …`
starts it in demo.

### The app driven on a real platform

`nsh/app.test.ts` is a smoke test for nsh's own runner — what `integration_test` is
to a Flutter app. It opens a score, confirms the settings, lets the piece run and
goes through the views; on a real platform the steps are the platform's own taps
and it leaves a picture of each screen in `target/e2e/`.

```bash
# from apps/music-rust-ui/nsh, with the nsh command-line tool at the crates' version
# (these were run on 0.8.0; not again since the crates moved to 0.10.1)
nsh test                                        # without a screen, a few seconds
nsh test --target ios --device "<simulator>"    # the app in a booted iOS simulator
nsh test --target android                       # on a running emulator or a plugged device
```

The tool refuses to run at another version than the crates ask for. It builds its
own development host with Cargo; that host does not carry the SoundFont, so the
app is silent there. For Android it needs `ANDROID_HOME` and `ANDROID_NDK_HOME`,
and on its first run downloads its Android runtime (137 MB, from the nsh release
on GitHub) — the iOS run downloads nothing. The runner also has `--target macos`,
which was not tried. What a test cannot do on a device is play the piano — nothing
injects MIDI there — so the wait mode with keys played, the settings and the
reading aids stay in `tests/app.rs`. It is not in CI: the runner would need the
tool installed.

## What was checked, and how

| What | How | Result |
|---|---|---|
| The game clock: waiting, early keys, repeated notes, free run, count-in, misses, speed, back one bar | unit tests in `play/src/session.rs` | pass |
| The keyboard's range and the place of each key | unit tests in `play/src/keys.rs` | pass |
| What the canvases draw: covers, falling notes, lit and named keys, the cursor's heads per hand | recorded canvas operations, unit tests in `nsh/src` | pass |
| Library → card → settings → Play → keys → summary → Retry | `nsh/tests/app.rs` on nsh's headless driver: keys and time both sent through the inbox a MIDI keyboard fills | pass |
| The settings change the hands, the tempo and the page; closing the dialog drops the draft | same | pass |
| The Staff view: two staves for two hands, the music moving under the line, beams, accidentals and rests drawn, the staff fitting any height | unit tests in `play/src/roll.rs` | pass |
| A note is named as written; a figure is counted in the beats of the bar; every symbol has a card; a press finds the symbol under or nearest the finger | unit tests in `play/src/aid.rs`, `help.rs` and `lib.rs` | pass |
| Staff view on screen: the three views offered, the keyboard under the staff, the rhythm card once the score waits, a long press opening the card of the symbol under the finger, the tip going away, the keyboard hidden from the settings | `nsh/tests/app.rs` | pass |
| The page is not offered on a phone, and gives way to the staff when the window becomes one | same | pass |
| Free run counts in and ends at 0 % when nobody plays | same | pass |
| Back to the library; a drum score says it is not played | same | pass |
| A phone held upright: nothing of the top bar, the staff, its keyboard or the tip is cut off | same, in a 390 × 844 window | pass |
| Nothing under the camera or the home indicator | same, in a 430 × 932 window with a phone's insets (59 on top, 34 at the bottom), then on its side (59 on both sides, 21 at the bottom) | pass |
| Which notes and beats the playhead went over | unit test in `play/src/session.rs` | pass |
| The written part sounds every note once and lets it go, with and without wait mode; muted, only the metronome is left | unit tests in `nsh/src/player.rs`, on the cues the clock gives | pass |
| A note sounds and dies away; silencing one voice leaves the other; the click is mixed in | unit tests in `nsh/src/sound.rs`, on the real SoundFont | pass |
| The audio output opens | the app's log on macOS and on the iPad Air simulator: `sound: 48000 Hz, 2 channels` | opens |
| The screens on iOS | the iPad Air simulator, in demo: the four pictures above, both orientations, a piece played to its 100 % summary | as pictured |
| The Staff view and the aids on iOS | the iPad Air simulator, by hand: the staff waiting at the first note of the Arabesque, C♯ on its key, "eighth note · hold 0.5 beats", a note and a clef held | as pictured |
| The screens on Android | an emulator (Pixel 3a, Android 14), driven with `adb`: the library, the dialog, a piece playing in demo on the Cascade and the Staff, the staff waiting at the first note of the Arabesque with C♯ on its key and "eighth note · hold 0.5 beats", the clef held, the phone on its side; then at a tablet's size, both ways up: the three views, a note and a clef held on the staff and on the page | as pictured; on a phone the transport column too tall on its side |
| The app driven by a test on a real platform: library → card → settings → Play in free run → the Staff → back | `nsh test nsh/app.test.ts`, without a screen, then with `--target ios` on the iPad Air simulator and `--target android` on the emulator (Pixel 3a, Android 14), where the taps are the platform's own and the test takes four pictures; both runs filmed (`simctl io … recordVideo`, `adb shell screenrecord`) | pass (8 s; 16 s on the simulator, 18 s on the emulator, each after a two-minute first build) |
| A signed device build | installed with `devicectl` on an iPad Air 13-inch (M2) and an iPhone 15 Pro Max | installed (the build with the Staff view: on the iPad only — the iPhone was out of reach that day) |

## What only a person can check

1. **The piano**, on the Mac, the iPad and the iPhone: the play prototype was played
   on all three; this screen listens to the keyboard the same way but was only run
   in demo and in tests.
2. **The sound itself**: no test listens. The developer heard it on the iPhone
   (2026-12-05). Still to judge: the Mac and the iPad, how late it is after a key,
   and how the written part and the keys sit together.
3. **The margins on a real iPhone**: checked with a phone's insets in tests and on
   an iPad simulator, not on a phone's screen.
4. **How close it feels to the app** — the falling notes at speed, the timing
   window without wait mode, the dialog on a small phone.
5. **Android on a real device**: only an emulator ran it. How smooth the falling
   notes are on a phone, and whether a held finger finds its symbol, are not known.
6. **The Staff view at the piano and on a phone**: how the scrolling reads at
   speed, whether a finger finds the symbol it aims at, and whether holding the
   page gets in the way of scrolling it.

## A note on hot reload

nsh does not keep Flutter's hot reload for an app written in Rust. `nsh run`
watches the sources, rebuilds and **relaunches** the app — about two seconds here —
so the app starts again from its first screen. The reload that keeps the app's
state is for nsh apps written in TSX.
