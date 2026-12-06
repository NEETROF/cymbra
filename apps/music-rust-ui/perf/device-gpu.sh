#!/usr/bin/env bash
# The graphics processor's load while one app plays on an iPhone or an iPad,
# per process: the app's own commands, and the system's, which puts its views
# on screen (`backboardd`).
#
#   perf/device-gpu.sh <flutter|twin|nsh> <device> play:VIEW <log>
#
# An app cannot read that of itself (`task_info`'s count of it stays at zero),
# so it is read from outside with Xcode's tracer: the run of `perf/device.sh`,
# made longer, and ten seconds of a Metal System Trace recorded once the app
# says it plays. `perf/gpu-intervals.py` adds up the intervals the trace has of
# each process on the graphics processor. Takes the switches of
# `perf/device.sh`; the device is unlocked and plugged in, Xcode installed.
set -uo pipefail
if [[ $# -ne 4 ]]; then
  echo "usage: perf/device-gpu.sh <flutter|twin|nsh> <device> play:VIEW <log>" >&2
  exit 2
fi
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
kind="$1"; device="$2"; scenario="$3"; log="$4"
trace="${log%.log}.trace"; table="${log%.log}.xml"
rm -rf "$trace" "$table"; : > "$log"

PERF_SECONDS="${PERF_SECONDS:-30}" "$here/device.sh" "$kind" "$device" "$scenario" "$log" > "${log%.log}.out" 2>&1 &
run=$!
for ((i = 0; i < 240; i++)); do
  grep -q '^PERF [0-9]* playing' "$log" 2>/dev/null && break
  kill -0 "$run" 2>/dev/null || break
  perl -e 'select(undef, undef, undef, 0.25)'
done
xcrun xctrace record --template 'Metal System Trace' --device "$device" --all-processes \
  --time-limit 10s --no-prompt --output "$trace" > "${log%.log}.xctrace" 2>&1
wait "$run"
grep -E ' (frames|drawn|usage|failed) ' "${log%.log}.out"
xcrun xctrace export --input "$trace" \
  --xpath '/trace-toc/run[@number="1"]/data/table[@schema="metal-gpu-intervals"]' \
  --output "$table" > /dev/null 2>&1 || { echo "$kind $scenario: the trace has no table of the graphics processor"; exit 1; }
echo "$kind $scenario: gpu $(python3 "$here/gpu-intervals.py" "$table")"
rm -rf "$trace" "$table"
