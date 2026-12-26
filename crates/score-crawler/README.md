# score-crawler

A polite, resumable crawler that harvests **only freely-redistributable** music
scores from online libraries, converts them to compact compressed MusicXML
(`.mxl`), and writes them into a vetted corpus with a provenance manifest. Part
of the Cymbra monorepo; it reuses the shared `cymbra-musicxml-core` parser and
(once the backend `score` module lands) ingests into the same store the app
reads.

> ⚠️ **Legal notice — read this.** This tool *filters* on licence: it keeps a
> score only when the licence it detects is explicitly one of **CC0 / confirmed
> Public Domain / CC-BY (any version) / CC-BY-SA (any version)**, and it routes
> user-declared / unverified public-domain material to a separate
> `low_confidence/` tree. Automated licence detection is **best-effort and can be
> wrong** — a mislabelled source page, an ambiguous notice, or a bug can let
> through material that isn't actually free, or wrongly reject material that is.
> **The final responsibility for verifying that any redistributed score is
> lawfully reusable rests entirely with you.** Review the manifest and the
> `rejected.log` before publishing anything, and consult the original source for
> each work.

## How the licence gate works

For every candidate the licence is determined **before** any heavy download. The
raw signal (a Creative Commons deed URL, an SPDX id, a free-text label, or a
source status string) is normalised to a canonical code and evaluated:

- **Accepted → `safe/`**: CC0, Public Domain (authoritative), CC-BY-\*, CC-BY-SA-\*.
- **Low confidence → `low_confidence/`**: the same free licences but *self-declared*
  by an uploader without independent verification (e.g. musetrainer). Marked
  `unverified`; never mixed into the safe corpus.
- **Rejected → `rejected.log`**: non-commercial (NC), no-derivatives (ND), all
  rights reserved, unknown, ambiguous, or anything else. Never downloaded into
  the corpus.

## Install

### Toolchain

- Rust (stable, edition 2024 — see `rust-toolchain.toml` at the repo root).
- `git` on `PATH` (used to clone the git-based sources).

Build:

```bash
cargo build -p score-crawler --release
```

### Optional external converters

Some sources ship formats other than MusicXML. Conversion shells out to these
binaries; install the ones you need (missing binaries make the affected items
degrade gracefully — they are recorded, never crash the crawl):

- **MuseScore CLI** (`mscore`) — MuseScore `.mscx`/`.mscz` → `.mxl` (OpenScore).
- **Verovio** — MEI → MusicXML.
- **python-ly** (`ly`) — LilyPond `.ly` → MusicXML (imperfect; on failure the
  original is kept and the item is flagged `failed_kept_source`).

MIDI is never treated as a score source.

**Run converters in Docker instead of installing them.** Set `converters.backend:
docker` in `config.yaml` (or `CYMBRA_SCORE_CONVERTER_BACKEND=docker`) and point
`musescore_image` / `verovio_image` / `lilypond_image` (or the
`CYMBRA_SCORE_MUSESCORE_IMAGE` / `…_VEROVIO_IMAGE` / `…_LILYPOND_IMAGE` env vars)
at images that carry the tool on `PATH`. Each conversion runs as `docker run
--rm -v <tmp>:/work <image> <tool> …` — nothing heavy is installed on the host.
(Requires Docker; on macOS the temp dir must be under a Docker-Desktop-shared
path, which `$TMPDIR` is by default.)

### MuseScore (for `openscore`)

OpenScore's CC0 corpus is MuseScore `.mscx`, which only MuseScore can convert.
A ready headless MuseScore 4 image is built from
[`musescore.Dockerfile`](musescore.Dockerfile) (Ubuntu 24.04 + the official
AppImage, extracted; a `mscore` shim runs the offscreen batch-job mode that
converts and exits cleanly — plain `QT_QPA_PLATFORM=offscreen` is ignored by
4.7 and `xvfb` hangs). Build it once:

```bash
docker build -f crates/score-crawler/musescore.Dockerfile -t cymbra/musescore \
    crates/score-crawler
```

Then run the crawler with the docker converter backend (the default
`musescore_image` is already `cymbra/musescore`):

```bash
CYMBRA_SCORE_CONVERTER_BACKEND=docker \
  score-crawler --sources openscore --limit 10
```

`.mscz` is the same score zipped; when a song ships both `.mscx` and `.mscz`
(as OpenScore does) the `.mscz` is skipped so MuseScore runs once per song.

## Usage

```bash
# Test run: two sources, 50 items each
score-crawler --sources openscore,mutopia --limit 50

# Everything the crawler knows about
score-crawler --all

# Resume an interrupted crawl (skips already-completed items)
score-crawler --resume

# Verbose (DEBUG) logging
score-crawler --sources mutopia --verbose
```

Configuration is `config.yaml` (see the example in this crate): enabled sources,
per-source quotas, the converter backend, and the output store. The store is a
local folder in dev; set the `CYMBRA_SCORE_S3_*` environment variables to target
S3/MinIO in prod (that path lands with the backend `score` module).

## Sources

Viable, wired sources:

| source | access | format | licence |
|--------|--------|--------|---------|
| `openscore` | git clone (OpenScore Lieder) | `.mscx` → needs MuseScore | CC0 |
| `mutopia` | git clone (MutopiaProject) | `.ly` → python-ly | per-file PD / CC-BY(-SA) |
| `musetrainer` | git clone | MusicXML | self-declared PD → `low_confidence/` |
| `eduardomourar` | git clone | MusicXML | repo LICENSE |
| `pdmx` | Zenodo dataset (record 15571083) | `.mxl` | `no_license_conflict` subset, per-record licence |

### Excluded sources

These were evaluated during bring-up and **dropped** — their adapters, and the
web-crawl/HTTP-politeness layer that only they used (`http`, `robots`,
`politeness`, `sources::web*`), were removed rather than shipped broken. The
list and reasons also live in code (`sources::EXCLUDED_SOURCES`); restore from
git history if a source ever becomes viable.

| source | why excluded |
|--------|--------------|
| `cpdl` (ChoralWiki) | automated access returns **HTTP 403**; scores are mostly PDF/MuseScore, MusicXML is rare. |
| `imslp` | scores are behind a paywall/wait and are PDF scans; almost no MusicXML. |
| `gutenberg` | the "sheet music" holdings are text ebooks (GUTINDEX); no MusicXML is served. |
| `hymnary` | scores are gated, paid "FlexScores"; no free bulk MusicXML and no work index to crawl. |
| `neuma` (`neuma.huma-num.fr`) | the site no longer exists. |
| Josquin Research Project | the site could not be located. |

### Fan-out: one container per source

`docker-compose.yml` runs one crawler container per source in parallel, each
writing to its own `output/<source>/` tree:

```bash
# unbounded — crawl everything each source offers:
docker compose -f crates/score-crawler/docker-compose.yml up --build
# cap each source to N items (applied per source):
LIMIT=5 docker compose -f crates/score-crawler/docker-compose.yml up --build
```

`LIMIT` is optional: set → `--limit N` per source; unset → no limit.

The `openscore` service converts `.mscx` by spawning a `cymbra/musescore`
sibling container, so it (only) needs the MuseScore image built (above), the
docker socket (already mounted in the compose file), and a converter temp dir
shared at the same path in and out of the container — override its host location
with `SC_CONVTMP` (default `/tmp/cymbra-conv`). The other sources need none of
this.

## Output

```
output/
  safe/            <shard>/<uuid>.mxl   # high-confidence corpus, keyed by UUID v7
  low_confidence/  <shard>/<uuid>.mxl   # unverified PD, to review
  manifest.csv                          # one row per retained file
  manifest.json                         # same, structured
  rejected.log                          # excluded items + reason
```

The object key is the score's stable **UUID v7** (also its `catalog_scores` PK),
sharded by the UUID's last two hex chars — not derived from title/author, so an
object never needs re-keying when metadata changes and leaks no metadata.

Each manifest row carries exactly the fields needed to re-publish a score
lawfully — title, composer, arranger, source, source URL, normalised licence
code, licence URL, confidence, sha256, origin format, conversion status — plus
search metadata (key, time signature, measure count, …) and a
provenance-tracked difficulty (`level` + `level_source`, where a source-declared
grade wins over the non-authoritative heuristic estimate).

## Deduplication

Two layers, so the same score is never stored twice — within a site or across
sites:

- **Exact content** — SHA-256 of the canonical decoded MusicXML (not the `.mxl`
  bytes, so framing never defeats it). Enforced in-run, in the resumable state
  cache, and in the catalog (`sha256 UNIQUE` + `ON CONFLICT DO NOTHING`).
- **Musical fingerprint** — a hash of the *notes themselves* (onset, staff,
  pitch or drum played, duration on a divisions-independent grid), so the **same piece
  re-encoded** by a different editor, or found on another site, is caught even
  though its bytes differ. It ignores lyrics/dynamics, so two scores differing
  only in words (hymn verses over one tune) collapse to one — usually what you
  want for a playable-notes corpus; disable it if not. Transpositions are kept
  distinct (different playable notes).

At ingest, an entry already present by either key is skipped.

When what the fingerprint hashes changes, stored values must follow:
`backfill-fingerprints` recomputes them from the stored scores (percussion rows
by default, `--all-instruments` for every row; dry run unless `--apply`).
