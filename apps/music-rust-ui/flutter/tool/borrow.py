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
"""Which of the Flutter app's files the twin borrows.

    tool/borrow.py <app lib> <own lib> [--why]

Starts from the twin's own `main.dart` and follows every import. A file the
twin has under `own/lib` is the twin's — it stands in for the app's file of the
same path, and what the app's file imported is not followed. Any other file is
the app's, borrowed as it is. Prints the borrowed paths, relative to the app's
`lib`; with `--why`, what each package outside Flutter is needed by.
"""
import os
import re
import sys

IMPORT = re.compile(r"^\s*(?:import|export|part)\s+'([^']+)'", re.M)


def main() -> int:
    app, own = sys.argv[1], sys.argv[2]
    why = "--why" in sys.argv[3:]
    seen: dict[str, bool] = {}
    packages: dict[str, set[str]] = {}
    missing: list[str] = []
    stack = ["main.dart"]
    while stack:
        path = stack.pop()
        if path in seen:
            continue
        mine = os.path.exists(os.path.join(own, path))
        source = os.path.join(own if mine else app, path)
        if not os.path.exists(source):
            missing.append(path)
            continue
        seen[path] = mine
        with open(source, encoding="utf-8") as file:
            text = file.read()
        for uri in IMPORT.findall(text):
            if uri.startswith("package:music/"):
                stack.append(os.path.normpath(uri[len("package:music/"):]))
            elif uri.startswith(("package:", "dart:")):
                packages.setdefault(uri.split("/")[0], set()).add(path)
            else:
                stack.append(os.path.normpath(os.path.join(os.path.dirname(path), uri)))
    if missing:
        print("not found in either: " + ", ".join(sorted(missing)), file=sys.stderr)
        return 1
    if why:
        for package in sorted(packages):
            if package.startswith("package:"):
                print(package, "<-", " ".join(sorted(packages[package])[:6]))
        return 0
    for path in sorted(seen):
        if not seen[path]:
            print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
