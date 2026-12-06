# The Flutter twin — the app, cut down to what the nsh prototype does

[PERF.md](../PERF.md) first timed the nsh prototype beside the whole Flutter app,
which is not a like-for-like pair: the app carries accounts, flags, purchases,
Firebase, usage tracking and four languages, and the prototype none of it. This
directory is the other half of a fair pair: **a Flutter app that does what the
prototype does and nothing else** — the library of bundled scores, the settings
dialog, the player with its three views, the piano's sound and a USB-MIDI
keyboard.

It is not a rewrite. It is **the app's own code for those screens**, with what
lies outside the prototype's scope replaced by stand-ins that do nothing:

- `own/lib/` — the twin's own files, about 1 000 lines: `main.dart`, the
  library screen as a guest sees it, the summary a run ends on, and some twenty
  stand-ins, each at the path of the app's file it replaces and each saying in
  its first lines what it stands in for (no preferences kept, no usage counted,
  no catalogue, no leaderboard, no rating, no rewards, one piano, no drum kit).
- everything else — the player screen, the settings dialog, the player's state
  and its clock, the five painters, the score card and its generated cover, the
  reading aids, the engine's bindings — is **borrowed from `apps/music/lib` as it
  is**: about 135 files that `sync.sh` copies into `lib/` (not in git). The
  twin draws a frame with the same code as the app, driven the same way.
- the engine is the app's Rust crate (`apps/music/rust`, through its
  `rust_builder` plugin): the same parser, the same synthesizer.

On Android the sound goes out through the app's own Kotlin as well
(`AudioRouter.kt`, `EngineOutput.kt`: an `AudioTrack` that pulls from the
engine), which `sync.sh` copies beside the twin's activity. That is why the
Android project keeps the app's package, `org.cymbra.music` — the engine names
its entry points after it — under the twin's own identifier.

`tool/borrow.py` decides what is borrowed: it starts from `own/lib/main.dart`
and follows the imports; a file that exists under `own/lib` is the twin's, any
other is the app's. `tool/borrow.py ../../music/lib own/lib --why` shows that
nothing outside Flutter, Riverpod, Freezed's annotations, `intl` and
`flutter_rust_bridge` is reached — no plugin but the engine's is linked.

The package is named `music`, like the app, so that the borrowed files and the
measuring script resolve unchanged. Melos ignores it.

## What differs from the prototype

Left in, because it is inside files borrowed whole — none of it runs during a
measurement:

- the settings dialog offers *Open the MIDI monitor* and the first-run tour of
  its controls is started (and shows nothing: the layer that draws it is not
  mounted);
- the player still has the app's keyboard shortcuts, its on-screen keyboard
  played by touch, and the code of the drum views and of the microphone input,
  which nothing reaches;
- the generated translations of four languages are compiled in; only English
  is offered.

Different on purpose, as in the app: landscape only (the prototype turns), and
the page is refused on a phone by the app's rule, not by the window's size.

Left out, as in the prototype: the three trial sections of its library
(sign-in and catalogue, the shop, pushes) — run the prototype with
`PERF_ALONE=1` for a like-for-like start-up.

## Build and run

```bash
# from apps/music-rust-ui/flutter — the app's generated files must exist
# (`melos run generate --no-select` at the repository's root)
./sync.sh                       # assembles lib/ and assets/
flutter pub get
flutter analyze && flutter test
flutter run -d macos            # or: flutter build macos --release
```

For a measurement the build carries the same script as the whole app's
(`../perf/flutter_perf_main.dart`, which `sync.sh` puts at `lib/perf_main.dart`).
`sync.sh` also puts the script's one switch in the three painters that blur
something (`tool/flat.py`): with `PERF_FLAT` set, a run draws no halo; without
it the painters draw what the app's draw:

```bash
flutter build macos --release -t lib/perf_main.dart
../perf/measure.sh twin build/macos/Build/Products/Release/MusicTwin.app play:cascade /tmp/twin.log

flutter build ios --release --no-codesign -t lib/perf_main.dart   # then sign and install, as PERF.md says
../perf/device.sh twin <device> play:cascade /tmp/twin.log

flutter build apk --release --target-platform android-arm64 -t lib/perf_main.dart
adb -s <serial> install -r build/app/outputs/flutter-apk/app-release.apk
../perf/android.sh twin <serial> play:cascade /tmp/twin.log
```

`PERF_SCORE=arabesque-l-66-no-1-in-e-major` plays the dense score instead of
*Ode to Joy*; `PERF_SHOTS=<directory>` has the app draw itself into pictures;
`PERF_SILENT=1` starts it without its sound (the prototype has none on
Android). On Android the switches are system properties and the pictures
come back through the system's log — the head of
`../perf/flutter_perf_main.dart` says how.

Identifier `com.example.cymbramusictwin` on the three platforms: it shares
nothing with the real app. On macOS it is signed ad hoc and not sandboxed; on
iOS the project names no team; on Android the machine's debug key signs it, the
activity is landscape only, and it asks for no permission.
