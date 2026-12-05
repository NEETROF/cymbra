# Proposal

## Why

Cymbra Music's notation is drawn twice today — once in Dart for the app
(`apps/music/lib/painters/`, ~3,200 lines across the two score painters) and once in
TypeScript for the back office (`apps/back-office/src/lib/notation/painter.ts`) — on
top of a Rust engine that already owns parsing and system layout
(`cymbra-musicxml-core`). If a Rust GUI framework can draw a score, the notation could
live in one language next to its engine, with no FFI bridge and no codegen.

Two candidates are worth a look, and they are opposite bets:

- [**Native Shell (nsh)**](https://nsh.dev) — Longbridge, Apache-2.0, v0.8.1. Drives
  each platform's **own views** (AppKit, UIKit, Android views…) and offers a Canvas
  2D-style drawing API from Rust. It announces iOS and Android, which a Flutter
  replacement needs. It is young.
- [**GPUI**](https://www.gpui.rs) — Zed Industries. Draws **everything itself on the
  GPU**, the same model as Flutter, and is proven daily by the Zed editor. Its pages
  name macOS, Windows and Linux only — no mobile — so it cannot replace Flutter on
  its own, but it is the reference for what GPU-drawn Rust UI feels like on desktop.

That is a hypothesis, not a plan. This change tests the cheapest falsifiable piece of
it: **draw one of our test scores with each framework on macOS, from the same
drawing instructions**, and write down what was learned. Whether either could replace
Flutter is a later, separate decision; this spike only produces the first evidence.

## What Changes

- **A new, isolated prototype directory**, `apps/music-rust-ui`, holding three Rust
  crates:
  - **`paint`** — framework-free. Turns a score into a flat list of drawing
    operations (lines, glyphs at a position, beam polygons). This is where the
    engraving rules live, it is what gets tested, and it survives whichever
    framework is rejected.
  - **`nsh`** — a thin Native Shell app that replays that list on an nsh canvas.
  - **`gpui`** — a thin GPUI app that replays the **same** list on a GPUI canvas.
- Both apps open a window and draw *Ode to Joy*
  (`apps/music/assets/scores/beginner/ode_to_joy.musicxml`, one part, grand staff,
  16 measures) from the shared engine: staves, brace, clefs, key and time signatures,
  barlines, note heads, stems, flags, beams, accidentals, dots, rests and ledger
  lines, with the Bravura glyphs the app already uses.
- **A comparative evaluation note**, `apps/music-rust-ui/EVALUATION.md`: the same
  measured observations for each framework, side by side (did SMuFL glyphs render,
  how much shell code each needed, build time, binary size, start-up time, scrolling
  and resize behaviour, what the docs got wrong or left out), and a verdict on the
  one question this spike asks: *is a second, larger spike worth doing, and on
  which framework?*
- **One CI workflow**, `music-rust-ui-check`, so the new directory is watched as
  `ci-units` requires.
- **Nothing shipped changes.** No change to `apps/music`, to the back office, to the
  root Cargo workspace or its `Cargo.lock`, to any `.proto`, or to any release.

Out of scope, on purpose: playback and the moving cursor, MIDI and audio, the
falling-notes view, percussion notation, ties/slurs/dynamics/lyrics/tuplets (the back
office preview does not draw them either), iOS/Android/Windows/Linux/web targets,
nsh's own GPUI backend (marked as pending verification in its docs),
accessibility, localisation, sign-in, and any third framework.

## Capabilities

### New Capabilities

None. The change sets `skip_specs: true`: a spike adds no behaviour a user or a
downstream system relies on, and a `music-*` capability describing a prototype would
be archived into `openspec/specs/` as if it were a product commitment. If the verdict
is "go", the follow-up change declares the real capabilities.

### Modified Capabilities

None. `score-notation`, `web-notation-render` and `shared-musicxml-crate` are
consumed as they are; no requirement of theirs changes.

## Impact

**Products**

- **Music** — *consumes* `cymbra-musicxml-core` (`decode_and_parse`,
  `layout_systems`), the Bravura font and one bundled test score, all unchanged.
  *New*: the prototypes under `apps/music-rust-ui`. The shipping Flutter app is not
  touched and does not depend on them.
- **Back office** — not changed. Its painter is the reference the Rust paint list is
  ported from, and its preview of the same score is the visual baseline.
- **ID, Live, site, Lingua** — not affected.

**Code and tooling**

- New directory `apps/music-rust-ui` with its **own Cargo workspace**, so the two
  frameworks and their platform dependencies never enter `cargo --workspace`, the
  80 % coverage gate, clippy on the main workspace, or Sonar (which does not list
  this directory in `sonar.sources`).
- New dependencies, confined to that workspace: `nsh-core`, `nsh-base` and the
  `nsh-engine` / `nsh-testing` dev-dependencies (Apache-2.0), and `gpui` (licence to
  be confirmed from the crate manifest before it is added).
- New local tool: the `nsh` CLI (Homebrew tap `longbridge/tap/nsh`). Its binaries are
  not signed yet; installing it is a deliberate step taken by the developer. GPUI
  needs no tool beyond Cargo and Xcode.
- New workflow `.github/workflows/music-rust-ui-check.yml`.
- Not a release-please component: no version, no changelog, no store submission.
