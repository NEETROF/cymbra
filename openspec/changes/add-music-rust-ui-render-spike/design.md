# Design

## Context

See proposal.md — Why.

**What the engine already gives us.** `cymbra-musicxml-core` is pure Rust, no FFI:
`decode_and_parse(bytes)` returns a `ScoreDocument`, and
`layout_systems(&doc, width)` returns the `Vec<System>` (which measures sit on which
line, and how many staves). It stops there: horizontal note placement, stems, beams
and glyph choice are computed by each painter. The back office's
`painter.ts` (699 lines) plus `smufl.ts` (201 lines) is the smaller and more recent
of the two painters and already mirrors the Flutter `PartitionPainter`, so it is the
porting reference.

**What the two frameworks are, as read in their documentation (December 2026).**
Nothing below has been run yet; the first two task groups exist to check it.

| Topic | nsh (v0.8.1) | GPUI |
|---|---|---|
| Model | Declarative components with signals; each element is a **native view** (AppKit on macOS). Layout is Taffy. | Hybrid immediate/retained, **own GPU renderer** (Metal on macOS). Layout is Taffy. |
| Platforms claimed | macOS, Windows, Linux, iOS, Android, web, terminal | macOS, Windows, Linux. iOS, Android, web: **not stated anywhere** |
| Authoring | Rust or TSX (QuickJS) | Rust only |
| Custom drawing | `canvas(move \|\| Painter::new()…)`, a subset of HTML Canvas 2D. A **recorded display list**: each run replaces the whole drawing. | `canvas` element giving the low-level paint API; `Path` / `PathBuilder`, `paint_quad`, `ShapedLine` for text. Repainted every frame. |
| Drawing a SMuFL glyph | Only `fill_text(string, x, y)` documented. Private Use Area code points: **not stated** | Shape a one-character line in the font and paint it. Private Use Area code points: **not stated** |
| Loading Bravura | `asset!("fonts/X.otf")` → `FontAsset`, family read at compile time | Adding font bytes to the text system at start-up — **not confirmed on the pages read** |
| Canvas on macOS | Named for iOS and Android only; macOS **not stated** | The whole framework is a canvas |
| Scrolling | `scroll()` = the platform scroll view; no maximum canvas size given | A scrollable container element; framework-drawn |
| Tests | `nsh_testing::Headless` exposes the element tree. No Rust screenshot, no pixel comparison documented | `#[gpui::test]` with `TestAppContext`. Visual tests **not stated** |
| Tooling | `nsh` CLI (unsigned binaries) + Cargo | Cargo + Xcode |
| Versions | CLI 0.8.1; docs show test crates at `"0.1"`; MSRV not given — **inconsistent** | crates.io shows 0.2.2 (October 2025); the repository's main branch already has a different entry-point API — **out of step** |
| Stability | No alpha/beta/stable label; no roadmap page | "pre-1.0", "often breaking changes", "tied to Zed for the near future" |
| Licence | Apache-2.0 | **Not stated on the pages read** — to confirm from the crate manifest |

The two are related: nsh and "GPUI Kit" come from the same team, and nsh has a
backend that draws *through* GPUI on desktop. That backend is not used here: its docs
mark it as pending verification and say canvas text is approximated on it, and our
glyphs are text.

**Repository constraints that shape the layout.**

- The root workspace globs `apps/*/rust`, `backend/*`, `crates/*`, and `rust` CI runs
  `cargo --workspace` on Ubuntu with an 80 % line-coverage gate.
- `ci-units` fails a pull request that adds a directory under `apps/` that no
  workflow watches.
- release-please attributes commits by path; `apps/music-rust-ui` is not one of its
  packages.

## Goals / Non-Goals

**Goals:**

- Answer, with evidence, whether each framework can draw engraved notation from Rust
  on macOS at the fidelity of the back-office preview.
- Make the comparison fair by construction: both shells replay the **same** list of
  drawing operations, so any visible difference is the framework's, not ours.
- Keep everything framework-specific thin and deletable: rejecting one framework
  costs one crate; rejecting both costs one directory and one workflow.
- Leave behind a tested, framework-free Rust paint list, useful whatever the verdict.
- Record measurements, not impressions.

**Non-Goals:**

- Feature parity with `PartitionPainter` (ties, slurs, dynamics, lyrics, tuplets,
  repeats beyond what `painter.ts` draws, percussion).
- Any moving part: playback cursor, falling notes, input. This is where the two
  rendering models are expected to differ most, and it is deliberately the subject of
  the *next* spike — a static score cannot settle it and this change does not pretend
  to.
- Any platform other than macOS. Mobile is where a Flutter replacement would be
  decided; only nsh claims it, and that claim is not tested here.
- Pixel-identical output between the two shells, Flutter or the back office.
- Promoting the paint list into `crates/` or pointing an existing painter at it.

## Decisions

### D1 — Rust authoring for nsh, not TSX

nsh offers both. The point of the experiment is one language next to the engine with
no bridge; TSX would put QuickJS and a JS↔Rust boundary back in, which is the cost we
are trying to remove — and GPUI has no such mode, so Rust is also the only like-for-
like comparison. *Alternative:* TSX gives hot updates (Rust rebuilds and restarts).
Rejected: iteration speed is a measurement to record, not a reason to change what is
being tested.

### D2 — `apps/music-rust-ui`, with its own Cargo workspace

```
apps/music-rust-ui/
  Cargo.toml        # [workspace] members = ["paint", "nsh", "gpui"] — own Cargo.lock, own target/
  paint/            # pure Rust: ScoreDocument + systems -> Vec<PaintOp>. No framework.
  nsh/              # nsh project (nsh.json + crate): window, scroll view, canvas replaying PaintOp
  gpui/             # GPUI binary crate: window, scroll container, canvas replaying PaintOp
  docs/             # screenshots
  EVALUATION.md
```

The directory matches neither `apps/*/rust` nor any other root glob, and a nested
`[workspace]` table stops Cargo from attaching it to the root workspace. Path
dependencies still reach `../../../crates/musicxml-core` (whose `edition.workspace`
and `[lints] workspace` resolve against its *own* root, so nothing there changes).

*Why not members of the root workspace:* both frameworks pull platform GUI
dependencies; on the Ubuntu runners that means GTK 4 / Wayland / Vulkan development
packages for every `cargo --workspace` job, lock-file churn for every Rust
contributor, and unexercised window glue counted against the coverage gate. A spike
should not tax the workspace it may never join.

*Why not `spikes/` at the repository root:* it would sit outside the three
directories `ci-units` guards and merge with no CI at all — the exact hole that guard
exists to close.

*Why one workspace for both shells:* one `paint` build, one place to delete. If the
two frameworks' dependency trees cannot resolve into one lock file, each shell gets
its own workspace and `paint` stays a path dependency of both; what must hold is only
that `paint` builds and tests without either framework.

### D3 — A paint list between the engine and the frameworks

```
bytes ──decode_and_parse──▶ ScoreDocument ──layout_systems──▶ Vec<System>
                                   │                              │
                                   └────────── paint::build ──────┘
                                                   │
                                            Vec<PaintOp>             (pure, tested)
                                           ┌───────┴────────┐
                                nsh: replay on Painter   gpui: replay on Window   (thin)
```

`PaintOp` is a small closed enum — `Line`, `Glyph { codepoint, x, y, size }`,
`Polygon` (beams), `Circle` (dots), `Path` (brace or glyph outlines, see D5) — in
staff-space derived points, origin top-left, plus the total content size.

This is the same shape as the back office (`painter.ts` builds an SVG string through
a tiny `Svg` builder). It does three jobs here: it makes the spike testable (neither
framework documents pixel comparison, but a list of operations can be asserted
exactly); it makes the comparison honest (D-goal above); and it bounds the damage —
the port of the engraving rules, which is most of the work, mentions neither
framework.

**The rule that keeps the shells comparable:** a shell contains no engraving
knowledge. If a shell needs a number that is not in a `PaintOp`, the number goes into
`paint`, not into the shell.

*Alternative:* call each framework's paint API directly from the engraving code.
Rejected — the rules would be written twice more, untestable without a window, and
the two results would differ for reasons that have nothing to do with the frameworks.

*Alternative:* put the paint list in `crates/` now. Rejected for this change: it would
enter the main workspace and its gates before we know its shape is right. Promotion is
a follow-up if the list proves useful.

### D4 — Port from `painter.ts`, pitched scores only

The paint list is a translation of `painter.ts` + `smufl.ts`, keeping its constants
(staff space 12, inter-staff 8 spaces, stem length 3.5 spaces) so the result can be
laid side by side with the back-office preview of the same file. The percussion
branch is not ported. Anything `painter.ts` deliberately leaves out stays out.

### D5 — Glyphs as text first, outlines as the shared fallback

The Flutter and web painters both draw SMuFL glyphs as text in the Bravura font. Both
shells start the same way: Bravura loaded into the framework, one text draw per
`Glyph` operation.

That Private Use Area code points render this way is **the** open technical risk in
each framework, so each is checked before any engraving code is written (task groups
1 and 2), with one clef and one note head.

The fallback is the same for both and lives in `paint`, not in the shells: read the
glyph outlines from `Bravura.otf` (an outline reader such as `ttf-parser`) and emit
`Path` operations instead of `Glyph` operations. Both frameworks document path
filling. A shell that needs the fallback asks `paint` for outline mode; the other
keeps text mode. That asymmetry, if it happens, is a headline finding.

Outcomes: both work → compare both. One fails even with outlines → the spike
continues with the other and the failure is recorded. Both fail → the spike stops
there and the evaluation says so. All three are valid results.

### D6 — Reuse the existing font and score files; do not commit third copies

`Bravura.otf` is already in the repository twice (app, back office). The score is
embedded in both shells with `include_bytes!` straight from
`apps/music/assets/scores/beginner/ode_to_joy.musicxml`. For GPUI the font is embedded
the same way from `apps/music/assets/fonts/Bravura.otf`. For nsh it goes through the
`assets/` directory as a relative symlink to that file; if `asset!` does not follow
symlinks, a committed copy next to `OFL.txt` is the fallback, noted in the evaluation.

### D7 — One static canvas inside a vertical scroller, in each shell

The whole score is one canvas whose height is the content height from the paint list,
laid out at the window width, inside the framework's scroll container. The paint list
is rebuilt when the width changes, which exercises each framework's redraw path
without inventing an interaction.

*Alternative:* one canvas per system in a virtualised list. Not needed for 16
measures; whether one canvas holds up is checked by loading the 32-measure *Minuet in
G* and the much denser *Arabesque* as a stress observation in both shells, without
making them part of the deliverable.

### D8 — Which GPUI to depend on

Start from the latest `gpui` release on crates.io, pinned exactly. If it proves too
far behind the documentation to be usable (the published 0.2.2 and the repository's
main branch already disagree on how an app starts), switch to a pinned git revision
of the Zed repository and record why. Either way the evaluation states the exact
version or revision, and that gap between release and main is itself an answer about
adopting GPUI outside Zed.

Before the dependency is added, its licence is read from the crate manifest; anything
other than a permissive licence stops the GPUI half and is reported.

### D9 — What is tested, and where

- **`paint`**: plain unit tests on the operation list for the bundled score — five
  staff lines per staff per system, one note head per sounding note, a clef per staff
  per system, beams only where the document says so, every operation inside the
  content bounds, and the same list for the same input. No test doubles are needed:
  the only dependency is the real engine crate.
- **Each shell**: one headless test with the framework's own test support
  (`nsh-testing`; `#[gpui::test]`) that mounts the app and finds a canvas whose size
  matches the paint list's content size. If a framework's test support cannot do
  that, the test is dropped and the gap is recorded — it is itself an answer.
- **Visual check**: a screenshot of each running window, committed next to a capture
  of the back-office preview of the same score. Compared by eye, three across.

### D10 — `music-rust-ui-check`: jobs that do what their filter claims

The workflow follows the repository pattern (a `changes` job with
`dorny/paths-filter`, gated jobs). Its filter is `apps/music-rust-ui/**`, the inputs
it reads from elsewhere (`crates/musicxml-core/**`, the score and font paths) and the
workflow file itself.

- `paint` — `ubuntu-latest`: `cargo fmt --check`, `cargo clippy -- -D warnings`,
  `cargo test` on the `paint` crate only. No GUI packages needed.
- `shell` — `macos-latest`, a two-entry matrix (`nsh`, `gpui`): `cargo build` and
  `cargo test` of that shell crate. A matrix rather than one job so that one
  framework breaking does not hide the state of the other.

Unlike `rust`, this workflow does **not** run on every push to `main` — only when its
paths change — so the macOS minutes are spent a handful of times. *Alternative:*
build the shells on Ubuntu with GUI packages. Rejected: it would verify Linux
backends the spike does not otherwise look at, and not the macOS ones it does.

### D11 — The evaluation is a fixed set of observations, answered per framework

`EVALUATION.md` answers the same questions for nsh and for GPUI, in one table per
question, so neither result can be tidied into a success story:

1. Did Bravura glyphs render as text? If not, did outlines?
2. Was the paint API enough for staves, stems, beams and the brace? What was missing?
   How many lines of shell code did it take?
3. Clean build time and incremental rebuild time (one-line change in the shell).
4. Release binary size and cold start to first drawn score.
5. Scrolling and window resize with *Ode to Joy*, *Minuet in G* and *Arabesque*.
6. Every place the documentation was wrong, silent or contradicted by behaviour.
7. What the headless test tooling could and could not check.
8. Framework signals: release cadence, gap between published crate and main, breaking
   changes met during the spike.
9. Glyph and line quality against the back-office reference (anti-aliasing, hairline
   staff lines, stem/note-head joins).
10. Verdict: *stop*; or *run a second spike* — on which framework, and what it must
    answer first. The moving cursor at 60 fps is the obvious candidate for both; an
    iOS build is the obvious one for nsh; "what would mobile be" is the unavoidable
    one for GPUI.

## As built — where the implementation departed from the decisions above

Recorded here rather than by rewriting the decisions, so the reasoning that led to
them stays readable. Each is also in `apps/music-rust-ui/EVALUATION.md`.

- **D2 — two workspaces, not one.** `nsh init` generates the app with its own empty
  `[workspace]` table and the `nsh` tool builds from that layout, so `nsh/` is
  excluded from the spike's workspace and keeps its own `Cargo.lock`. `paint` is a
  path dependency of both, which is the fallback D2 named.
- **D5 — the asymmetry happened.** GPUI 0.2.2 does not load Bravura (its macOS text
  system skips any font with no `m` glyph), so the GPUI shell draws outlines; nsh
  draws text. Outline mode therefore exists in `paint` (task 3.6), and the nsh shell
  can also run in it for a like-for-like comparison.
- **D6 — no `assets/` symlink for nsh.** The nsh shell registers Bravura at run time
  from the bytes `paint` already embeds (`register_font`), so there is one copy of the
  font for both shells and no symlink. Whether `asset!` follows symlinks was therefore
  not exercised.
- **D9 — the glyph proof is a paint list, and nsh's pictures are its own renders.**
  The clef-and-note-head proof lives in `paint` so both shells show the same picture
  through the same replay code. nsh can render a canvas drawing to an image itself
  (`Painter::render`), so its pictures are produced by the app (`SCORE_PNG=…`) rather
  than by capturing the screen; GPUI 0.2.2 has no such call and needs a screen capture.
- **D10 — no `nsh` tool in CI.** Stock Cargo builds, runs and tests the nsh shell, so
  the workflow installs nothing: the version is pinned by `=0.8.0` requirements in
  `nsh/Cargo.toml` and by its lock file. The workflow also checks formatting and
  Clippy on the shells, not only on `paint`.

## Risks / Trade-offs

- **Private Use Area glyphs do not render in one or both frameworks** → checked first
  (task groups 1 and 2); shared outline fallback in D5; stopping is an accepted
  outcome.
- **A static score flatters the native-view model and hides GPUI's strength** → stated
  as a non-goal and as the first question for the next spike, so the verdict is not
  read as "they are equivalent".
- **GPUI looks best on desktop and gets mistaken for a Flutter replacement** → the
  proposal and question 10 say plainly that it claims no mobile platform.
- **Two young dependencies, each tied to one company** → nothing shipped depends on
  them; they live in a workspace of their own; versions are pinned exactly and
  recorded.
- **GPUI's published crate is a year behind its main branch** → D8.
- **GPUI's build needs Xcode's Metal toolchain** (shaders are compiled at build
  time; a runtime-shader feature is believed to exist) → checked in task group 2 on
  the developer machine and on the macOS runner before any drawing code is written.
- **The CLI and crates change under us mid-spike** → pin, and do not upgrade during
  the spike.
- **Installing an unsigned third-party CLI (nsh)** → done by the developer,
  deliberately, through Homebrew rather than the `curl | sh` installer; noted in the
  tasks as a step that needs a human yes.
- **A third copy of the engraving rules, now in Rust** → accepted for the duration of
  the spike and confined to `paint`. If the verdict is "stop" and the paint list is
  not adopted elsewhere, the directory is deleted rather than left to drift.
- **Twice the shell work for one spike** → bounded by the rule in D3 (no engraving
  knowledge in a shell) and by the non-goals; the second shell is a replay loop, a
  window and a scroller.
- **macOS runner cost, now two matrix entries** → path-filtered, not run on unrelated
  `main` pushes (D10).

## Migration Plan

Nothing to migrate and nothing to deploy. Rollback, at any time and whatever the
verdict: delete `apps/music-rust-ui` and
`.github/workflows/music-rust-ui-check.yml`. No other file refers to them. Dropping
one framework only: delete its crate and its matrix entry.

## Open Questions

- Does the `nsh` CLI need the recommended `huacnlee/cargo` fork, or is stock Cargo
  enough? Assumed enough; recorded either way.
- Which exact crate versions does `nsh init` pin, and what Rust version do they need?
  Read from the generated `Cargo.toml`.
- Does nsh's `asset!` follow symlinks (D6)?
- Is there a programmatic screenshot call in either framework, or are the captures
  manual?

None of these changes the approach or the task list; each has a stated fallback.
