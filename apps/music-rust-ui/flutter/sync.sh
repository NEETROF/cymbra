#!/usr/bin/env bash
# Assembles `lib/`, `assets/` and two Kotlin files, which are not in git:
#
#   own/lib          the twin's own files (in git)
#   ../../music/lib  the Flutter app's, of which only what `own/lib/main.dart`
#                    reaches is copied (`tool/borrow.py` says which)
#
# A file of `own/lib` stands in for the app's file of the same path. Run it
# again after changing either side. The app's generated files (`*.g.dart`,
# `*.freezed.dart`, `l10n/gen`, `src/rust`) must exist: `melos run generate` in
# the repository does that.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$here/../../music"

borrowed="$(python3 "$here/tool/borrow.py" "$app/lib" "$here/own/lib")"
mkdir -p "$here/lib"
# Nothing of a previous run is kept: a file no longer borrowed must not linger.
find "$here/lib" -type f -delete
while IFS= read -r path; do
  mkdir -p "$here/lib/$(dirname "$path")"
  cp "$app/lib/$path" "$here/lib/$path"
done <<< "$borrowed"
cp -R "$here/own/lib/." "$here/lib/"
# The measuring script, as it is for the whole app.
cp "$here/../perf/flutter_perf_main.dart" "$here/lib/perf_main.dart"
# And its no-halo switch, in the three painters that draw a halo.
cp "$here/../perf/flutter_perf_flat.dart" "$here/lib/perf_flat.dart"
python3 "$here/tool/flat.py" "$here/lib"

mkdir -p "$here/assets/soundfonts" "$here/assets/fonts"
for level in beginner intermediate advanced; do
  mkdir -p "$here/assets/scores/$level"
  cp "$app/assets/scores/$level/"*.musicxml "$here/assets/scores/$level/"
done
cp "$app/assets/soundfonts/UprightPianoKW-20220221.sf2" \
  "$app/assets/soundfonts/UprightPianoKW-LICENSE-CC0.txt" "$here/assets/soundfonts/"
cp "$app/assets/fonts/Bravura.otf" "$app/assets/fonts/OFL.txt" "$here/assets/fonts/"

# Android's sound goes out through the app's own Kotlin: an `AudioTrack` that
# pulls from the engine, and the channel that starts it.
kotlin="android/app/src/main/kotlin/org/cymbra/music"
cp "$app/$kotlin/AudioRouter.kt" "$app/$kotlin/EngineOutput.kt" "$here/$kotlin/"

# The app's versions of every package, the first time.
[[ -f "$here/pubspec.lock" ]] || cp "$app/pubspec.lock" "$here/pubspec.lock"

echo "$(wc -l <<< "$borrowed" | tr -d ' ') files borrowed, $(find "$here/own/lib" -name '*.dart' | wc -l | tr -d ' ') of the twin's own"
