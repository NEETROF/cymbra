# Tasks

## 1. Prove the risky part in nsh: one SMuFL glyph on a canvas

- [x] 1.1 With the developer's explicit go-ahead, install the `nsh` CLI through Homebrew (`brew install longbridge/tap/nsh`); verify with `nsh --version` and write the exact version at the top of `apps/music-rust-ui/EVALUATION.md`
- [x] 1.2 Create `apps/music-rust-ui` with its own `[workspace]` and scaffold the `nsh` member with `nsh init --template rust` (design D2); verify `cargo metadata` run inside it lists no root-workspace member and that `git status` shows the root `Cargo.toml` and `Cargo.lock` untouched
- [x] 1.3 Record in `EVALUATION.md` the crate versions and Rust version the generated `Cargo.toml` pins, and whether stock Cargo was enough (design Open Questions); verify the app's default screen opens with `nsh run --target macos`
- [x] 1.4 Register Bravura (at run time from the bytes `paint` embeds — design "As built", D6) and draw one treble clef and one black note head on a canvas with `fill_text`; verify by a picture saved under `apps/music-rust-ui/docs/` that both glyphs are Bravura's and not fallback boxes
- [x] 1.5 Record the outcome of 1.4 and how the font was registered as nsh's answers 1 and 6 in `EVALUATION.md`; verify the file says whether nsh will use text mode or needs outline mode

## 2. Prove the risky part in GPUI: the same glyph

- [x] 2.1 Read the licence from the `gpui` crate manifest and choose the version per design D8; verify `EVALUATION.md` records the licence and the exact version or git revision, and stop the GPUI half here if the licence is not permissive
- [x] 2.2 Add the `gpui` member with a window that opens and closes cleanly; verify `cargo run` shows an empty window on the developer machine and record whether the build needed Xcode's Metal toolchain or a runtime-shader feature
- [x] 2.3 Load Bravura from embedded bytes and draw the same treble clef and black note head on a GPUI canvas as text; verify by a screenshot saved under `apps/music-rust-ui/docs/` that both glyphs are Bravura's and not fallback boxes
- [x] 2.4 Record the outcome as GPUI's answers 1 and 6 in `EVALUATION.md`; verify the file says whether GPUI will use text mode or needs outline mode
- [x] 2.5 If either 1.4 or 2.3 showed fallback boxes, decide per design D5 (outline mode for that shell, or drop that shell, or stop if both fail even with outlines) and write the decision in `EVALUATION.md`; verify the file names which shells continue and in which glyph mode

## 3. The paint list (pure Rust, no framework)

- [x] 3.1 Create the `paint` crate depending only on `cymbra-musicxml-core` by path, with the `PaintOp` enum and the content-size result (design D3); verify `cargo tree -p` on it shows no `nsh-*` and no `gpui` crate
- [x] 3.2 Port the SMuFL code-point table and glyph helpers from `smufl.ts`; verify unit tests pin the code points of the clefs, note heads, flags, accidentals and rests the score uses
- [x] 3.3 Port staff lines, the grand-staff brace, clefs, key and time signatures and barlines from `painter.ts`; verify tests assert five staff lines per staff per system and one clef per staff per system for *Ode to Joy*
- [x] 3.4 Port note placement, note heads, ledger lines, accidentals and augmentation dots; verify a test asserts one note-head operation per sounding note of the document and that every operation lies inside the content bounds
- [x] 3.5 Port stems, flags, beams and rests; verify tests assert beams appear only where the document marks them and that building the list twice from the same bytes gives the same list
- [x] 3.6 Only if group 2.5 chose outline mode for a shell: add the outline mode that emits `Path` operations from Bravura's outlines; verify a test asserts no `Glyph` operation remains in outline mode and the operation count per glyph is stable (otherwise mark this task done with a one-line note in `EVALUATION.md` that text mode sufficed)
- [x] 3.7 Add a test that builds the list for *Minuet in G* and *Arabesque* without panicking; verify `cargo fmt --check`, `cargo clippy -- -D warnings` and `cargo test` pass on the crate

## 4. The nsh shell

- [x] 4.1 Replay `PaintOp` on the nsh `Painter` with the score embedded by `include_bytes!` (design D6); verify the running app shows the first system of *Ode to Joy*
- [ ] 4.2 Put the canvas in a vertical scroll view sized from the paint list, and rebuild the list when the window width changes (design D7); verify by hand that all 16 measures are reachable by scrolling and that narrowing the window re-flows the systems
- [x] 4.3 Add the headless `nsh-testing` test that mounts the app and finds a canvas matching the paint list's content size (design D9); verify it passes with `cargo test`, or record in `EVALUATION.md` exactly what the headless engine could not do and remove the test

## 5. The GPUI shell

- [x] 5.1 Replay the same `PaintOp` list on a GPUI canvas with the score embedded by `include_bytes!`; verify the running app shows the first system of *Ode to Joy*
- [ ] 5.2 Put the canvas in a vertical scroll container sized from the paint list, and rebuild the list when the window width changes; verify by hand that all 16 measures are reachable by scrolling and that narrowing the window re-flows the systems
- [x] 5.3 Add the `#[gpui::test]` test that mounts the view and checks the canvas size against the paint list's content size; verify it passes with `cargo test`, or record in `EVALUATION.md` exactly what the test support could not do and remove the test
- [x] 5.4 Check the rule of design D3 on both shells: no staff-space constant, glyph code point or engraving offset appears outside `paint`; verify by reading both shell crates and recording each shell's line count as answer 2
- [x] 5.5 Write `apps/music-rust-ui/README.md` (what this is, that it is a spike, how to run each shell, how to delete one or both); verify the commands in it run as written from a clean checkout

## 6. CI

- [x] 6.1 Add `.github/workflows/music-rust-ui-check.yml` with the `changes`, `paint` (Ubuntu) and `shell` (macOS matrix: `nsh`, `gpui`) jobs of design D10, the nsh version pinned in `nsh/Cargo.toml` (design "As built", D10); verify `python3 scripts/check_ci_units.py --list` reports `apps/music-rust-ui` as watched
- [ ] 6.2 Verify on the pull request that all three jobs run and pass, that `rust`, `sonar` and `music-check` are not triggered by a change confined to `apps/music-rust-ui`, and that release-please proposes no release for it

## 7. Comparative evaluation

- [ ] 7.1 Capture the nsh window, the GPUI window and the back-office preview of the same score at the same width, commit the three under `apps/music-rust-ui/docs/`, and list the visible differences as answers 2 and 9; verify the three images are referenced side by side from `EVALUATION.md`
- [x] 7.2 Measure, for each shell, clean build time, incremental rebuild time, release binary size and cold start to first drawn score (answers 3 and 4); verify each figure states the command and machine it came from and that both shells were measured the same way
- [ ] 7.3 Load *Minuet in G* and *Arabesque* in each shell and record scrolling and resize behaviour (answer 5); verify the note says for each score and each shell whether a single canvas held up
- [x] 7.4 Fill in the documentation gaps, the test-tooling limits and the framework signals for both (answers 6, 7, 8); verify every "not stated", "not confirmed", "inconsistent" and "out of step" cell of the design's Context table has a resolved answer
- [x] 7.5 Write the verdict (answer 10): *stop*, or *run a second spike* — on which framework and what it must answer first; verify it states plainly that GPUI claims no mobile platform and that nothing animated was tested, and that the developer has read and agreed with it before the pull request is marked ready

## Workflow follow-up

- If the verdict is "stop" and the paint list is not adopted elsewhere, a follow-up change deletes `apps/music-rust-ui` and its workflow. If one framework is dropped, its crate and matrix entry are deleted in that same follow-up.
- If the verdict is "run a second spike", it gets its own change (moving cursor at 60 fps; an iOS build for nsh); this one is not extended.
- Archive the change after review; with `skip_specs: true` the archive adds nothing to `openspec/specs/`.
