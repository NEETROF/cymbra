#!/usr/bin/env bash
# One measured run on an Android phone or tablet plugged into this Mac.
#
#   perf/android.sh <flutter|twin|nsh> <serial> <start|play:VIEW> <log>
#
# <serial> is what `adb devices` shows. The app is already installed on it
# (PERF.md says how) and the device is unlocked, its screen on.
#
# A launched Android app has none of its launcher's environment, so each switch
# is a system property, `debug.perf.<the variable's name in lower case>`, and
# the apps' lines are read from the system log. Each app says what it used
# itself (`usage`, `idle`), as on an iPad; two things are also read from
# outside, the same way for all three: how long the system took to show the
# app's first window (`am start -W`), and the memory it charges the app
# (`dumpsys meminfo`, which counts the graphics memory an app cannot see of
# itself).
#
#   PERF_SECONDS   how long a playing run is counted for (default 15)
#   PERF_SCORE     the bundled score a playing run opens, by its id (default
#                  ode-to-joy; arabesque-l-66-no-1-in-e-major is the dense one)
#   PERF_ALONE     set, the prototype runs without its three trial sections
#   PERF_FLAT      set, no halo is drawn, by any of the three
#   PERF_RINGS     set, the prototype draws its halos as stacked outlines, no blur
#   PERF_GPU       set, the prototype's cascade is drawn by the graphics processor,
#                  in a GPU view of nsh's (shown on Android since nsh 0.10.0)
#   PERF_SHADER    set, the prototype's cascade is drawn by a shader view; a
#                  number above 1 makes the view that many times smaller than
#                  its picture, shown enlarged
#   PERF_SURFACE   set, the prototype's cascade is drawn onto a surface of its own
#                  by the graphics processor (nsh/android/src/surface.rs), which
#                  moves the notes on at every refresh; `ticks` makes it draw
#                  only the frames nsh lists
#   PERF_SILENT    set, the Flutter builds start no sound (the prototype has
#                  none on Android)
#   FLUTTER_ID / TWIN_ID / NSH_ID   the apps' identifiers
#   ADB            the adb to use (default: the Android SDK's)
set -uo pipefail

if [[ $# -ne 4 ]]; then
  echo "usage: perf/android.sh <flutter|twin|nsh> <serial> <start|play:VIEW> <log>" >&2
  exit 2
fi
kind="$1"; serial="$2"; scenario="$3"; log="$4"
seconds="${PERF_SECONDS:-15}"
score="${PERF_SCORE:-ode-to-joy}"
adb="${ADB:-${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb}"
on() { "$adb" -s "$serial" shell "$@" < /dev/null | tr -d '\r'; }

case "$kind" in
  nsh)
    id="${NSH_ID:-com.example.cymbrascorespike}"
    case "$scenario" in
      start) asked=start ;;
      play:*) asked="$score:${scenario#play:}" ;;
      *) echo "the prototype has no '$scenario'" >&2; exit 2 ;;
    esac
    switches=("cymbra_measure=$asked")
    [[ -n "${PERF_ALONE:-}" ]] && switches+=("cymbra_alone=1")
    [[ -n "${PERF_FLAT:-}" ]] && switches+=("cymbra_flat=1")
    [[ -n "${PERF_RINGS:-}" ]] && switches+=("cymbra_rings=1")
    [[ -n "${PERF_GPU:-}" ]] && switches+=("cymbra_gpu=1")
    [[ -n "${PERF_SHADER:-}" ]] && switches+=("cymbra_shader=$PERF_SHADER")
    [[ -n "${PERF_SURFACE:-}" ]] && switches+=("cymbra_surface=$PERF_SURFACE") ;;
  flutter | twin)
    id="${FLUTTER_ID:-com.example.cymbramusicperf}"
    [[ "$kind" == twin ]] && id="${TWIN_ID:-com.example.cymbramusictwin}"
    switches=("perf_script=$scenario" "perf_score=$score")
    [[ -n "${PERF_FLAT:-}" ]] && switches+=("perf_flat=1")
    [[ -n "${PERF_SILENT:-}" ]] && switches+=("perf_silent=1") ;;
  *) echo "flutter, twin or nsh, not '$kind'" >&2; exit 2 ;;
esac
switches+=("perf_seconds=$seconds")

# The switches of the run before are forgotten, then this run's are set.
for name in $(on getprop | sed -n 's/^\[\(debug\.perf\.[a-z_]*\)\].*/\1/p'); do
  on setprop "$name" "''"
done
for pair in "${switches[@]}"; do
  on setprop "debug.perf.${pair%%=*}" "${pair#*=}"
done

activity="$(on cmd package resolve-activity --brief "$id" | tail -1)"
on am force-stop "$id"
on logcat -c
shown="$(on am start -W -n "$activity" | sed -n 's/^TotalTime: //p')"

# The app's lines, until it says it is done (or that it failed, or too long).
for ((waited = 0; waited < seconds + 70; waited += 2)); do
  on logcat -d -v raw | grep -E '^PERF [0-9]+ ' > "$log"
  grep -qE '^PERF [0-9]+ (done|failed)' "$log" && break
  perl -e 'select(undef, undef, undef, 2)'
done
charged="$(on dumpsys meminfo "$id" | awk '/TOTAL PSS:/ { print $3; exit }')"
on am force-stop "$id"

# The lines, in milliseconds since the system started the process.
awk -v kind="$kind" '
  {
    if ($3 == "spawn") started = $2
    printf "%s +%8.1f ms  %s\n", kind, ($2 - started) / 1000, substr($0, index($0, $3))
  }' "$log"
echo "$kind outside: shown-ms=${shown:-unknown} charged-mb=$(awk -v kb="${charged:-0}" 'BEGIN { printf "%.0f", kb * 1024 / 1e6 }')" |
  tee -a "$log"
grep -qE '^PERF [0-9]+ done' "$log"
