# Speed — the nsh prototype beside the Flutter app (a measurement)

The trials before this one asked whether things can be done at all
([HUB.md](HUB.md), [SHOP.md](SHOP.md), [PUSH.md](PUSH.md)). This one asks **what
the two cost to run**: the Flutter app and the nsh prototype, built optimised,
on the same machine, opening the same screens and playing the same piece —
first on a Mac, then [on an iPad](#on-an-ipad), where the answer is not the same.

It is one evening's measurement on two machines. Read the
[limits](#what-this-does-not-say) before the figures: the two programs are not
the same size of thing, and the prototype draws less.

## The figures, on a Mac

MacBook Pro, Apple M2 Max, macOS 27.2, built-in display at 120 Hz. Both windows
800 × 600 points, in front. *Ode to Joy*, both hands, at the score's tempo, not
waiting for a keyboard, the written part sounding.

| | Flutter app | nsh prototype |
|---|---|---|
| **Asked for → the program's own `main`** | 245–250 ms | 55–62 ms |
| **Asked for → first screen drawn** | 346–353 ms (the entry screen) | 260–275 ms (the library) |
| **Left alone on that screen** | 0.7 % of a core, 162 MB, 45 threads | 0.7 % of a core, 88 MB, 15 threads |
| **Playing, Cascade** — processor | 56–59 % of a core | 23–24 % of a core |
| … memory | 417–433 MB | 130–132 MB |
| … frames | 120.0 a second, none late | 119.7–120.1 a second, none late |
| **Playing, Staff** — processor | 47 % | 27 % |
| … memory | 336–338 MB | 131–132 MB |
| … frames | 120.1 a second, none late | 119.8–119.9 a second, one late in one run |
| **Playing, Partition** — processor | 43 % | 7 % |
| … memory | 235–294 MB | 136 MB |
| … frames | 120.1 a second, none late | 120.0 a second, none late |
| **Code, this Mac's processor only** | 50.6 MB (40.0 MB with local symbols stripped) | 41.3 MB (33.4 MB stripped the same way) |
| **What ships beside the code** | 71.3 MB (two SoundFonts, 68.5 MB of it) | the piano's SoundFont, 57.4 MB; scores and fonts are in the binary |

Ranges are the lowest and highest of the runs: five start-ups after a discarded
first one; three runs of 15 seconds in Cascade, two in Staff, and in Partition
five for Flutter and two for nsh.

In one sentence: **on this Mac both draw every frame at 120 a second, and the
prototype does it with about half the processor time in the two views that
move all the time (40 % of the app's in Cascade, 57 % in Staff) and a third to
a half of the memory; it starts some 80 ms sooner.** Nobody watching the two
windows would see a difference in smoothness.

For Flutter the frames can be opened up further: each took about 1 ms to build
and 1.9 ms to draw in Cascade (99 in 100 under 3.5 ms), against 8.3 ms
available. It is nowhere near dropping one here either.

## On an iPad

iPad Air 13-inch (M2), iPadOS 27.3, 60 Hz, plugged into the Mac. Both apps on
the whole screen, landscape, 1590 × 1192 points — four times the pixels of the
Mac's windows. The same piece, the same way.

| | Flutter app | nsh prototype |
|---|---|---|
| **Process started → the program's own `main`** | 128–133 ms | 13–15 ms |
| **Process started → first screen drawn** (the library, both) | 302–317 ms | 140–148 ms |
| **Left alone on that screen** | 1 % of a core, 229 MB | 1 % of a core, 81 MB |
| **Playing, Cascade** — processor | 34–35 % of a core | 32–33 % of a core |
| … memory | 316–321 MB | 147–148 MB |
| **Playing, Staff** — processor | 38–39 % | 33–34 % |
| … memory | 317 MB | 148 MB |
| **Playing, Partition** — processor | 34 % | 5 % |
| … memory | 333 MB | 225–226 MB |
| **Frames, the three views** | 60.0 a second, none late | 60.0 a second, none late |
| **Code** | 50.9 MB (38.7 MB with local symbols stripped) | 50.1 MB (40.7 MB stripped the same way) |
| **The whole app, as installed** | 126 MB | 108 MB |

Five start-ups after a discarded first one; three runs of 15 seconds in Cascade,
two in Staff and two in Partition, the two apps taking turns.

In one sentence: **on the iPad the gap in processor time all but closes in the
two views that move all the time — a few points of a core, where the Mac showed
half — and what stays is memory (half), start-up (some 160 ms sooner) and a page
that hardly redraws.** Neither drops a frame, and nobody would tell them apart
by eye here either.

What moved between the two machines is the prototype, not the app. With four
times the pixels and half the frames, the Flutter app's cost went *down* (56 % of
a core to 34 % in Cascade) and the prototype's went *up* (23 % to 32 %). The
likely reading is that the prototype's drawing costs the processor more per
pixel than Flutter's, which hands that work to the graphics processor; it was
not taken apart, so it stays a reading. It is the first figure here that speaks
against the prototype, and the one a larger trial should look at first.

The Flutter frames, opened up: 3.2 to 4.0 ms to build and 0.6 to 1.1 ms to draw
(99 in 100 under 5.1 ms and 1.6 ms), against 16.7 ms available.

A start-up after a pause, or right after an install, is another matter: 0.2 to
0.8 s for the prototype and 0.75 to 1.6 s for the app, from a handful of launches
nobody controlled. The figures in the table are for an app opened again shortly
after it was closed.

On a device nothing can be read from outside an app, so each says what the
system knows of it: the time the kernel started the process, the processor time
of all its threads (`getrusage`) and the memory the system charges it (its
"physical footprint"). On the Mac the prototype's own account agreed with `ps`
and `top` (1.17 s against 1.32 s over a slightly longer window, 132 MB against
128 MB). Work the system does on an app's behalf in its own processes — putting
the frame on the glass, mixing the sound — is in neither app's figure.

## What this does not say

1. **The two programs are not the same thing.** The Flutter app is the whole
   product: accounts, feature flags, purchases, Firebase, usage tracking, four
   languages, drums, courses, the catalogue. The prototype is the guest's
   library and the player. Start-up time, threads and memory carry all of that
   on one side and none of it on the other. A rewrite that did everything the
   app does would not keep the prototype's figures.
2. **The prototype draws less.** The app's Cascade puts a halo around each
   falling note and each lit key; the prototype's has none. Some of the
   gap in processor time is drawing less, not drawing faster — how much was not
   separated.
3. **The prototype's page hardly moves.** In Partition the prototype redraws
   what changes a few times a second and scrolls now and then; the app rebuilds
   its view on every frame. That is a choice in each program's code more than a
   property of either framework.
4. **Neither machine is a phone.** A fast laptop, then the fastest kind of
   iPad: both hide what a mid-range Android phone would show, and the iPad
   already tells another story than the Mac. Nothing was measured on a phone or
   on Android. A Flutter build for a simulator is not an optimised one, so a
   simulator would say nothing.
5. **Frames are counted where each framework says they began**, not where they
   reached the glass: Flutter's own frame timings on one side, the instants nsh
   hands the app's animation loop on the other. Nothing measured the graphics
   processor (that takes administrator rights), nor energy.
6. **The delay between a key and its sound was not measured.** Both use the
   same synthesizer and the same audio library, in Rust.
7. **The Flutter build is not the one in the stores.** It runs under a
   throwaway identifier so that it shares nothing with the real app's data; its
   backend is `localhost`, where nothing answers. On the Mac it is built for
   both processors and run on one, unsigned; without the keychain's entitlement
   it forgets its guest session, so every launch opens on the entry screen
   rather than the library — the lighter screen of the two. On the iPad it is
   signed for development, keeps its session and opens on the library; it is
   built with a newer Flutter than CI's (3.47.5) and with a change to how it
   declares its window, without which it does not start at all (below).
8. **One short, simple piece**, a few runs, one evening, other programs open on
   the machine (load average 2 to 4).

## How it was measured

Nobody clicked. Each app carries a script that does what a person would, and
says on standard error when things happen — one line each, `PERF <microseconds
since 1970> <what>`:

| | |
|---|---|
| `perf/flutter_perf_main.dart` | the Flutter side: the app's own `main`, unchanged, with the script beside it. It finds widgets in the tree and presses them through the same call a finger's touch arrives by, and reads Flutter's frame timings. Built with `-t`, never part of the app |
| `nsh/src/measure.rs` | the prototype's side: with `CYMBRA_MEASURE` in the environment the app opens on a score, already running, and counts the frames of its own animation loop. `CYMBRA_WINDOW` sizes the window |
| `perf/nsh-bundle.sh` | wraps the prototype's binary as an app bundle, so that both are opened the same way |
| `perf/measure.sh` | one run on the Mac, from outside: opens the app the way the Finder would (which also brings it to the front), waits for the lines above, reads processor time and memory with `ps` and `top` — the same way for both |
| `perf/device.sh` | one run on an iPhone or an iPad: launches the installed app through `devicectl` with its script, and shows the lines it says, each app accounting for itself |

What was found on the way:

- **A window behind another costs less.** Started from a shell, the Flutter
  window stayed behind the others and the prototype's came to the front; the
  first figures compared a hidden window with a visible one. Both are now opened
  with `open`, and a list of the windows on screen (Core Graphics, no screen
  capture) confirmed each was in front while it played.
- **The Flutter app remembers the last view used.** Runs labelled Cascade that
  followed a Partition run were Partition runs; the script now asks for its view
  by name every time, and those runs were filed where they belong.
- **Pictures without capturing the screen.** The Flutter script has the app draw
  itself into a file (its own layer tree). The prototype has no such thing in an
  optimised build: that it played is known from its frames and its sound, not
  from a picture.
- **The Flutter tool CI pins (3.41) cannot build for macOS on this Mac**: its
  check of a framework's architectures does not get on with this Xcode's `lipo`.
  The code generators ran on 3.41.9 and the build on 3.47.5 (Impeller, Metal).
- **The Flutter app, built with Xcode 27, does not start on iPadOS 27.** The
  system stops it as it opens: an app built against this SDK has to declare its
  windows the newer way (the scene life cycle), and this one does not yet. The
  build says so in a warning and succeeds. The builds in the stores are made
  with Xcode 26 (26.6 for the last one) and are not concerned — until CI's
  machine, which is not pinned to an Xcode, moves on. The measured copy carries
  the change (a block in `Info.plist`, plugins and channels registered from
  `didInitializeImplicitFlutterEngine`); it was undone afterwards and is the
  app's own work to do. The prototype, built with the same Xcode, starts as it
  is.
- **On iOS, Dart's `Platform.environment` is empty.** What `devicectl` passes at
  launch reaches the process, not that map; the script asks the system
  (`getenv`).
- **The iPad's language reaches the script.** It finds screens by their English
  wording, and the iPad speaks French: both apps are launched in English.
- **Signing took the identity the profile names**, not the first of the Mac's
  two; with the other one the iPad refuses the install for want of a profile.

## Run it

```bash
# From apps/music-rust-ui. The prototype, as an app bundle.
perf/nsh-bundle.sh /tmp/perf

# The Flutter app with the script beside its main. Do it on a copy of the
# repository or undo it afterwards: a macOS build rewrites files under
# apps/music/macos, and the identifier and signing are changed by hand
# (PRODUCT_BUNDLE_IDENTIFIER in macos/Runner/Configs/AppInfo.xcconfig,
# CODE_SIGNING_ALLOWED = NO in Release.xcconfig).
cp perf/flutter_perf_main.dart ../music/lib/perf_main.dart
(cd ../music && flutter build macos --release -t lib/perf_main.dart)

# One run of each.
perf/measure.sh flutter <music.app> play:cascade /tmp/flutter.log
perf/measure.sh nsh /tmp/perf/ScoreSpike.app play:cascade /tmp/nsh.log
```

`start` instead of `play:cascade` measures a start-up; `staff` and `partition`
are the other two views. Both apps play out loud.

On an iPhone or an iPad, unlocked and plugged in:

```bash
# The prototype, signed for the device (nsh/ios/bundle.sh says with what).
(cd nsh && ios/bundle.sh device)
xcrun devicectl device install app --device <device> nsh/target/ios/device/ScoreSpike.app

# The Flutter app: built unsigned, then given another identifier than the real
# app's (CFBundleIdentifier in the built Runner.app/Info.plist) and signed like
# the prototype — each framework under Frameworks/, then the app with the
# profile's entitlements — so that it installs beside the real one.
(cd ../music && flutter build ios --release --no-codesign -t lib/perf_main.dart)

# One run of each; the first Flutter run is `onboard`.
perf/device.sh flutter <device> play:cascade /tmp/flutter.log
perf/device.sh nsh <device> play:cascade /tmp/nsh.log
```

## What was left out

- A phone, and anything running Android: the measurement that would matter
  most, on the kind of device the iPad is furthest from.
- Why the prototype's cost grows with the screen: what it draws with on each
  system, and where its processor time goes.
- A long, dense piece (*Arabesque*).
- The delay from key to sound, the graphics processor, energy.
- The same drawing on both sides: the prototype with the app's halos, or the
  app without them.
- A signed Flutter build that opens on its library.
