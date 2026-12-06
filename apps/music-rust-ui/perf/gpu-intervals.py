#!/usr/bin/env python3
# Copyright 2026 NEETROF
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""What each process had of the graphics processor in a Metal System Trace.

    perf/gpu-intervals.py <metal-gpu-intervals table, exported as XML>

The table has one row per stretch of work the graphics processor did, with the
process whose commands they were. Prints, on one line, how much of the recorded
time the processor was busy at all, and each process's share of that time (the
shares can add up to more than the busy time: it works on several things at
once).
"""

import sys
import xml.etree.ElementTree as ET
from collections import defaultdict

# The cells whose text is in their `fmt`; the others carry it as their content.
FORMATTED = ("process", "gpu-state")


def rows(path):
    """Each row's start, duration (nanoseconds), state and process name.

    The export writes a value once and refers to it afterwards (`id`, `ref`).
    """
    seen = {}

    def value(cell):
        ref = cell.get("ref")
        if ref is not None:
            return seen.get(ref, "")
        text = cell.get("fmt") if cell.tag in FORMATTED else (cell.text or "")
        if cell.get("id") is not None:
            seen[cell.get("id")] = text
        return text

    for _, element in ET.iterparse(path, events=("end",)):
        if element.tag != "row":
            if element.get("id") is not None and element.get("id") not in seen:
                value(element)
            continue
        cells = list(element)
        state = next((value(c) for c in cells if c.tag == "gpu-state"), None)
        process = next((value(c) for c in cells if c.tag == "process"), None)
        yield int(value(cells[0])), int(value(cells[1])), state, process
        element.clear()


def main(path):
    per, spans = defaultdict(int), []
    first, last = None, 0
    for start, duration, state, process in rows(path):
        first = start if first is None else min(first, start)
        last = max(last, start + duration)
        if state != "Active":
            continue
        per[(process or "?").split(" (")[0]] += duration
        spans.append((start, start + duration))
    if first is None or last == first:
        sys.exit("no interval in the table")
    span = last - first
    busy, edge = 0, 0
    for begins, ends in sorted(spans):
        begins = max(begins, edge)
        if ends > begins:
            busy += ends - begins
            edge = ends
    shares = " ".join(
        f"{name}={100 * time / span:.1f}%"
        for name, time in sorted(per.items(), key=lambda item: -item[1])
        if time / span >= 0.001
    )
    print(f"busy={100 * busy / span:.1f}% over={span / 1e9:.1f}s {shares}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
