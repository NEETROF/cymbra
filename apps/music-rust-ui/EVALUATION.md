# Evaluation — drawing a score with nsh and with GPUI

What was observed while building the render spike
(`openspec/changes/add-music-rust-ui-render-spike`). The questions are the ten fixed
in the change's design (D11), answered for each framework side by side. Where
something was **not** checked, it says so.

| | |
|---|---|
| Machine | MacBook Pro, Apple M2 Max (12 cores, 64 GB), macOS 27.2.1, Xcode 27.2 |
| Rust | `rustc 1.99.0` (stable), stock Cargo |
| **nsh** | crates `nsh-core`, `nsh-base`, `nsh-platform-macos`, `nsh-testing`, `nsh-engine` **0.8.0** (Apache-2.0, need Rust ≥ 1.97); `nsh` command-line tool **0.8.0 (9a8afff)** from Homebrew, installed by the developer |
| **GPUI** | crate `gpui` **0.2.2** from crates.io (Apache-2.0), the latest published |
| Scores | *Ode to Joy* (16 measures), *Minuet in G*, *Arabesque* — the Flutter app's own files |
| Date | 2026-12-04 / 05 |

**Still open** (the reason is in
[§ What could not be checked](#what-could-not-be-checked)): the GPUI and
back-office pictures, and resizing by hand.

## Headline

- **Both frameworks drew the score**, from the same list of drawing operations, with
  a shell of about 360 lines each.
- **nsh draws Bravura as text. GPUI does not** — its text system refuses to load the
  font — and needs every glyph as a filled outline. That is the asymmetry the design
  anticipated (D5).
- **nsh is seven weeks old on crates.io and released a new version during the
  spike. GPUI's published crate is thirteen months old.** Neither is a settled
  dependency, for opposite reasons.
- **Nothing animated was tested, and nothing was run on a phone.** GPUI claims no
  mobile platform at all.

## 1. Did Bravura glyphs render as text? If not, did outlines?

| | nsh | GPUI |
|---|---|---|
| As text | **Yes.** `fill_text` on the canvas with `font("192px Bravura")` draws the Private Use Area code points. | **No.** Every glyph is a fallback box. |
| As outlines | Yes (same result as text, by eye). | **Yes.** |
| Mode used | text | outline |
| Evidence | ![nsh glyph proof](docs/nsh-glyph-proof-text.png) | ![GPUI fallback boxes](docs/gpui-glyph-proof-1-fallback-boxes.png) |

**Why GPUI fails.** `gpui 0.2.2`, `src/platform/mac/text_system.rs`, `load_family`:
a font with no glyph for the letter `m` is skipped, with only a `log::warn!` (one
family, "Segoe Fluent Icons", is exempted by name). Bravura is a music font and has
no `m` — pinned by the test `bravura_has_no_latin_m` in `paint`. `add_fonts` still
returns `Ok`, so nothing tells the caller. `cargo run -p music-ui-gpui -- glyph-proof
text` reproduces it.

The outline fallback lives in `paint` (`Painted::with_outlined_glyphs`, reading the
contours with `ttf-parser`), so it cost GPUI's shell nothing but a path-filling
function. The GPUI outline proof and the GPUI *Ode to Joy* window were seen correct
during the spike, but their captures are **not in `docs/`** — see
[§ What could not be checked](#what-could-not-be-checked).

**How the font got into nsh.** `register_font(bytes)` at run time, from the bytes
`paint` embeds; the canvas is mounted once it answers with the family name. The
`assets/` directory and `asset!` (the documented route for a bundled font) were not
used, so whether `asset!` follows a symlink is unanswered.

## 2. Was the paint API enough? How much shell code?

Enough in both: staff lines, stems, beams, barlines, the system bracket, dots,
glyphs (text or outline) and the volta labels all map to one primitive each.

| | nsh | GPUI |
|---|---|---|
| Canvas model | A recorded drawing with the HTML Canvas 2D vocabulary (`begin_path`, `move_to`, `stroke`, `fill_text`, `line_cap`…), built once and handed to a native view. | A paint callback run every frame, with quads, paths and shaped text. |
| A line | One two-point path, stroked, with its cap. | A quad when horizontal or vertical (rounded for a round cap); a stroked path otherwise. There is no "stroke with a cap" primitive. |
| A glyph | `font()` + `fill_text()`, positioned on the baseline. | Text mode: shape a one-character line, then `paint_glyph` at the baseline (`ShapedLine::paint` centres in a line box instead). Outline mode: `PathBuilder::fill()` with the non-zero rule. |
| Missing | Nothing. | A usable music font (§ 1). |
| Shell, without tests | `nsh/src/lib.rs` 357 lines + `main.rs` 79 | `gpui/src/lib.rs` 376 lines + `main.rs` 39 |

For scale, `paint` is 2 300 lines (the engraving alone 1 213), with 43 tests.

**The fairness rule held** (design D3): neither shell contains a staff-space
constant, a glyph code point or an engraving offset. Two things had to move *into*
`paint` to keep it so — the clef-and-note-head proof picture, and the glyph a shell
uses to tell Bravura from a fallback font (`Metrics::probe`).

## 3. Build times

Same machine, same commands, warm crate download cache.

| | nsh | GPUI |
|---|---|---|
| Debug build from nothing (`cargo build`) | ≈ 60 s | 33 s |
| Release build from nothing (`cargo build --release`) | 100 s | 53 s |
| Debug rebuild after touching the shell's `lib.rs` | 1.2 s | 1.1 s |
| Debug rebuild after touching `paint/src/engrave.rs` | 1.4 s | 1.0 s |
| Crates in the dependency tree (`cargo tree -e normal`, unique) | 450 | 547 |
| `nsh test` (builds its own runner, then runs the 9 tests) | 2 min 31 s | — |

The two debug-from-nothing figures were read off the first builds rather than timed
with `time`; the others are `/usr/bin/time -p`.

## 4. Release binary size and cold start

| | nsh | GPUI |
|---|---|---|
| Release binary, not stripped | **34.2 MB** | **8.2 MB** |
| Launch → first frame showing *Ode to Joy* | 208–217 ms | 163–226 ms |
| … *Minuet in G* | 210–219 ms | 172–197 ms |
| … *Arabesque* | 241–258 ms | 186–218 ms |

- **Size.** The nsh figure is with the feature list `nsh init` generates for
  `nsh-platform-macos` (shader, editor, emoji picker, syntax highlighting, math,
  plot, rich editor, terminal, websocket, updater, SVG). The spike uses none of
  them; trimming the list was not tried, so 34 MB is an upper bound, not a floor.
- **Cold start** is the wall-clock time of `SCORE_QUIT_AFTER_FIRST_FRAME=1 <binary>
  <score>`, five launches each after a discarded first one (the first launch of a
  freshly built binary took 0.4 s for GPUI and 0.7 s for nsh). "First frame" is
  each framework's own notion: GPUI quits in the frame after the canvas first
  painted, nsh two display frames after the canvas was mounted. Treat the two
  columns as *the same order of magnitude*, not as a ranking.

## 5. Scrolling and window resize

| | nsh | GPUI |
|---|---|---|
| Canvas sized from the paint list, inside a vertical scroller | Yes — headless test | Yes — `#[gpui::test]` |
| Paint list rebuilt when the width changes | Yes — headless test (narrower ⇒ taller) | Yes — test (narrower ⇒ taller) |
| One canvas for *Minuet in G* (3 798 pt high at 960 pt wide) | starts, first frame in ≈ 215 ms | starts, first frame in ≈ 190 ms |
| One canvas for *Arabesque* (12 348 pt high) | starts, first frame in ≈ 250 ms | starts, first frame in ≈ 205 ms |
| *Arabesque* scrolling, by hand, **debug** build (developer, 2026-12-05) | **smooth** | **not smooth** |
| *Arabesque* scrolling, by hand, **release** build | not checked (already smooth in debug) | **smooth** |
| Reaching the last measure; dragging the window edge | not reported separately | not reported separately |

So both scroll a 12 348-point score smoothly once optimised; only GPUI needs the
optimised build to do it. The first point below is the likely reason, and it is
partly the shell's doing, not only the framework's:


- GPUI replays **every** operation of the score on **every** frame — the shell does
  no culling. On *Arabesque* that is the whole 12 348 points of paths per frame,
  each glyph a path rebuilt and re-tessellated because the font cannot be used as
  text (§ 1). A shell that skipped the operations outside the visible band would do
  far less work; that was not tried, because it is exactly the kind of work nsh's
  recorded drawing makes unnecessary.
- nsh hands the drawing to one native view 12 348 points high. Its offscreen
  renderer refuses images over 16 384 pixels a side; whether the on-screen view has
  a comparable limit at 2× was the open question. It scrolled smoothly; whether the
  last measures were reached was not reported separately.

## 6. Where the documentation was wrong, silent or contradicted

**nsh**

- The generated `Cargo.toml` asks for `nsh-core = "0.8.0"` (a caret requirement)
  while the generated README says to keep the `nsh-*` crates at the tool's version.
  Two days after 0.8.0, Cargo resolved it to 0.8.1 with a 0.8.0 tool. Pinned to
  `=0.8.0` by hand; three transitive crates (`nsh-i18n`, `nsh-macros`,
  `nsh-updater`) still resolve to 0.8.1.
- `nsh init` writes the app as **its own Cargo workspace**. Nothing says so up
  front; it decided the spike's layout (design D2's fallback).
- An older `nsh` (0.4.0) in `~/.local/bin` shadowed the Homebrew one on `PATH`. Not
  nsh's fault, but the tool does not warn that the project's crates are newer than it.
- The Rust API was learned from the crate sources — `Painter`, `register_font`,
  `scroll`, `on_layout`, `nsh-testing`'s `Headless`. The sources are well commented,
  and most comments explain the Rust call by its TypeScript equivalent.
- From Rust, `Headless::run_for` fails with a message that tells you to call a
  TypeScript function (`open(entry, { clock: {} })`). `settle()` was the answer.
- Every start logs `macos: Tokens … is not supported on this platform and is ignored`.
- `nsh run --target macos` builds a second binary of its own
  (`target/debug/nsh-app-music-ui-nsh-rust-macos`), starts it and stays up for
  reloading. It started here; its window was not looked at, and the spike's
  launch arguments do not reach it — `cargo run` is what the pictures and timings
  used.
- **Not needed after all:** the Cargo fork the nsh documentation recommends. Stock
  Cargo builds, runs and tests the shell; so does CI.

**GPUI**

- The font skip of § 1 is silent: `add_fonts` succeeds and the glyphs come out as
  boxes. It took reading the platform source to find.
- The API was learned from the examples shipped in the crate (`hello_world`,
  `scrollable`, `painting`) and from the source.
- The build prints a future-incompatibility warning for two of its dependencies
  (`block 0.1.6`, `proc-macro-error2 2.0.1`): code "that will be rejected by a
  future version of Rust".
- No Metal toolchain problem and no runtime-shader feature needed on this machine.
  **Not yet known for CI**: the macOS runners must have a Metal toolchain for the
  build-time shader compilation; the first run of `music-rust-ui-check` will tell.

## 7. What the headless test tooling could and could not check

| | nsh (`nsh-testing` 0.8.0) | GPUI (`test-support` feature) |
|---|---|---|
| Mount the real root with no window | Yes (`Headless::start`) | Yes (`#[gpui::test]`, `add_window_view`) |
| Find a view and read its frame | Yes — by `testID`, with Playwright-style selectors | Yes — `debug_selector` + `debug_bounds` |
| Resize and re-read | Yes (`set_viewport`, `settle`) | Yes (`simulate_resize`) |
| Scroll-view facts (axis, content size) | Yes (`LayoutNode::scroll`) | Not used |
| Read text on screen | Yes (`wait_for("text:/…/")`) | Not used |
| Inspect what the canvas recorded | Yes, without the driver: `Painter::finish().ops` is plain data, so the replay is unit-tested operation by operation | No — the paint callback only runs against a real window context |
| Pixels | No | No |
| Fonts | The stand-in text engine *accepts* Bravura, so the headless run cannot tell text mode from a broken font | The test text system does not resolve Bravura either (a test pins it) |
| Tests in the shell | 5 unit + 4 headless | 3 |

nsh can also **render a drawing to a PNG itself** (`Painter::render`), from the
running app. That is how every nsh picture in `docs/` was made (`SCORE_PNG=…`). GPUI
0.2.2 has no equivalent; a picture of a GPUI window is a screen capture.

## 8. Framework signals

| | nsh | GPUI |
|---|---|---|
| Licence | Apache-2.0 | Apache-2.0 (the `gpui` crate) |
| Behind it | Longbridge | Zed Industries — it is the Zed editor's UI layer |
| First release on crates.io | **2026-10-17** (`nsh-core` 0.1.0) | 0.2.0 on 2025-10-09 (a 0.1.0 from 2022 is yanked) |
| Releases | **14 in seven weeks**; 0.8.0 on 2026-12-02, 0.8.1 on 2026-12-04 | 0.2.0, 0.2.1, 0.2.2 within two weeks, then nothing: **0.2.2 is from 2025-10-22** |
| Published crate vs. `main` | Two days behind at most | `main` still declares version 0.2.2, thirteen months after it was published — the crate says nothing about how far `main` has moved |
| Breaking changes met | None in the code; one version drift (§ 6) | None — nothing moved |
| Is the `m`-glyph guard still on `main`? | — | **Not determined**: the file has moved since 0.2.2 and was not found at its old path or at `crates/gpui_macos/` |
| Platforms claimed | macOS, Windows, Linux, iOS, Android, web, HarmonyOS | macOS, Windows, Linux — **no mobile** |
| Platforms the spike ran | macOS | macOS |

Release dates are crates.io's, read on 2026-12-05.

### The cells the design left open

The design's comparison table was written from the documentation alone and marked
what the pages did not say. Each of those, as found:

| Open cell in the design | Found |
|---|---|
| nsh — Private Use Area glyphs through `fill_text`: *not stated* | They render (§ 1). |
| GPUI — Private Use Area glyphs: *not stated* | They would, but the font is never loaded (§ 1). |
| GPUI — adding font bytes at start-up: *not confirmed* | It exists (`text_system().add_fonts`) and returns `Ok` even when it skips the font. |
| nsh — canvas on macOS: *not stated* (named for iOS and Android only) | It works on macOS: every nsh picture here is a macOS canvas drawing. |
| GPUI — visual tests: *not stated* | None in 0.2.2: no pixel access and no offscreen render (§ 7). |
| nsh — versions *inconsistent* (tool 0.8.1, test crate shown as `"0.1"`, no minimum Rust) | The crates move together: `nsh-testing` is 0.8.x like the rest, and they declare Rust ≥ 1.97. Homebrew delivered the tool at 0.8.0 the day 0.8.1 reached crates.io. |
| GPUI — crates.io *out of step* with `main`'s entry-point API | Not resolved by building `main`. The spike used 0.2.2 as published (`Application::new().run`), the API its own shipped examples use; `main` was not built. |
| GPUI — iOS, Android, web: *not stated anywhere* | Still not stated anywhere read; treated as "no mobile". |
| GPUI — licence: *not stated on the pages read* | Apache-2.0, from the crate manifest. |

## 9. Glyph and line quality against the back-office reference

**Not done as designed.** The design asks for three pictures at the same width —
nsh, GPUI, the back-office preview. Only nsh's exist:

| nsh — *Ode to Joy*, 960 pt wide, text mode | nsh — *Arabesque* (excerpt) |
|---|---|
| ![nsh Ode to Joy](docs/nsh-ode-to-joy-text.png) | ![nsh Arabesque excerpt](docs/nsh-arabesque-excerpt.png) |

What can be said from them: glyphs are sharp and correctly placed (clefs on their
lines, heads on lines and in spaces, accidentals, flags, dots), staff lines are thin
and even, stems meet the note heads, beams are solid. nsh in text mode and in outline
mode gave the same picture by eye.

What cannot: how GPUI's anti-aliasing of filled outlines compares at small sizes,
and how either compares with the browser's rendering of the same engraving.

## 10. Verdict

**Agreed by the developer on 2026-12-05: GPUI is set aside; nsh is the one to look
at further.** Scrolling did not decide it: by hand, both are smooth on *Arabesque*
once optimised (§ 5).

*Run a second spike, on nsh only.*

- **nsh** did everything asked with the least resistance: the music font works as a
  font, the canvas is plain recorded data that can be unit-tested and rendered to an
  image, and the headless driver sees layout, scrolling and text. It is also the
  only one of the two that claims phones — the reason the question was asked at all.
  Against it: it is seven weeks old, moves every few days, comes from one vendor,
  and its default build is 34 MB.
- **GPUI** drew the score too and scrolls it smoothly when optimised, but only as
  outlines, and it claims no mobile platform. For an app whose users are on iPad
  and Android, that ends the question whatever its rendering quality; there is no
  reason to carry it into a second spike.

The second spike must answer, in this order, before anything else is built:

1. **A moving cursor at 60 fps** over a score as long as *Arabesque* — nothing
   animated was tested here, and a score that only sits still proves little about a
   play-along app.
2. **An iOS build of this same shell** on a real device — nsh's mobile support is a
   claim the spike did not touch.
3. Whether one tall canvas survives on screen, or the score must become one canvas
   per system (§ 5).

The GPUI shell stays in this directory as the record of what was compared; removing
it (its crate and its CI matrix entry) belongs to the follow-up change, as does the
second spike itself.

**Since then:** the developer asked for that second look straight away, as a
prototype outside OpenSpec. [PLAY.md](PLAY.md) reports it: the nsh shell now plays a
score in wait mode from a USB-MIDI keyboard, with a cursor redrawn at every key, on
macOS and — point 2 above — built for iOS, run in the simulator and installed on a
phone. Points 1 (a cursor animated at 60 frames per second) and 3 are still open.

*Stop* remains a legitimate outcome of that second spike. Nothing here says a Rust
UI should replace Flutter; it says one of the two candidates is worth one more look.

## What could not be checked

- **The GPUI pictures.** The first captures of the GPUI window were taken with
  macOS's `screencapture`. That made macOS ask whether the Claude app may record the
  screen; the two later captures contained that system dialog and were deleted, and
  no further capture was taken, because granting that permission is the developer's
  decision. The fallback-box capture predates the dialog and is kept. To finish:
  capture `cargo run -p music-ui-gpui -- glyph-proof` and `cargo run -p
  music-ui-gpui` (960 × 720 window) into `docs/`.
- **The nsh window itself.** nsh's pictures are its own offscreen render of the same
  drawing, produced by the running app. They show what the canvas draws; they are
  not a photograph of the window.
- **The back-office reference capture** (§ 9).
- **Resizing, and reaching the last measure** (§ 5): the hand check reported
  scrolling smoothness only.
- **CI.** The workflow is written and `ci-units` sees it, but it has not run: that
  happens on the pull request.
