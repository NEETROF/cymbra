# music-rust-ui — a render spike, a play prototype, then the app's screens

**This is a spike, not a product.** It draws one of the app's test scores with two
Rust GUI frameworks — [Native Shell](https://nsh.dev) (nsh) and
[GPUI](https://www.gpui.rs) — to find out whether either can draw sheet music at
all. Nothing here ships, nothing in `apps/music` depends on it, and whether a Rust UI
could ever replace Flutter is a later, separate decision.

What was observed is in [EVALUATION.md](EVALUATION.md). The change that created this
directory is `openspec/changes/add-music-rust-ui-render-spike`.

The evaluation set GPUI aside. A second prototype then took nsh one step further:
**playing a score at a USB-MIDI piano, on macOS and iOS** — see [PLAY.md](PLAY.md).
A third recreated **the app's guest screens — the library of bundled scores and the
player with its settings** — see [APP.md](APP.md). A trial then put one slice of the
backend into it — **reaching the server, signing in with Google, listing the
catalogue** — see [HUB.md](HUB.md). A second trial **bought a subscription from
it, in Apple's local test store** — see [SHOP.md](SHOP.md). A third **received
pushes in it, in an iOS simulator** — see [PUSH.md](PUSH.md). Last, **the prototype,
the Flutter app and a Flutter twin of the prototype's scope ([`flutter/`](flutter))
were timed side by side on a Mac, an iPad and an Android tablet** — see
[PERF.md](PERF.md).

## Layout

```text
score bytes ─▶ crates/musicxml-core (parse, break into systems)   the shared engine
                        │
                    paint/        score → flat list of drawing operations; no GUI
                   ┌────┴────┐
                 nsh/       gpui/  a window, a scroller, a canvas that replays the list
                   │
                 play/             what to play next, where it is, what a key does; no GUI
```

| Directory | What it is |
|---|---|
| [`paint/`](paint) | `music-ui-paint`: the engraving, ported from the back office's `painter.ts`. Pitched scores only. All the unit tests that say anything about music are here. |
| [`play/`](play) | `music-ui-play`: the play prototype's logic — steps, their place on the page, the wait-mode game, the MIDI byte parser. Used by the nsh shell only. |
| [`online/`](online) | `music-ui-online`: the backend from Rust — its `.proto` files compiled into a gRPC client, signing in with Google. No GUI; used by the nsh shell only. Needs `protoc`. |
| [`gpui/`](gpui) | `music-ui-gpui`: the GPUI shell. Render only; set aside by the evaluation. |
| [`nsh/`](nsh) | `music-ui-nsh`: the nsh shell — the render screen and the play screen, on macOS and iOS. Its own Cargo workspace, because `nsh init` generates one. |
| [`flutter/`](flutter) | The Flutter twin: the app cut down to the prototype's scope, assembled from `apps/music` by a script, for the measurement only. |
| [`perf/`](perf) | The measuring scripts, the figures and the script that draws their charts. |
| [`docs/`](docs) | The pictures the evaluation refers to. |

The rule that keeps the comparison fair: **a shell contains no engraving knowledge**.
If a shell needs a number that is not in a paint operation, the number belongs in
`paint/`.

This directory is its own Cargo workspace, outside the repository's root workspace:
the root `Cargo.toml`, `Cargo.lock`, the 80 % coverage gate and SonarCloud do not
see it. Its only CI is `.github/workflows/music-rust-ui-check.yml`.

## Running

Both shells need macOS (the only platform the spike looked at) and a stable Rust
toolchain. Neither needs the `nsh` command-line tool.

```bash
# from apps/music-rust-ui — the GPUI shell
cargo run -p music-ui-gpui                    # Ode to Joy
cargo run -p music-ui-gpui -- minuet          # or: arabesque, glyph-proof
cargo run -p music-ui-gpui -- glyph-proof text  # the fallback boxes (see EVALUATION.md)
```

```bash
# from apps/music-rust-ui/nsh — the nsh shell
cargo run                                     # the app (APP.md): the library, then the player
cargo run -- app demo                         # the same, the score playing itself
(cd .. && cargo run -p music-ui-online --example reach)   # ask the backend one question (HUB.md); needs protoc
cargo run -- ode                              # the render spike: or minuet, arabesque, glyph-proof
cargo run -- ode outline                      # glyphs as filled outlines instead of text
SCORE_PNG=/tmp/ode.png cargo run -- ode       # also write nsh's own render of the canvas
cargo run -- play                             # the play screen (PLAY.md): needs a MIDI keyboard…
cargo run -- play ode demo                    # …or plays itself
```

The second argument is the glyph mode. GPUI defaults to `outline` (its text system
will not load Bravura), nsh to `text`.

## Checking

```bash
# from apps/music-rust-ui
cargo fmt --all --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace                        # paint, play + the GPUI shell
```

```bash
# from apps/music-rust-ui/nsh
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test                                    # the nsh shell, headless
cargo clippy --target aarch64-apple-ios-sim -- -D warnings   # and that it still builds for iOS
```

## Deleting it

Nothing else in the repository refers to this directory.

- **Everything:** delete `apps/music-rust-ui` and
  `.github/workflows/music-rust-ui-check.yml`.
- **One framework:** delete its directory (`nsh/` or `gpui/`) and its entry in the
  workflow's `shell` matrix; for `gpui`, also remove it from `members` in
  [`Cargo.toml`](Cargo.toml). `play/` goes with `nsh/`.
