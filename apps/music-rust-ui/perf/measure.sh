#!/usr/bin/env bash
# One run of one app for PERF.md, on this Mac, from outside the process.
#
#   perf/measure.sh <flutter|twin|nsh> <app bundle> <start|onboard|play:VIEW> <log>
#
# `twin` is the Flutter app cut down to the prototype's scope (`flutter/`); it
# takes the same script names as the whole app. With `PERF_ALONE` set, the
# prototype runs without its three trial sections (`CYMBRA_ALONE`), which the
# twin does not have. `PERF_SCORE` names the bundled score a playing run opens,
# by its id (default `ode-to-joy`; `arabesque-l-66-no-1-in-e-major` is the
# dense one).
#
# Opens the app as the Finder would (`open`), which also brings its window to
# the front — a window behind another one costs less to draw. Waits for what it says on standard error (lines `PERF
# <microseconds> <what>`, from `perf/flutter_perf_main.dart` and
# `nsh/src/measure.rs`), and samples its processor time and memory with `ps`
# and `top`, the same way for both. Prints one line of results, and stops the
# app.
set -uo pipefail
app="$1" bundle="$2" scenario="$3" log="$4"
seconds="${PERF_SECONDS:-15}"
score="${PERF_SCORE:-ode-to-joy}"
: > "$log"

case "$app" in
  flutter | twin)
    env=(PERF_SCRIPT="$scenario" PERF_SCORE="$score" PERF_SECONDS="$seconds") args=()
    [[ -n "${PERF_FLAT:-}" ]] && env+=(PERF_FLAT=1) ;;
  nsh)
    measure="start"; [[ "$scenario" == play:* ]] && measure="$score:${scenario#play:}"
    env=(CYMBRA_MEASURE="$measure" CYMBRA_WINDOW="${PERF_WINDOW:-800x600}" PERF_SECONDS="$seconds") args=(app)
    [[ -n "${PERF_ALONE:-}" ]] && env+=(CYMBRA_ALONE=1)
    [[ -n "${PERF_FLAT:-}" ]] && env+=(CYMBRA_FLAT=1)
    [[ -n "${PERF_RINGS:-}" ]] && env+=(CYMBRA_RINGS=1)
    [[ -n "${PERF_GPU:-}" ]] && env+=(CYMBRA_GPU=1)
    [[ -n "${PERF_SHADER:-}" ]] && env+=(CYMBRA_SHADER="$PERF_SHADER") ;;
  *) echo "unknown app $app" >&2; exit 2 ;;
esac

[[ -n "${PERF_SHOTS:-}" ]] && env+=(PERF_SHOTS="$PERF_SHOTS")
opened=()
for pair in "${env[@]}"; do opened+=(--env "$pair"); done
# The moment the app is asked for, then the app, opened afresh.
spawn=$(perl -MTime::HiRes=time -e 'printf "%d", time() * 1e6')
open -n -a "$bundle" --stderr "$log" "${opened[@]}" ${args[@]+--args "${args[@]}"}
pid=""
for ((i = 0; i < 100 && ${#pid} == 0; i++)); do
  pid=$(pgrep -n -f "^$bundle/Contents/MacOS/" || true)
  [[ -n "$pid" ]] || perl -e 'select(undef, undef, undef, 0.05)'
done
[[ -n "$pid" ]] || { echo "$app $scenario: the app did not start"; exit 1; }
trap 'kill "$pid" 2>/dev/null' EXIT

said() { grep -m1 "^PERF [0-9]* $1" "$log" | cut -d' ' -f2; }
await() { # await <what> <tenths of a second>
  for ((i = 0; i < $2; i++)); do
    grep -q "^PERF [0-9]* $1" "$log" && return 0
    grep -q "^PERF [0-9]* failed" "$log" && { echo "$app $scenario: $(grep failed "$log")"; exit 1; }
    kill -0 "$pid" 2>/dev/null || { echo "$app $scenario: the app left"; exit 1; }
    perl -e 'select(undef, undef, undef, 0.1)'
  done
  echo "$app $scenario: never said $1"; exit 1
}
ms() { echo "scale=1; ($1 - $2) / 1000" | bc; }
cpu() { ps -o cputime= -p "$pid" | awk -F: '{ s = 0; for (i = 1; i <= NF; i++) s = s * 60 + $i; print s }'; }
# What the graphics processor spent on a process's commands since `$2`
# nanoseconds of it, as a share of the window (`perf/gpu-time.sh`).
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
server=$(pgrep -x WindowServer | head -1)
gpu() { echo "scale=1; ($("$here/gpu-time.sh" "$1") - $2) / ($seconds * 10000000)" | bc; }
# The second of two samples is the one `top` has a span to compute over.
sample() { top -l 2 -s "$1" -pid "$pid" -stats cpu,mem,power,threads | tail -1; }

case "$scenario" in
  start)
    await "screen " 300
    echo -n "$app start: main=$(ms "$(said main)" "$spawn")ms first-frame=$(ms "$(said first-frame)" "$spawn")ms"
    echo -n " screen=$(grep -m1 "^PERF [0-9]* screen " "$log" | cut -d' ' -f4)@$(ms "$(said "screen ")" "$spawn")ms"
    if [[ "${PERF_IDLE:-1}" == 0 ]]; then echo; exit 0; fi
    # Left alone on its first screen, once whatever start-up does is over.
    perl -e 'select(undef, undef, undef, 8)'
    echo " idle[cpu% mem power threads]=$(sample 5 | xargs)"
    ;;
  onboard)
    await onboarded 600
    echo "$app onboarded"
    perl -e 'select(undef, undef, undef, 3)'
    ;;
  play:*)
    await "playing " 600
    before=$(cpu)
    own=$("$here/gpu-time.sh" "$pid"); shared=$("$here/gpu-time.sh" "$server")
    line=$(sample "$seconds" | xargs)
    await "played " 100
    after=$(cpu)
    # The graphics processor: the app's own commands, and WindowServer's, which
    # puts every window on screen — the app's, and whatever else is open.
    drawn="$(gpu "$pid" "$own") $(gpu "$server" "$shared")"
    await "frames " 100
    echo "$app $scenario: cpu-seconds=$(echo "$after - $before" | bc) over ${seconds}s top[cpu% mem power threads]=$line gpu[app% windowserver%]=$drawn $(grep -m1 "^PERF [0-9]* frames" "$log" | cut -d' ' -f3-)"
    ;;
esac
