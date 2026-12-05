#!/usr/bin/env bash
# One measured run on an iPhone or an iPad plugged into this Mac.
#
#   perf/device.sh <flutter|nsh> <device> <start|onboard|play:VIEW> <log>
#
# <device> is a name or an identifier `xcrun devicectl list devices` shows. The
# app is already installed on it (PERF.md says how) and the device is unlocked.
# Nothing can be read from outside an app there: each says what it used itself
# (`usage`, `idle`), and leaves once done (`PERF_EXIT`).
#
#   PERF_SECONDS   how long a playing run is counted for (default 15)
#   FLUTTER_ID     the Flutter build's identifier (default com.example.cymbramusicperf)
#   NSH_ID         the prototype's (default com.example.cymbrascorespike)
set -uo pipefail

if [[ $# -ne 4 ]]; then
  echo "usage: perf/device.sh <flutter|nsh> <device> <start|onboard|play:VIEW> <log>" >&2
  exit 2
fi
kind="$1"; device="$2"; scenario="$3"; log="$4"
seconds="${PERF_SECONDS:-15}"

case "$kind" in
  nsh)
    id="${NSH_ID:-com.example.cymbrascorespike}"
    case "$scenario" in
      start) asked=start ;;
      play:*) asked="ode-to-joy:${scenario#play:}" ;;
      *) echo "the prototype has no '$scenario'" >&2; exit 2 ;;
    esac
    env="{\"CYMBRA_MEASURE\":\"$asked\",\"PERF_SECONDS\":\"$seconds\",\"PERF_EXIT\":\"1\"}" ;;
  flutter)
    id="${FLUTTER_ID:-com.example.cymbramusicperf}"
    # Its pictures go to its own Documents folder; fetch them with
    # `xcrun devicectl device copy from --domain-type appDataContainer`.
    env="{\"PERF_SCRIPT\":\"$scenario\",\"PERF_SECONDS\":\"$seconds\",\"PERF_EXIT\":\"1\",\"PERF_SHOTS\":\"documents\"}" ;;
  *) echo "flutter or nsh, not '$kind'" >&2; exit 2 ;;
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
