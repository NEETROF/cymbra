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

"""Draw the figures of PERF.md as bar charts.

    perf/charts.py perf/figures.json docs

Reads the figures (one JSON file, written by hand from the runs) and writes one
SVG per chart. Nothing but the standard library: the charts are a few rectangles
and some text.
"""

import json
import sys
from pathlib import Path
from xml.sax.saxutils import escape

FONT = "-apple-system, 'Segoe UI', Helvetica, Arial, sans-serif"
INK, SOFT, RULE, PAPER = "#1b2333", "#5b6577", "#dfe3ea", "#ffffff"
WIDTH, LEFT, RIGHT, TOP, BAR, GAP, GROUP_GAP = 760, 150, 70, 96, 18, 4, 18


def nice(top):
    """The first round number at or above `top`, and the step between rules."""
    for step in (1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000):
        if top / step <= 6:
            ticks = int(-(-top // step))
            return ticks * step, step
    return top, top / 5


def chart(spec, series):
    """One horizontal grouped bar chart, as SVG text."""
    names = [name for name in spec["series"]]
    groups = spec["groups"]
    rows = sum(len([n for n in names if group["values"].get(n) is not None]) for group in groups)
    # Where each legend entry goes: on a new line when the row is full.
    legend, x, line = [], 20, 0
    for name in names:
        wide = 16 + 7 * len(series[name]["label"])
        if x > 20 and x + wide > WIDTH - 20:
            x, line = 20, line + 1
        legend.append((name, x, line))
        x += wide + 22
    start = TOP + 18 * line
    height = start + rows * (BAR + GAP) + len(groups) * GROUP_GAP + 44
    top, step = nice(max(v for g in groups for v in g["values"].values() if v is not None) * 1.08)
    plot = WIDTH - LEFT - RIGHT
    scale = plot / top

    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {WIDTH} {height}" '
        f'width="{WIDTH}" height="{height}" font-family="{FONT}">',
        f'<rect width="{WIDTH}" height="{height}" fill="{PAPER}"/>',
        f'<text x="20" y="30" font-size="17" font-weight="600" fill="{INK}">{escape(spec["title"])}</text>',
        f'<text x="20" y="50" font-size="12.5" fill="{SOFT}">{escape(spec["subtitle"])}</text>',
    ]
    # The legend, under the subtitle.
    for name, x, line in legend:
        label, y = series[name]["label"], 64 + 18 * line
        out.append(f'<rect x="{x}" y="{y}" width="11" height="11" rx="2" fill="{series[name]["colour"]}"/>')
        out.append(f'<text x="{x + 16}" y="{y + 10}" font-size="12" fill="{INK}">{escape(label)}</text>')
    # The rules.
    bottom = height - 40
    value = 0
    while value <= top + 1e-9:
        gx = LEFT + value * scale
        out.append(f'<line x1="{gx:.1f}" y1="{start - 6}" x2="{gx:.1f}" y2="{bottom}" stroke="{RULE}"/>')
        out.append(
            f'<text x="{gx:.1f}" y="{bottom + 16}" font-size="11" fill="{SOFT}" '
            f'text-anchor="middle">{value:g}</text>'
        )
        value += step
    out.append(
        f'<text x="{LEFT + plot / 2:.1f}" y="{height - 8}" font-size="11.5" fill="{SOFT}" '
        f'text-anchor="middle">{escape(spec["unit"])}</text>'
    )
    # The bars.
    y = start
    for group in groups:
        shown = [n for n in names if group["values"].get(n) is not None]
        middle = y + len(shown) * (BAR + GAP) / 2
        for offset, line in enumerate(group["label"].split("\n")):
            dy = (offset - (group["label"].count("\n")) / 2) * 15 + 4
            out.append(
                f'<text x="{LEFT - 12}" y="{middle + dy:.1f}" font-size="12.5" fill="{INK}" '
                f'text-anchor="end">{escape(line)}</text>'
            )
        for name in shown:
            value = group["values"][name]
            width = max(value * scale, 1)
            out.append(
                f'<rect x="{LEFT}" y="{y}" width="{width:.1f}" height="{BAR}" rx="2" '
                f'fill="{series[name]["colour"]}"/>'
            )
            out.append(
                f'<text x="{LEFT + width + 6:.1f}" y="{y + BAR - 5}" font-size="11.5" '
                f'fill="{INK}">{value:g}</text>'
            )
            y += BAR + GAP
        y += GROUP_GAP
    out.append("</svg>")
    return "\n".join(out) + "\n"


def main(figures, target):
    data = json.loads(Path(figures).read_text())
    Path(target).mkdir(parents=True, exist_ok=True)
    for spec in data["charts"]:
        path = Path(target) / f'{spec["file"]}.svg'
        path.write_text(chart(spec, data["series"]))
        print(path)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
