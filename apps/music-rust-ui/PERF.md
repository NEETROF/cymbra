# Speed — the nsh prototype beside the Flutter app (a measurement)

The trials before this one asked whether things can be done at all
([HUB.md](HUB.md), [SHOP.md](SHOP.md), [PUSH.md](PUSH.md)). This one asks **what
they cost to run**: three programs, built optimised, opening the same screens and
playing the same two pieces on three machines.

| | |
|---|---|
| **The Flutter app** | the whole product, as it is in `apps/music` |
| **The Flutter twin** | the same app cut down to what the prototype does and nothing else ([`flutter/`](flutter/README.md)): its own player, dialog, state and painters, with accounts, flags, purchases, Firebase, usage tracking and the rest replaced by stand-ins that do nothing |
| **The nsh prototype** | the library and the player in Rust ([APP.md](APP.md)), drawing what the app draws — halos, gradients, the rings a judged key leaves, the score pill |

It was done in two passes. The first timed the prototype beside the whole app
when the prototype drew less than it; its figures are [kept below](#the-first-pass)
because they read differently now. This is the second pass: **the same scene on
both sides, and a Flutter program of the same scope.**

## What came out

1. **The rest of the app is not what a frame costs.** The twin, with everything
   outside the player gone, uses the processor time of the whole app while
   playing, to the percent, on the Mac and on the iPad; it starts no sooner
   either, and holds a little less memory (2 to 15 %). Timing the prototype against the
   whole app was fair for those figures.
2. **Drawing the same scene, who is ahead depends on the machine.** In the view
   where notes fall (Cascade) the prototype uses 44 % of a core against Flutter's
   62 % on the Mac, **162 % against 34 % on the iPad**, and on a 2020 Android
   tablet it is the one that drops frames (47 a second against 60).
3. **The halos are most of that.** Without them the prototype's Cascade falls
   from 162 % to 45 % on the iPad. Flutter asks its graphics processor for a
   blur; nsh's canvas has the processor compute it. Drawn as a few stacked
   outlines instead, they cost half (86 %).
4. **Where little is redrawn, the prototype wins everywhere.** Its engraved page
   (Partition) costs 9 to 14 % of a core where Flutter's costs 34 to 54 % — and
   on the Android tablet it is Flutter that drops frames there (43 to 49 a
   second).
5. **Lighter and quicker on Apple's systems, not on Android.** A third to a half
   of the memory and a start-up 60 to 165 ms shorter on the Mac and the iPad;
   on the tablet the two start alike and the prototype's Cascade holds three
   times the twin's memory.

Read the [limits](#what-this-does-not-say) before quoting any of it.

## On a Mac

MacBook Pro, Apple M2 Max, macOS 27.2, built-in display at 120 Hz. Windows of
800 × 600 points, in front. Both hands, at the score's tempo, not waiting for a
keyboard, the written part sounding. *Ode to Joy* is the simple piece; Debussy's
first *Arabesque* the dense one.

![Processor time while playing, on the Mac](docs/perf-cpu-mac.svg)

| | Flutter app | Flutter twin | nsh prototype |
|---|---|---|---|
| **Asked for → the program's own `main`** | 244–254 ms | 232–246 ms | 57–66 ms |
| **Asked for → first screen drawn** | 347–355 ms (the entry screen) | 351–366 ms (the library) | 290–300 ms (the library) |
| **Left alone on that screen** | 0.8 % of a core, 165 MB, 44 threads | 0.7 %, 153 MB, 42 threads | 0.7 %, 92 MB, 14 threads |
| ***Ode to Joy*, Cascade** — processor | 61–62 % of a core | 61–62 % | 43–44 % |
| … memory | 422–425 MB | 396–399 MB | 144 MB |
| ***Ode to Joy*, Staff** | 47 %, 329–340 MB | 47 %, 282–289 MB | 34 %, 138–146 MB |
| ***Ode to Joy*, Partition** | 42 %, 265–272 MB | 42 %, 242–246 MB | 9 %, 173 MB |
| ***Arabesque*, Cascade** | 68–69 %, 439–455 MB | 68–69 %, 413–415 MB | 48 %, 146–148 MB |
| ***Arabesque*, Staff** | 47–49 %, 289–317 MB | 49 %, 266–291 MB | 39–40 %, 152–154 MB |
| ***Arabesque*, Partition** | 52–54 %, 274–278 MB | 54 %, 253–256 MB | 12 %, 424–425 MB |
| **Frames** | 120 a second, none late | 120 a second, none late | 120 a second; at most 1 late in 1 800, except on the page (up to 3, and 4 to 8 with the *Arabesque*) |

Ranges are the lowest and highest of the runs: five start-ups after a discarded
first one; three runs of 15 seconds in Cascade, two in each other view, the three
programs taking turns.

On this machine nobody would tell the three apart by eye, and the prototype does
it with 70 to 80 % of Flutter's processor time where everything moves and a fifth
of it on the page. The dense piece costs everyone a little more and changes no ranking.
One figure goes the other way: the prototype's page holds the whole score as one
drawing, and the *Arabesque*'s is a long one — 424 MB, more than Flutter.

Flutter's frames, opened up: 1.0 ms to build and 2.5 ms to draw in Cascade for
the simple piece, 2.0 and 2.9 ms for the dense one (99 in 100 under 5 ms),
against 8.3 ms available.

## On an iPad

iPad Air 13-inch (M2), iPadOS 27.3, 60 Hz, plugged into the Mac. The whole
screen, landscape, 1590 × 1192 points — four times the pixels of the Mac's
windows.

![Processor time while playing, on the iPad](docs/perf-cpu-ipad.svg)

| | Flutter app | Flutter twin | nsh prototype |
|---|---|---|---|
| **Process started → the program's own `main`** | 128–130 ms | 113–140 ms | 14–16 ms |
| **Process started → first screen drawn** (the library) | 296–316 ms | 299–317 ms | 139–145 ms |
| **Left alone on that screen** | 1 % of a core, 224–291 MB | 1 %, 215–220 MB | 1 %, 79–80 MB |
| ***Ode to Joy*, Cascade** — processor | 34 % of a core | 34 % | **162 %** |
| … memory | 313–321 MB | 311 MB | 149–150 MB |
| ***Ode to Joy*, Staff** | 38 %, 317–318 MB | 36–37 %, 308–309 MB | 47 %, 149 MB |
| ***Ode to Joy*, Partition** | 34 %, 331–332 MB | 34 %, 325–327 MB | 10 %, 229 MB |
| ***Arabesque*, Cascade** | 39 %, 343–345 MB | 39 %, 335–336 MB | **106 %**, 151 MB |
| ***Arabesque*, Staff** | 38 %, 348–349 MB | 38 %, 334–335 MB | 46 %, 147–151 MB |
| ***Arabesque*, Partition** | 43 %, 341 MB | 42 %, 331–333 MB | 14 %, 635–637 MB |
| **Frames** | 60 a second, none late | 60 a second, at most 1 late in 900 | 60 a second, none late — except the *Arabesque*'s page: 59.4, 21 to 25 late in 891 |

Five start-ups after a discarded first one; three runs of 15 seconds in Cascade
and two in each other view, the programs taking turns.

Every frame is still on time, so the eye sees nothing of it — but the
prototype's Cascade keeps more than one and a half cores busy where Flutter
keeps a third of one. That is battery and heat. The simple piece costs the
prototype *more* than the dense one here: its notes are longer and wider, and
what costs is the area of the halos, not the number of notes
([below](#what-the-halos-cost)).

Flutter's frames, opened up: 3.1 ms to build and 1.1 ms to draw in Cascade (99
in 100 under 4 ms and 2 ms), against 16.7 ms available.

A start-up after a pause, or right after an install, is another matter: 0.2 to
0.8 s for the prototype and 0.75 to 1.6 s for the app, from a handful of launches
nobody controlled. The table is for an app opened again shortly after it was
closed.

## On an Android tablet

Samsung Galaxy Tab S6 Lite (2020: Exynos 9611, eight cores of which four are
fast, 4 GB), Android 13, 60 Hz, 2000 × 1200 pixels, landscape. The kind of
device the two Apple machines hide. **The whole app was not run here, only its
twin**, and — the prototype having neither piano nor sound on Android yet — the
twin was run with its sound off too. *Ode to Joy* only: the tablet locked itself
half-way through the series, and what followed was discarded.

![Processor time while playing, on the Android tablet](docs/perf-cpu-android.svg)

![Frames a second on the Android tablet](docs/perf-fps-android.svg)

| | Flutter twin | nsh prototype |
|---|---|---|
| **First window shown, as the system times it** | 491–563 ms | 467–524 ms |
| **Left alone on the library** | 0 % of a core, 111–117 MB | 0 %, 100–109 MB |
| **Cascade** — processor | 141–149 % of a core | 179–183 % |
| … frames | 60.1 a second, none late | **46.9 a second, 192 to 197 late in 700** |
| … memory | 150–171 MB | 527–572 MB |
| **Staff** — processor | 158–161 % | 171–172 % |
| … frames | 58.6–59.1 a second, 14 to 22 late | 58.8–59.4 a second, 10 to 17 late |
| … memory | 172–175 MB | 195–199 MB |
| **Partition** — processor | 109–117 % | 120–122 % |
| … frames | **42.9–48.5 a second, 143 to 235 late** | 58.7–58.9 a second, 18 to 20 late |
| … memory | 170–177 MB | 110–114 MB |

Six start-ups; three runs of 15 seconds in Cascade for the twin and two for the
prototype, two in each other view. Memory is what `dumpsys meminfo` charges the
app, graphics included.

Here both programs work hard — more than a core each in every view — and **each
has one view it cannot hold**: the prototype's Cascade, and Flutter's page. The
prototype's is the halos again: one run without them, made before the series,
held 59.8 frames a second. Flutter's is on the other thread: it rebuilds its
page on every frame, 12 ms at the median and 35 ms for one frame in a hundred,
where 16.7 ms is all there is; its Cascade's drawing, at 11 to 12 ms a frame,
is not far from the edge either.

Single runs, for what one run is worth: the twin with its sound on, Cascade,
149 % and 60.1 frames a second (sound costs it 50 MB and no processor time worth
the name); the twin on the *Arabesque*, Cascade, 165 % and 59.7 frames a second.

## What the halos cost

The Flutter app puts a soft glow around each falling note, under each lit key
and behind the notes on the staff: a `MaskFilter.blur`. The prototype asks its
canvas for the same thing, a shadow blurred by the same amount. A switch leaves
them out (`CYMBRA_FLAT`), another draws each as six outlines of the shape, ever
wider and fainter, that add up to a blur's fade (`CYMBRA_RINGS`) — ordinary
strokes, no filter.

![What the halos cost the prototype](docs/perf-halo.svg)

| Cascade, percent of a core | Flutter twin | nsh, blurred | nsh, outlines | nsh, none |
|---|---|---|---|---|
| Mac, *Ode to Joy* | 61–62 | 43–44 | 36 | 28 |
| Mac, *Arabesque* | 68–69 | 48 | 43 | 34 |
| iPad, *Ode to Joy* | 34 | 162 | 86 | 45 |
| iPad, *Arabesque* | 39 | 106 | 69 | 38 |

In the Staff view the outlines bring the prototype level with Flutter on the
iPad (35 % against 37 % for the simple piece, 40 % against 38 % for the dense
one).

Why, as far as the sources say (nsh 0.8.0; none of it was profiled):

- On Apple's systems nsh replays a `<canvas>` with **Core Graphics, on the
  processor** (`nsh-platform-ios/src/canvas.rs`, `drawRect:`; on macOS
  `drawLayer:inContext:`, where a drawing with a blurred shadow also loses the
  shortcut that keeps its unchanging part). A blur there is arithmetic on every
  pixel it covers, on every frame — which is why the cost follows the screen's
  size and the notes' area.
- On Android it replays it with the system's `Canvas` and `setShadowLayer`
  (`CanvasPainter.java`).
- Flutter hands the whole frame to the graphics processor (Impeller), blur
  included.

So the first pass's reading holds, and has a number now: the prototype's drawing
costs the processor by the pixel, Flutter's does not. The outlines are the
cheapest remedy and the least: even with no halo at all the prototype's Cascade
costs more than Flutter's with them on the iPad (45 % against 34 %). The remedy
that was not tried is the one its own page already uses — draw the falling notes
once and move the drawing, instead of drawing them again sixty times a second.

The outlines are not quite a blur: around a note nobody would tell; under a lit
key, where the glow is widest, faint steps show.

## The first pass

Before the prototype drew halos, gradients and rings, on the same Mac and iPad,
against the whole app only:

| Processor, *Ode to Joy* | Flutter app | nsh prototype then | nsh prototype now |
|---|---|---|---|
| Mac, Cascade | 56–59 % | 23–24 % | 43–44 % |
| Mac, Staff | 47 % | 27 % | 34 % |
| Mac, Partition | 43 % | 7 % | 9 % |
| iPad, Cascade | 34–35 % | 32–33 % | 162 % |
| iPad, Staff | 38–39 % | 33–34 % | 47 % |
| iPad, Partition | 34 % | 5 % | 10 % |

It said "half the processor time on the Mac, about level on the iPad" and warned
that the prototype drew less. Drawing the same, the half became 70 %, and level
became five times as much.

## What this does not say

1. **The prototype is still not the product.** The twin shows that the rest of
   the app costs a playing frame nothing; it says nothing of what accounts,
   purchases or a catalogue would cost *in nsh*.
2. **The twin is the app's code, not a rewrite.** It keeps what lives inside
   the files it borrows whole — the app's keyboard shortcuts, its on-screen
   keyboard, four languages compiled in — none of which runs during a
   measurement ([its README](flutter/README.md) lists them). The prototype's
   three trials (sign-in and catalogue, shop, pushes) are switched off for these
   runs (`CYMBRA_ALONE`); that changed nothing measurable (143 ms and 80 MB
   with or without, on the iPad), but their code is still in its binary.
3. **The two pages are not driven alike.** In Partition the prototype moves a
   thin line and redraws an overlay a few times a second; the app repaints its
   page on every frame. The same picture, each framework's own way — and a
   choice in each program's code more than a property of either.
4. **What still differs in the scene.** The prototype's Cascade has no slimmer
   tail for a tied note; its pill shows the share of right keys where the app's
   blends timing in; it has no shake and no firework. The lit keys are the next
   notes' on both sides.
5. **One Android device, one piece, no sound, no whole app.** The tablet is five
   years old and mid-range; a current phone would say something else again.
   Nothing was measured on a phone.
6. **Frames are counted where each framework says they began**, not where they
   reached the glass: Flutter's own frame timings on one side, the instants nsh
   hands the app's animation loop on the other. Nothing measured the graphics
   processor's own load, nor energy — and the graphics processor is exactly
   where Flutter puts the work the prototype's processor does.
7. **Processor time is the whole process's, all threads.** Over 100 % means
   more than one core busy. On the devices each app accounts for itself
   (`getrusage`); work the system does on an app's behalf in its own processes
   — putting the frame on the glass, mixing the sound — is in nobody's figure.
8. **Memory is not one thing.** `top` on the Mac, the "physical footprint" on
   the iPad, `dumpsys meminfo` on Android: comparable across programs on one
   machine, not across machines.
9. **The delay between a key and its sound was not measured.** Both use the
   same synthesizer and the same audio library, in Rust.
10. **The Flutter builds are not the ones in the stores.** They run under
    throwaway identifiers so that they share nothing with the real app's data;
    the app's backend is `localhost`, where nothing answers. On the Mac the
    whole app is unsigned, forgets its guest session and opens on the entry
    screen rather than the library. They are built with a newer Flutter than
    CI's (3.47.5), and the whole app's iOS build carries a change to how it
    declares its window, without which it does not start at all (below).
11. **Two pieces, a few runs each, one day**, other programs open on the Mac
    (load average 2 to 5).

## How it was measured

Nobody clicked. Each app carries a script that does what a person would, and
says when things happen — one line each, `PERF <microseconds since 1970> <what>`:

| | |
|---|---|
| `perf/flutter_perf_main.dart` | the Flutter side, for the whole app and the twin alike: the app's own `main`, unchanged, with the script beside it. It finds widgets in the tree and presses them through the same call a finger's touch arrives by, and reads Flutter's frame timings. Built with `-t`, never part of the app |
| `nsh/src/measure.rs` | the prototype's side: with `CYMBRA_MEASURE` the app opens on a score, already running, and counts the frames of its own animation loop |
| `flutter/` | the twin: `sync.sh` assembles it from `apps/music/lib` and its own stand-ins |
| `perf/nsh-bundle.sh` | wraps the prototype's binary as an app bundle, so that all are opened the same way |
| `perf/measure.sh` | one run on the Mac, from outside: opens the app the way the Finder would (which also brings it to the front), waits for the lines above, reads processor time and memory with `ps` and `top` — the same way for all three |
| `perf/device.sh` | one run on an iPhone or an iPad: launches the installed app through `devicectl` with its script; each app accounts for itself |
| `perf/android.sh` | one run on an Android device: the switches are system properties (`debug.perf.*`), the lines come back through the system log, and the system's own timing of the first window and its account of the memory are added from outside |
| `perf/figures.json`, `perf/charts.py` | the figures of the charts above, written by hand from the runs, and the short script that draws them (`perf/charts.py perf/figures.json docs`) |

What was found on the way:

- **A window behind another costs less.** Started from a shell, the Flutter
  window stayed behind the others and the prototype's came to the front; the
  first figures compared a hidden window with a visible one. All are now opened
  with `open`.
- **An app left running costs the next one.** One series never closed the
  twin's windows: some twenty of them were playing behind the others by the end, and
  every figure of that series was thrown away. The series now closes the three
  before each run.
- **A tablet that locks keeps answering.** Behind its lock screen an app is
  launched, plays and reports — a third of the processor time, every frame "on
  time". The runs made after the tablet locked were recognised by the system
  refusing to time their first window, and discarded.
- **The Flutter app remembers the last view used.** The script asks for its
  view by name every time.
- **Pictures without capturing the screen.** The Flutter script has the app draw
  itself into a file (its own layer tree). The prototype has no such thing in an
  optimised build: that it played is known from its frames and its sound.
- **The Flutter tool CI pins (3.41) cannot build for macOS on this Mac**: its
  check of a framework's architectures does not get on with this Xcode's `lipo`.
  The code generators ran on 3.41.9 and the builds on 3.47.5 (Impeller, Metal).
- **The Flutter app, built with Xcode 27, does not start on iPadOS 27.** An app
  built against this SDK has to declare its windows the newer way (the scene
  life cycle), and this one does not yet. The builds in the stores are made with
  Xcode 26 and are not concerned — until CI's machine, which is not pinned to an
  Xcode, moves on. The measured copy carries the change; it was undone
  afterwards and is the app's own work to do. The twin, made from a current
  template, and the prototype start as they are.
- **A launched app has no environment, on iOS as Dart sees it and on Android at
  all.** On iOS the script asks the system (`getenv`); on Android each switch is
  a system property and each line a line of the log.
- **The iPad's language reaches the script.** It finds screens by their English
  wording, and the iPad speaks French: the apps are launched in English.
- **On Android the two "first frames" are not the same instant.** The prototype
  says its own two frames after its view is mounted, the twin when Flutter
  rasterises one; the table gives the system's timing of the first window
  instead, the same for both.

## Run it

```bash
# From apps/music-rust-ui. The prototype, as an app bundle.
perf/nsh-bundle.sh /tmp/perf

# The twin (the app's generated files must exist: melos run generate).
(cd flutter && ./sync.sh && flutter pub get &&
  flutter build macos --release -t lib/perf_main.dart)

# The whole app with the script beside its main. Do it on a copy of the
# repository or undo it afterwards: a macOS build rewrites files under
# apps/music/macos, and the identifier and signing are changed by hand
# (PRODUCT_BUNDLE_IDENTIFIER in macos/Runner/Configs/AppInfo.xcconfig,
# CODE_SIGNING_ALLOWED = NO in Release.xcconfig).
cp perf/flutter_perf_main.dart ../music/lib/perf_main.dart
(cd ../music && flutter build macos --release -t lib/perf_main.dart)

# One run of each.
perf/measure.sh flutter <music.app> play:cascade /tmp/flutter.log
perf/measure.sh twin flutter/build/macos/Build/Products/Release/MusicTwin.app play:cascade /tmp/twin.log
PERF_ALONE=1 perf/measure.sh nsh /tmp/perf/ScoreSpike.app play:cascade /tmp/nsh.log
```

`start` instead of `play:cascade` measures a start-up; `staff` and `partition`
are the other two views. `PERF_SCORE=arabesque-l-66-no-1-in-e-major` plays the
dense piece; `PERF_FLAT=1` and `PERF_RINGS=1` change the prototype's halos. The
apps play out loud. Give the bundles' paths without `..` in them: the script
finds the process by its path.

On an iPhone or an iPad, unlocked and plugged in:

```bash
# The prototype, signed for the device (nsh/ios/bundle.sh says with what).
(cd nsh && ios/bundle.sh device)
xcrun devicectl device install app --device <device> nsh/target/ios/device/ScoreSpike.app

# The Flutter builds: built unsigned, the whole app given another identifier
# than the real one's (CFBundleIdentifier in the built Runner.app/Info.plist),
# then signed like the prototype — each framework under Frameworks/, then the
# app with the profile's entitlements — so that they install beside the real one.
(cd ../music && flutter build ios --release --no-codesign -t lib/perf_main.dart)
(cd flutter && flutter build ios --release --no-codesign -t lib/perf_main.dart)

# One run of each; the whole app's first run is `onboard`.
perf/device.sh flutter <device> play:cascade /tmp/flutter.log
perf/device.sh twin <device> play:cascade /tmp/twin.log
PERF_ALONE=1 perf/device.sh nsh <device> play:cascade /tmp/nsh.log
```

On an Android device, unlocked, its screen kept on:

```bash
(cd nsh && ANDROID_ORIENTATION=landscape android/bundle.sh)
adb -s <serial> install -r nsh/target/android/ScoreSpike.apk
(cd flutter && flutter build apk --release --target-platform android-arm64 -t lib/perf_main.dart)
adb -s <serial> install -r flutter/build/app/outputs/flutter-apk/app-release.apk

PERF_SILENT=1 perf/android.sh twin <serial> play:cascade /tmp/twin.log
PERF_ALONE=1 perf/android.sh nsh <serial> play:cascade /tmp/nsh.log
```

The prototype's Android package claims the address the real app's Google sign-in
comes back to: uninstall it from a device that has the real app once the runs
are over.

## What was left out

- The rest of the Android series: the dense piece, the outlines, the whole app
  (its package builds under a throwaway identifier and was not installed).
- A phone.
- The falling notes drawn once and moved, in the prototype — the remedy the
  halos point at.
- The graphics processor's load and energy, which is where the two differ most.
- The delay from key to sound.
- A signed Flutter build of the whole app that opens on its library on the Mac.
