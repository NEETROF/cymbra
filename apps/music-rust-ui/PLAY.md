# The play prototype — a score that waits for the piano, in nsh

The render spike asked *can nsh draw a score?* ([EVALUATION.md](EVALUATION.md): yes).
This second prototype asks the next question: **can nsh carry the part of the app
that matters — playing a test score at a piano plugged in over USB — on macOS and on
iOS, from one code base?** It was written on 2026-12-05, after the render spike's
verdict set GPUI aside, and outside OpenSpec at the developer's request.

Short answer: **yes. On macOS it was played at a real piano over USB, each hand and
both, to the last bar; on a real iPad and a real iPhone the same piano was
recognised and the prototype works.** One code base, no platform-specific screen
code. What is left is small ([below](#what-only-a-person-can-check)).

The step after this one — the app's library and its player, with the settings —
is in [APP.md](APP.md).

![The play screen in the iPad simulator, mid-demo](docs/nsh-play-ipad-demo.png)

## What it does

Ode to Joy (or the Minuet, or the Arabesque) is engraved to the window's width. A
translucent band marks the notes to play now, their heads drawn in blue. The score
**waits**: when every key of the step has been struck — in any order, with no time
limit — the band moves to the next step. A head goes back to black as soon as its
key is struck; a key the step did not ask for is counted as a wrong note and changes
nothing else. The page scrolls to keep the system being played in view. This is the
app's Wait Mode reduced to its core.

It waits for **one hand** — the right one unless told otherwise. The other hand's
notes stay on the page but are not asked for (playing them counts as wrong notes).
The first button in the status bar goes round *Right hand → Left hand → Both hands*
and starts the piece again; a hand is a staff, the upper one being the right hand.

Every MIDI keyboard connected to the machine is listened to, including one plugged in
after the app started. There is no sound output: a digital piano makes its own.

The **Demo** button plays the score by itself at its own tempo, through the same
path a keyboard's keys take — for a desk with no piano on it, and for the simulator.

## Where the code is

```text
score bytes ─▶ crates/musicxml-core   parse, system breaks, playback schedule (shared with the app)
                      │
       paint/ ────────┤  the engraving; now also says where each note head is
                      │
       play/ ─────────┤  the steps to play, where each is on the page, the wait-mode game,
                      │  the MIDI byte parser — no GUI, no MIDI library, 21 unit tests
                      │
       nsh/ ──────────┘  src/play.rs   the screen: two canvases, a status line, two buttons
                         src/midi.rs   CoreMIDI (macOS and iOS)
                         src/inbox.rs  how keys cross from CoreMIDI's thread to nsh's
```

The rule of the render spike still holds: the shell decides nothing musical. Which
notes are expected, where the cursor goes and what a key does are computed in
`play/` and tested there without a window.

## Running it

```bash
# from apps/music-rust-ui/nsh — macOS, with a keyboard plugged in
cargo run -- play                    # Ode to Joy, right hand; or: play minuet, play arabesque
cargo run -- play ode midi both      # both hands (or: left) — the button in the window does the same
```

```bash
# no keyboard at hand: the score plays itself (or press Demo in the window)
cargo run -- play ode demo
```

```bash
# or a virtual CoreMIDI keyboard, in a second terminal: appears, plays 20 steps of the right hand, leaves
cargo run --example virtual_keyboard -- ode 20
```

### iOS

`nsh/ios/bundle.sh` builds the same crate for iOS with stock Cargo and wraps the
binary in an `.app` (an `Info.plist` and a signature are all an nsh app needs — its
scene delegate is installed from Rust). The `nsh` command-line tool is not involved.

```bash
# from apps/music-rust-ui/nsh — the simulator
ios/bundle.sh simulator
xcrun simctl install booted target/ios/simulator/ScoreSpike.app
xcrun simctl launch booted com.example.cymbrascorespike
```

A device build must be signed with a development identity and a provisioning profile
that includes the device; Xcode's automatic wildcard profile (`iOS Team Provisioning
Profile: *`) does:

```bash
IOS_SIGN_IDENTITY="Apple Development: …" \
IOS_PROFILE="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles/<id>.mobileprovision" \
  ios/bundle.sh device
xcrun devicectl device install app --device "<device name>" target/ios/device/ScoreSpike.app
```

On iOS the app opens straight on the play screen. Plug the piano in with a
USB-C cable (or a Lightning camera adapter); the status line names it.

## What was checked, and how

| What | How | Result |
|---|---|---|
| The game: chords, wrong notes, repeated notes, ties, restart, one hand at a time | 23 unit tests in `play/` | pass |
| MIDI bytes → key events (running status, velocity-0 note-off, real-time bytes inside a message, SysEx) | unit tests in `play/src/midi.rs` | pass |
| A key reaches the game and the game reaches the screen | `nsh/tests/play.rs`: keys pushed from the test's thread through the same inbox CoreMIDI fills, on nsh's headless driver | pass |
| The cursor's canvas lies exactly over the score's, also after a resize, and the game survives the resize | same | pass |
| One hand is asked for, the other hand's keys are wrong notes, and the button changes hands and starts again | same; and the button tapped in the iPad simulator | pass |
| Cursor band and blue heads are drawn where the notes are | nsh's own offscreen render of the two canvases at steps 0 and 9 | correct |
| **Real CoreMIDI on macOS, hot-plug included** | the virtual keyboard started 4 s *after* the app: it was noticed, connected, and its steps (the right hand's) moved the game past step 12 | works |
| **A real piano on macOS** | the developer's piano over USB, 2026-12-05: recognised; Ode to Joy played with the right hand, the left hand and both — the score followed and scrolled to the end; the piano unplugged and plugged back while the app ran was picked up again | works |
| The same crate on iOS | built for the simulator, launched on an iPad Air (iOS 17.2): score in Bravura, status line, CoreMIDI answering "no keyboard" ([picture](docs/nsh-play-ipad-waiting.png)) | works |
| Demo, cursor and auto-scroll on iOS | Demo pressed in the simulator; screenshot at step 20 ([above](docs/nsh-play-ipad-demo.png)) | works |
| A signed device build | `ios/bundle.sh device` (release), installed on an iPhone 15 Pro Max with `devicectl` | installed; not launched (the phone was locked) |
| **A real piano on a real iPad** | the same build installed and launched with `devicectl` on an iPad Air 13-inch (M2), the developer's piano plugged into it, 2026-12-05 | works: piano recognised |
| **A real piano on a real iPhone** | the build installed earlier on the iPhone 15 Pro Max, opened by the developer with the piano plugged in, 2026-12-05 | works |

Numbers, on the same machine as the evaluation (M2 Max, Xcode 27.2, rustc 1.99):

| | |
|---|---|
| iOS simulator build, debug, from a warm desktop build | 46 s |
| iOS device build, release | 1 min 15 s |
| iOS executable, release | 21.9 MB (macOS: 34.2 MB — the desktop manifest turns on editor, terminal, plots… that the iOS one leaves out) |
| Code written for the prototype (comments included) | `play/` ≈ 490 lines, `nsh/src/{play,midi,inbox}.rs` ≈ 730, their tests ≈ 700 |

## What nsh was like for this

- **One code base really did run on both.** The play screen has no line that is
  specific to iOS; the only per-platform code is the 10-line `main`. The first iOS
  launch showed the screen correctly, Bravura included.
- **The threading model fits CoreMIDI.** nsh runs the app on an engine thread and
  offers `run_on_main_thread`; CoreMIDI needs its client created on the main thread
  (its notifications arrive on that thread's run loop) and calls back with keys on a
  thread of its own. An engine task can be woken from any thread through its
  `Waker`, the way nsh's own `OnMainThread` does it, so the bridge is a 60-line
  queue (`inbox.rs`) and no polling.
- **Testing through the real seam was easy.** The headless driver reacts to a
  message pushed from the test's thread exactly as the app reacts to CoreMIDI, and
  presses buttons by test id.
- **Two stacked canvases work** (`absolute` over a sized parent): the score is
  recorded once per width, the overlay at each key. On the Arabesque that keeps a
  key press from re-recording ten thousand operations.
- **What it did not give:** no MIDI module of its own (hence the `coremidi` crate —
  whose 0.9.2 cannot share a workspace with GPUI 0.2.2, which pins
  `core-foundation` to exactly 0.10.0: one more reason the nsh shell is its own
  workspace); nothing documented about building a Rust-rooted app for iOS without
  the `nsh` tool — the `Info.plist` here was written by reading
  `nsh-platform-ios`'s source.

## What only a person can check

1. **A real piano on macOS** — done (see the table): each hand, both hands, and
   unplugging and plugging the piano back.
2. **An iPad**, which is where a score belongs — done (see the table).
3. **The iPhone** — done (see the table).
4. **How it feels**: the delay between a key and the cursor moving, at the piano.
   Nothing here measured latency.

## What this prototype is not

No sound, no tempo-following mode, no scoring, no fingering, no repeats UI, no MIDI
device picker, no Android, no drums. Its engraving is the render spike's (a port of
the back office's painter), not the Flutter app's.
It is a way to judge nsh on the hard part of the app, not the beginning of a rewrite:
whether to go further is still a separate decision.
