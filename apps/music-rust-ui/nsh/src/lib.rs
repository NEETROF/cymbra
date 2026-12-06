// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

//! The Native Shell (nsh) shell: a window, a vertical scroll view, and a canvas that
//! replays the paint list (change: add-music-rust-ui-render-spike) — and, since the
//! play prototype, a second screen where the score waits for a MIDI keyboard
//! ([`play`]).
//!
//! No engraving knowledge lives here (design D3). Everything this file decides is
//! about *nsh* — which canvas operation draws a line, how a glyph is handed to the
//! text engine, what the inks look like on screen.

#[cfg(target_os = "ios")]
pub mod apns;
pub mod app;
pub mod catalog;
#[cfg(target_os = "ios")]
mod fcm;
#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
pub mod gpu;
pub mod hub;
pub mod inbox;
pub mod library;
pub mod measure;
mod midi;
pub mod notify;
pub mod play;
pub mod player;
pub mod settings;
pub mod setup;
mod shade;
pub mod shop;
pub mod sound;
mod stage;
#[cfg(target_os = "ios")]
mod storekit;
mod theme;

use std::f32::consts::TAU;
use std::rc::Rc;
use std::sync::OnceLock;

use music_ui_paint::{
    BRAVURA_OTF, FONT_FAMILY, PaintOp, Painted, PathSegment, Stroke, Tone, glyph_proof,
    paint_score, samples,
};
use nsh_core::canvas::render::RenderOptions;
use nsh_core::canvas::{CanvasTextAlign, CanvasTextBaseline, LineCap};
use nsh_core::color::rgb;
use nsh_core::element::desktop::window as app_window;
use nsh_core::prelude::*;

/// How glyphs reach the screen.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum GlyphMode {
    /// As text in the Bravura font, registered with the platform's text engine
    /// while the app starts (`fillText`).
    Text,
    /// As filled outlines read from the font file — the fallback both shells
    /// share (design D5), kept selectable so the two can be compared like for like.
    Outline,
}

/// What the window shows.
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Content {
    /// A score, re-laid-out to the window width.
    Score(&'static [u8]),
    /// Task 1.4: one treble clef and one black note head, large, on a staff.
    GlyphProof,
}

/// What `main` asks the root component to show. A process-wide value because the
/// root is mounted by name (`nsh.json` `"root": "App"`) with default props.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Launch {
    pub content: Content,
    pub mode: GlyphMode,
    /// Where to write a PNG of the canvas once it is drawn, if anywhere: nsh's own
    /// offscreen render of the same drawing, so a picture of the result needs no
    /// screen capture.
    pub png: Option<&'static str>,
    /// Leave once the frame that drew the score has been shown: how the evaluation
    /// times a cold start from outside the process.
    pub quit_after_first_frame: bool,
}

impl Default for Launch {
    fn default() -> Self {
        Self {
            content: Content::Score(samples::ODE_TO_JOY),
            mode: GlyphMode::Text,
            png: None,
            quit_after_first_frame: false,
        }
    }
}

/// Which of the two screens the app opens on.
#[derive(Clone)]
enum Start {
    Render(Launch),
    Play(play::Play),
    App(play::Keys),
}

static START: OnceLock<Start> = OnceLock::new();

/// Have [`App`] show a score. Call once, before the app starts; later calls (of
/// this or of [`launch_play`]) are ignored.
pub fn launch_with(launch: Launch) {
    let _ = START.set(Start::Render(launch));
}

/// Have [`App`] open the play screen. Call once, before the app starts.
pub fn launch_play(play: play::Play) {
    let _ = START.set(Start::Play(play));
}

/// Have [`App`] open the app itself: the library, then the player. Call once,
/// before the app starts.
pub fn launch_app(keys: play::Keys) {
    let _ = START.set(Start::App(keys));
}

/// The `testID` of the canvas: what a headless test looks up to read its frame.
pub const CANVAS_TEST_ID: &str = "score-canvas";
/// The `testID` of the scroll view around it.
pub const SCROLL_TEST_ID: &str = "score-scroll";

/// The app's UI set (`nsh.json` `"rust"`).
#[native_module("cymbra-score-spike/native")]
fn native(registry: &mut Registry) {
    // Where nsh has an app's crate listen to the system, when its own tools
    // start the app; this crate's `main` does the same before it runs.
    #[cfg(target_os = "ios")]
    apns::install();
    registry.register::<App>();
}

/// The application's root component: the first window's content on the desktops,
/// the app's screen off them.
#[component]
pub fn App() -> impl IntoElement {
    match START.get().cloned() {
        Some(Start::Play(play)) => play::play_window(play).into_element(),
        Some(Start::Render(launch)) => score_window(launch).into_element(),
        Some(Start::App(keys)) => app::cymbra_window(keys).into_element(),
        // Mounted by the nsh tool rather than by this crate's `main`, which is
        // also how the app runs on iOS — where there is no command line, so the
        // demo is asked for in the environment (`SIMCTL_CHILD_CYMBRA_DEMO=1` on
        // a simulator, which no keyboard can be plugged into).
        None if std::env::var_os("CYMBRA_DEMO").is_some() => {
            app::cymbra_window(play::Keys::Demo).into_element()
        }
        None => app::cymbra_window(play::Keys::Midi).into_element(),
    }
}

/// The window, as an app declares it.
pub fn score_window(launch: Launch) -> impl IntoElement {
    app_window().id("main").content(move || score_view(launch))
}

/// Whether Bravura is usable as a text font yet.
#[derive(Clone, PartialEq, Debug)]
pub(crate) enum FontState {
    /// Outline mode: no font is needed.
    NotNeeded,
    /// Registration was asked for and has not answered.
    Pending,
    Ready,
    Failed(String),
}

/// What the scroll view holds.
#[derive(Clone, PartialEq)]
enum Shown {
    /// Nothing yet: no width measured, or the font not registered.
    Waiting,
    Drawing(Rc<Painted>),
    Message(String),
}

/// Whether Bravura can be drawn as text, registering it first if `mode` needs it.
/// Call inside a view: the registration is a task of that view.
pub(crate) fn bravura(mode: GlyphMode) -> Signal<FontState> {
    let font = signal(match mode {
        GlyphMode::Outline => FontState::NotNeeded,
        GlyphMode::Text => FontState::Pending,
    });
    if mode == GlyphMode::Text {
        // The font is registered from the bytes the paint crate already embeds
        // (one copy for both shells), not from an `assets/` directory.
        let _registration = spawn(async move {
            let state = match register_font(BRAVURA_OTF.to_vec()).await {
                Ok(family) if family == FONT_FAMILY => FontState::Ready,
                Ok(family) => FontState::Failed(format!(
                    "the font registered as {family:?}, not {FONT_FAMILY:?}"
                )),
                Err(reason) => FontState::Failed(reason),
            };
            font.set(state);
        });
    }
    font
}

/// The paint list for `content` at `width`, in the form `mode` replays.
pub fn painted_for(content: Content, mode: GlyphMode, width: f64) -> Result<Painted, String> {
    let painted = match content {
        Content::Score(bytes) => paint_score(bytes, width).map_err(|e| e.to_string())?,
        Content::GlyphProof => glyph_proof(width),
    };
    Ok(match mode {
        GlyphMode::Text => painted,
        GlyphMode::Outline => painted.with_outlined_glyphs(),
    })
}

/// The screen: a white page that scrolls vertically, holding one canvas sized by
/// the paint list. The paint list is rebuilt when the measured width changes.
pub fn score_view(launch: Launch) -> impl IntoElement {
    let Launch {
        content,
        mode,
        png,
        quit_after_first_frame,
    } = launch;
    let width = signal(0.0_f32);
    let font = bravura(mode);

    let shown = computed(move || {
        let width = width.get();
        if width <= 0.0 {
            return Shown::Waiting;
        }
        match font.get() {
            FontState::Pending => return Shown::Waiting,
            FontState::Failed(reason) => {
                return Shown::Message(format!("Bravura could not be registered: {reason}"));
            }
            FontState::NotNeeded | FontState::Ready => {}
        }
        match painted_for(content, mode, f64::from(width)) {
            Ok(painted) => Shown::Drawing(Rc::new(painted)),
            Err(reason) => Shown::Message(format!("This score cannot be drawn: {reason}.")),
        }
    });

    if let Some(path) = png {
        effect(move || {
            if let Shown::Drawing(painted) = shown.get() {
                let (w, h) = (painted.width as f32, painted.height as f32);
                let page = Painter::new().fill_color(white()).fill_rect(0.0, 0.0, w, h);
                let _export = spawn(export_png(replay_onto(page, &painted), (w, h), path));
            }
        });
    }

    if quit_after_first_frame {
        effect(move || {
            if let Shown::Drawing(_) = shown.get() {
                let _quit = spawn(async {
                    // The first frame mounts the canvas; by the second it is on screen.
                    next_frame().await;
                    next_frame().await;
                    std::process::exit(0);
                });
            }
        });
    }

    view()
        .flex_1()
        .bg(white())
        .on_layout(move |frame: &Bounds<Points>| width.set(frame.size.width.0))
        .child(
            scroll()
                .test_id(SCROLL_TEST_ID)
                .flex_1()
                .child(dynamic(move || match shown.get() {
                    Shown::Waiting => view().into_element(),
                    Shown::Message(message) => view()
                        .p_4()
                        .child(text(message).text_color(ink(Tone::Ink, 1.0)))
                        .into_element(),
                    Shown::Drawing(painted) => canvas(replay(&painted))
                        .test_id(CANVAS_TEST_ID)
                        .w(px(painted.width as f32))
                        .h(px(painted.height as f32))
                        .into_element(),
                })),
        )
}

/// The colours a paint list's three inks are drawn in.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) struct Inks {
    pub ink: u32,
    pub muted: u32,
    pub accent: u32,
}

impl Inks {
    /// Dark ink on a white page: the render spike's and the first play screen's.
    pub(crate) const LIGHT: Self = Self {
        ink: 0x111827,
        muted: 0x6b7280,
        accent: 0x2563eb,
    };

    /// The on-screen colour of an ink at an opacity.
    pub(crate) fn of(self, tone: Tone, opacity: f64) -> Hsla {
        let base = match tone {
            Tone::Ink => self.ink,
            Tone::Muted => self.muted,
            Tone::Accent => self.accent,
        };
        rgb(base).to_hsla().opacity(opacity as f32)
    }
}

/// The on-screen colour of an ink at an opacity, on a white page.
pub(crate) fn ink(tone: Tone, opacity: f64) -> Hsla {
    Inks::LIGHT.of(tone, opacity)
}

/// The longest side nsh renders offscreen, in pixels (`ERR_NSH_QUOTA_EXCEEDED`
/// past it).
const OFFSCREEN_MAX_SIDE: f32 = 16384.0;

/// Write nsh's offscreen render of `picture`, `w` by `h` points, to `path`, and say
/// so on standard error either way. Two pixels per point, or one for a drawing too
/// tall for that: the Arabesque is 12 348 points high at a 960-point width.
pub(crate) async fn export_png(picture: Painter, (w, h): (f32, f32), path: &'static str) {
    let mut options = RenderOptions::default();
    options.scale = Some(if 2.0 * w.max(h) > OFFSCREEN_MAX_SIDE {
        1.0
    } else {
        2.0
    });
    let outcome = match picture.render(size(px(w), px(h)), options).await {
        Ok(bytes) => std::fs::write(path, bytes).map_err(|e| e.to_string()),
        Err(error) => Err(format!("{error:?}")),
    };
    match outcome {
        Ok(()) => eprintln!("wrote {path}"),
        Err(reason) => eprintln!("could not write {path}: {reason}"),
    }
}

/// Record every operation of `painted` as canvas operations, in order.
pub fn replay(painted: &Painted) -> Painter {
    replay_onto(Painter::new(), painted)
}

pub(crate) fn replay_onto(p: Painter, painted: &Painted) -> Painter {
    replay_onto_in(p, painted, Inks::LIGHT)
}

/// The same, in the inks of a page that is not white.
pub(crate) fn replay_onto_in(p: Painter, painted: &Painted, inks: Inks) -> Painter {
    let mut p = p
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    for op in &painted.ops {
        p = draw_in(p, op, Tone::Ink, inks);
    }
    p
}

/// Record one operation. `fill` is the ink of everything filled — glyphs, dots,
/// labels: the page's own ink for the score, the accent for what the play screen
/// lights up. A line keeps the ink of its stroke.
pub(crate) fn draw(p: Painter, op: &PaintOp, fill: Tone) -> Painter {
    draw_in(p, op, fill, Inks::LIGHT)
}

pub(crate) fn draw_in(p: Painter, op: &PaintOp, fill: Tone, inks: Inks) -> Painter {
    match op {
        PaintOp::Line {
            x1,
            y1,
            x2,
            y2,
            stroke,
        } => line(p, (*x1, *y1), (*x2, *y2), *stroke, inks),
        PaintOp::Glyph {
            ch,
            x,
            y,
            font_size,
            ..
        } => p
            .fill_color(inks.of(fill, 1.0))
            .font(&format!("{font_size}px {FONT_FAMILY}"))
            .fill_text(ch.encode_utf8(&mut [0; 4]), *x as f32, *y as f32),
        PaintOp::Outline { segments, .. } => outline(p, segments, fill, inks),
        PaintOp::Dot { cx, cy, r } => p
            .fill_color(inks.of(fill, 1.0))
            .begin_path()
            .arc(*cx as f32, *cy as f32, *r as f32, 0.0_f32, TAU)
            .fill(),
        PaintOp::Label { text, x, y, size } => p
            .fill_color(inks.of(fill, 1.0))
            .font(&format!("{size}px system-ui"))
            .fill_text(text, *x as f32, *y as f32),
    }
}

/// A stroke: one two-point path, in the stroke's width, ink and cap.
fn line(
    p: Painter,
    (x1, y1): (f64, f64),
    (x2, y2): (f64, f64),
    stroke: Stroke,
    inks: Inks,
) -> Painter {
    let cap = if stroke.round_cap() {
        LineCap::Round
    } else {
        LineCap::Butt
    };
    p.stroke_color(inks.of(stroke.tone(), stroke.opacity()))
        .line_width(stroke.width() as f32)
        .line_cap(cap)
        .begin_path()
        .move_to(x1 as f32, y1 as f32)
        .line_to(x2 as f32, y2 as f32)
        .stroke()
}

/// A glyph outline, filled with the non-zero rule the font's contours assume
/// (the canvas's default).
fn outline(p: Painter, segments: &[PathSegment], fill: Tone, inks: Inks) -> Painter {
    let at = |x: f64, y: f64| point(px(x as f32), px(y as f32));
    let mut p = p.fill_color(inks.of(fill, 1.0)).begin_path();
    for segment in segments {
        p = match *segment {
            PathSegment::MoveTo { x, y } => p.move_to(x as f32, y as f32),
            PathSegment::LineTo { x, y } => p.line_to(x as f32, y as f32),
            PathSegment::QuadTo { cx, cy, x, y } => p.quadratic_curve_to(at(cx, cy), at(x, y)),
            PathSegment::CubicTo {
                c1x,
                c1y,
                c2x,
                c2y,
                x,
                y,
            } => p.bezier_curve_to(at(c1x, c1y), at(c2x, c2y), at(x, y)),
            PathSegment::Close => p.close_path(),
        };
    }
    p.fill()
}

#[cfg(test)]
mod tests {
    use nsh_core::canvas::CanvasOp;

    use super::*;

    const ODE: Content = Content::Score(samples::ODE_TO_JOY);

    fn count(ops: &[CanvasOp], is: impl Fn(&CanvasOp) -> bool) -> usize {
        ops.iter().filter(|op| is(op)).count()
    }

    fn paint_count(painted: &Painted, is: impl Fn(&PaintOp) -> bool) -> usize {
        painted.ops.iter().filter(|op| is(op)).count()
    }

    /// The replay is one-to-one: a stroke per line, a `fillText` per glyph, and
    /// nothing the paint list did not ask for.
    #[test]
    fn text_mode_records_one_canvas_operation_per_paint_operation() {
        let painted = painted_for(ODE, GlyphMode::Text, 900.0).expect("paints");
        let ops = replay(&painted).finish().ops;

        let lines = paint_count(&painted, |op| matches!(op, PaintOp::Line { .. }));
        let glyphs = paint_count(&painted, |op| matches!(op, PaintOp::Glyph { .. }));
        let dots = paint_count(&painted, |op| matches!(op, PaintOp::Dot { .. }));
        let labels = paint_count(&painted, |op| matches!(op, PaintOp::Label { .. }));
        assert!(lines > 0 && glyphs > 0);

        assert_eq!(
            count(&ops, |op| matches!(op, CanvasOp::Stroke(None))),
            lines
        );
        assert_eq!(
            count(&ops, |op| matches!(op, CanvasOp::FillText { .. })),
            glyphs + labels
        );
        assert_eq!(
            count(&ops, |op| matches!(op, CanvasOp::Fill(None, _))),
            dots
        );
    }

    /// Outline mode hands the text engine nothing but the interface-font labels.
    #[test]
    fn outline_mode_fills_paths_instead_of_text() {
        let painted = painted_for(ODE, GlyphMode::Outline, 900.0).expect("paints");
        let ops = replay(&painted).finish().ops;

        let outlines = paint_count(&painted, |op| matches!(op, PaintOp::Outline { .. }));
        let dots = paint_count(&painted, |op| matches!(op, PaintOp::Dot { .. }));
        let labels = paint_count(&painted, |op| matches!(op, PaintOp::Label { .. }));
        assert!(outlines > 0);

        assert_eq!(
            count(&ops, |op| matches!(op, CanvasOp::Fill(None, _))),
            outlines + dots
        );
        assert_eq!(
            count(&ops, |op| matches!(op, CanvasOp::FillText { .. })),
            labels
        );
    }

    /// Every glyph is set in Bravura at the size the paint list gives it.
    #[test]
    fn glyphs_are_set_in_bravura_at_the_paint_list_s_size() {
        let painted = painted_for(Content::GlyphProof, GlyphMode::Text, 600.0).expect("paints");
        let ops = replay(&painted).finish().ops;
        let fonts: Vec<_> = ops
            .iter()
            .filter_map(|op| match op {
                CanvasOp::Font(font) => Some((font.family.as_deref(), font.size.0)),
                _ => None,
            })
            .collect();
        assert_eq!(
            fonts,
            [(Some(FONT_FAMILY), 192.0), (Some(FONT_FAMILY), 192.0)]
        );
    }

    #[test]
    fn a_score_that_cannot_be_painted_is_an_error_not_an_empty_drawing() {
        let rejected = painted_for(Content::Score(b"not a score"), GlyphMode::Text, 900.0);
        assert!(rejected.is_err());
        let percussion = painted_for(
            Content::Score(samples::ROCK_BASIQUE),
            GlyphMode::Outline,
            900.0,
        );
        assert_eq!(
            percussion,
            Err("percussion notation is not supported".to_owned())
        );
    }

    #[test]
    fn the_default_launch_is_ode_to_joy_as_text() {
        assert_eq!(
            Launch::default(),
            Launch {
                content: ODE,
                mode: GlyphMode::Text,
                png: None,
                quit_after_first_frame: false,
            }
        );
    }
}
