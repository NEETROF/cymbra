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
"""Puts the measuring script's no-halo switch in the app's painters.

    flat.py <lib directory>

The Flutter player blurs three things: each falling note's halo, the glow under
a lit key and the one behind an emphasised note on the staff. Each becomes
`if (!perfFlat)`, `perfFlat` being `lib/perf_flat.dart`'s, which the measuring
script sets from `PERF_FLAT`. Unset, the painters draw what they always drew.

Works on a copy (the twin's `lib`), or on the app's own `lib` for the time of a
build, to be undone afterwards. Running it twice changes nothing more. It stops
if a painter no longer reads as expected: the app has moved on, and so must
this.
"""
import pathlib
import sys

IMPORT = "import 'package:music/perf_flat.dart';\n"

# One painter: the text of its halo, and the same with the switch around it.
HALOS = {
    "painters/synthesia_painter.dart": (
        """      canvas.drawRRect(
        rrect,
        Paint()
          ..color = b.base.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
""",
        """      if (!perfFlat) {
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = b.base.withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }
""",
    ),
    "painters/piano_keyboard_painter.dart": (
        "    if (highlighted) {\n      canvas.drawRRect(\n        rrect,\n        Paint()\n          ..color = fill\n          ..maskFilter",
        "    if (highlighted && !perfFlat) {\n      canvas.drawRRect(\n        rrect,\n        Paint()\n          ..color = fill\n          ..maskFilter",
    ),
    "painters/staff_painter.dart": (
        "    if (emphasized) {\n      canvas.drawCircle(\n        center,\n        lineGap * 1.1,",
        "    if (emphasized && !perfFlat) {\n      canvas.drawCircle(\n        center,\n        lineGap * 1.1,",
    ),
}


def main() -> None:
    lib = pathlib.Path(sys.argv[1])
    for name, (halo, switched) in HALOS.items():
        path = lib / name
        text = path.read_text()
        if IMPORT in text:
            continue
        if text.count(halo) != 1:
            sys.exit(f"{path}: the halo is not where flat.py expects it")
        text = text.replace(halo, switched)
        # After the last import the file already has.
        at = text.rindex("\nimport '") + 1
        at = text.index("\n", at) + 1
        path.write_text(text[:at] + IMPORT + text[at:])
        print(f"switch put in {name}")


if __name__ == "__main__":
    main()
