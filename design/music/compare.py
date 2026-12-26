#!/usr/bin/env python3
"""Compare the repository copy of the Cymbra Music design with the design documents.

Usage: compare.py LISTING.json [LISTING.json ...]

Each LISTING.json is the file listing of one design document (the `list_files` answer: an object
with `slug`, `version` and `files`, each with `path` and `sha256`). Give one for each document of
`approved.json`: a document left out is an error. Exits 1 when an approved drawing differs
from the document, is missing on either side, or when the local copy was edited by hand. Drawings
of the document that are not approved yet are listed, and are not an error.
"""
import hashlib
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent


def compare(root, listings):
    approved = json.loads((root / "approved.json").read_text(encoding="utf-8"))
    names = {d["id"]: name for name, d in approved["documents"].items()}
    problems, online = [], {}
    for listing in listings:
        name = names.get(listing.get("slug"))
        if name is None:
            problems.append(f"unknown document: {listing.get('slug')}")
            continue
        online[name] = {f["path"]: f.get("sha256") for f in listing["files"] if not f.get("of_type")}
    problems += [f"no listing given for the document: {n}" for n in names.values() if n not in online]
    known = set()
    for d in approved["drawings"]:
        path, name = d["file"], d["document"]
        known.add((name, path))
        local = root / path
        if not local.is_file():
            problems.append(f"missing in the repository: {path}")
        elif hashlib.sha256(local.read_bytes()).hexdigest() != d["sha256"]:
            problems.append(f"edited by hand: {path}")
        if name not in online:
            continue
        if path not in online[name]:
            problems.append(f"no longer in the document: {path}")
        elif online[name][path] != d["sha256"]:
            problems.append(f"changed in the document since approval: {path}")
    files = {path for _, path in known}
    for f in sorted((root / "project").glob("*.dc.html")):
        if f"project/{f.name}" not in files:
            problems.append(f"in the repository but not approved: project/{f.name}")
    pending = sorted(
        p for n, fs in online.items() for p in fs if p.endswith(".dc.html") and (n, p) not in known
    )
    return problems, pending


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    listings = [json.loads(pathlib.Path(p).read_text(encoding="utf-8")) for p in sys.argv[1:]]
    problems, pending = compare(HERE, listings)
    for p in pending:
        print(f"not approved: {p}")
    for p in problems:
        print(f"ERROR {p}")
    print(f"{len(problems)} difference(s), {len(pending)} drawing(s) not approved")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
