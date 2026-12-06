#!/usr/bin/env bash
# The time this Mac's graphics processor has spent so far on one process's
# commands, in nanoseconds: perf/gpu-time.sh <pid>
#
# The graphics driver keeps the count itself, per client (`accumulatedGPUTime`
# in the I/O registry, what Activity Monitor's GPU column is made of); a process
# may have several clients, which are summed. No privilege is needed to read it.
# What the system spends putting a process's views on screen is not in it: that
# is WindowServer's own count.
set -euo pipefail
ioreg -r -w 0 -c IOAccelerator -l 2>/dev/null | awk -v pid="${1:?a process id}" '
  # A client lists its usage, then says whose it is.
  /"AppUsage" = / {
    last = 0; line = $0
    while (match(line, /"accumulatedGPUTime"=[0-9]+/)) {
      last += substr(line, RSTART + 21, RLENGTH - 21)
      line = substr(line, RSTART + RLENGTH)
    }
  }
  /"IOUserClientCreator" = "pid / {
    if ($0 ~ ("\"pid " pid ",")) total += last
    last = 0
  }
  END { printf "%.0f\n", total }'
