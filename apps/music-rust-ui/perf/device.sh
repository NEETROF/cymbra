#!/usr/bin/env bash
# One measured run on an iPhone or an iPad plugged into this Mac.
#
#   perf/device.sh <flutter|twin|nsh> <device> <start|onboard|play:VIEW> <log>
#
# <device> is a name or an identifier `xcrun devicectl list devices` shows. The
# app is already installed on it (PERF.md says how) and the device is unlocked.
# Nothing can be read from outside an app there: each says what it used itself
# (`usage`, `idle`), and leaves once done (`PERF_EXIT`).
#
#   PERF_SECONDS   how long a playing run is counted for (default 15)
#   PERF_SCORE     the bundled score a playing run opens, by its id (default
#                  ode-to-joy; arabesque-l-66-no-1-in-e-major is the dense one)
#   FLUTTER_ID     the Flutter build's identifier (default com.example.cymbramusicperf)
#   TWIN_ID        the twin's (default com.example.cymbramusictwin)
#   NSH_ID         the prototype's (default com.example.cymbrascorespike)
#   PERF_ALONE     set, the prototype runs without its three trial sections
#   PERF_FLAT      set, no halo is drawn, by any of the three
#   PERF_RINGS     set, the prototype draws its halos as stacked outlines, no blur
#   PERF_GPU       set, the prototype's cascade is drawn by the graphics processor
#   PERF_SHADER    set, the prototype's cascade is drawn by a shader view; a
#                  number above 1 makes the view that many times smaller than
#                  its picture, shown enlarged
set -uo pipefail

if [[ $# -ne 4 ]]; then
  echo "usage: perf/device.sh <flutter|twin|nsh> <device> <start|onboard|play:VIEW> <log>" >&2
  exit 2
fi
kind="$1"; device="$2"; scenario="$3"; log="$4"
seconds="${PERF_SECONDS:-15}"
score="${PERF_SCORE:-ode-to-joy}"

case "$kind" in
  nsh)
    id="${NSH_ID:-com.example.cymbrascorespike}"
    case "$scenario" in
      start) asked=start ;;
      play:*) asked="$score:${scenario#play:}" ;;
      *) echo "the prototype has no '$scenario'" >&2; exit 2 ;;
    esac
    alone=""; [[ -n "${PERF_ALONE:-}" ]] && alone=",\"CYMBRA_ALONE\":\"1\""
    [[ -n "${PERF_FLAT:-}" ]] && alone="$alone,\"CYMBRA_FLAT\":\"1\""
    [[ -n "${PERF_RINGS:-}" ]] && alone="$alone,\"CYMBRA_RINGS\":\"1\""
    [[ -n "${PERF_GPU:-}" ]] && alone="$alone,\"CYMBRA_GPU\":\"1\""
    [[ -n "${PERF_SHADER:-}" ]] && alone="$alone,\"CYMBRA_SHADER\":\"$PERF_SHADER\""
    env="{\"CYMBRA_MEASURE\":\"$asked\",\"PERF_SECONDS\":\"$seconds\",\"PERF_EXIT\":\"1\"$alone}" ;;
  flutter | twin)
    id="${FLUTTER_ID:-com.example.cymbramusicperf}"
    [[ "$kind" == twin ]] && id="${TWIN_ID:-com.example.cymbramusictwin}"
    # Its pictures go to its own Documents folder; fetch them with
    # `xcrun devicectl device copy from --domain-type appDataContainer`.
    flat=""; [[ -n "${PERF_FLAT:-}" ]] && flat=",\"PERF_FLAT\":\"1\""
    env="{\"PERF_SCRIPT\":\"$scenario\",\"PERF_SCORE\":\"$score\",\"PERF_SECONDS\":\"$seconds\",\"PERF_EXIT\":\"1\",\"PERF_SHOTS\":\"documents\"$flat}" ;;
  *) echo "flutter, twin or nsh, not '$kind'" >&2; exit 2 ;;
esac

# The script finds the Flutter app's screens by their English wording. `--`
# keeps devicectl from reading the app's arguments as its own.
xcrun devicectl device process launch --device "$device" --console --terminate-existing \
  --environment-variables "$env" -- "$id" -AppleLanguages '(en)' -AppleLocale en_US \
  > "$log" 2>&1

# The lines, in milliseconds since the system started the process.
tr -d '\r' < "$log" | awk -v kind="$kind" '
  /^PERF / {
    if ($3 == "spawn") started = $2
    printf "%s +%8.1f ms  %s\n", kind, ($2 - started) / 1000, substr($0, index($0, $3))
  }'
grep -q ' done' "$log"
