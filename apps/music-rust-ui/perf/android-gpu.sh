#!/usr/bin/env bash
# One measured run on an Android device (`perf/android.sh`, same arguments and
# switches) with the graphics processor's load read while the piece plays:
#
#   perf/android-gpu.sh <flutter|twin|nsh> <serial> play:VIEW <log>
#
# Android tells an app nothing of the graphics processor, and nothing per app
# from outside either without root. Samsung's kernels say two things of the
# whole device that `adb shell` may read: how much of the time it is busy
# (`/sys/kernel/gpu/gpu_busy`) and the clock it runs at (`gpu_clock`) — it
# slows down when little is asked of it, so the first means little without the
# second. Both are read twice a second for twelve seconds, from the moment the
# app says it plays. Other makers keep these elsewhere (GPU_BUSY, GPU_CLOCK).
set -uo pipefail
if [[ $# -ne 4 ]]; then
  echo "usage: perf/android-gpu.sh <flutter|twin|nsh> <serial> play:VIEW <log>" >&2
  exit 2
fi
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
serial="$2"; log="$4"
adb="${ADB:-${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb}"
busy_file="${GPU_BUSY:-/sys/kernel/gpu/gpu_busy}"
clock_file="${GPU_CLOCK:-/sys/kernel/gpu/gpu_clock}"

"$here/android.sh" "$@" > "${log%.log}.out" 2>&1 &
run=$!
for ((i = 0; i < 120; i++)); do
  "$adb" -s "$serial" logcat -d -v raw 2> /dev/null | grep -qE '^PERF [0-9]+ playing' && break
  kill -0 "$run" 2> /dev/null || break
  perl -e 'select(undef, undef, undef, 0.5)'
done
load="$("$adb" -s "$serial" shell "i=0; while [ \$i -lt 24 ]; do cat $busy_file; cat $clock_file; sleep 0.5; i=\$((i+1)); done" < /dev/null |
  tr -d '\r %' | paste - - |
  awk '{ busy += $1; clock += $2; n++ } END { if (n) printf "gpu-busy%%=%.1f gpu-clock=%.0f samples=%d", busy / n, clock / n, n; else printf "gpu-busy%%=unknown" }')"
wait "$run"; status=$?
cat "${log%.log}.out"
echo "$1 graphics: $load"
exit "$status"
