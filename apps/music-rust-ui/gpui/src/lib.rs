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

//! The GPUI shell (change: add-music-rust-ui-render-spike): a window, a vertical
//! scroller, and a canvas that replays the paint list.
//!
//! No engraving knowledge lives here (design D3). Everything this file decides is
//! about *GPUI* — which primitive draws a line, how a glyph is handed to the text
//! system, what the two inks look like on screen.

use std::borrow::Cow;
use std::rc::Rc;
use std::sync::atomic::{AtomicBool, Ordering};

use gpui::{
    App, Application, BorderStyle, Bounds, Context, FillOptions, FillRule, Hsla, PathBuilder,
    PathStyle, Pixels, Point, SharedString, TextRun, TitlebarOptions, Window, WindowBounds,
    WindowOptions, canvas, div, font, point, prelude::*, px, quad, rgb, size, transparent_black,
};
use music_ui_paint::{
    BRAVURA_OTF, FONT_FAMILY, PaintOp, Painted, PathSegment, Stroke, Tone, glyph_proof, paint_score,
};

/// How glyphs reach the screen.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum GlyphMode {
    /// As filled outlines read from the font file. The mode that works: see
    /// [`GlyphMode::Text`] for why.
    Outline,
    /// As text in the Bravura font. Kept runnable as evidence: GPUI 0.2.2 will not
    /// load a font that has no `m` glyph (a guard written for the Zed editor), so
    /// Bravura is skipped and every glyph renders as a fallback box.
    Text,
}

/// Set by [`run`] when `SCORE_QUIT_AFTER_FIRST_FRAME` is in the environment: the
/// app then quits once the frame that drew the score has been presented, which is
/// how the evaluation times a cold start from outside the process.
static QUIT_AFTER_FIRST_FRAME: AtomicBool = AtomicBool::new(false);

/// The key under which a test finds the canvas's laid-out bounds.
pub const CANVAS_SELECTOR: &str = "score-canvas";

/// What the window shows.
#[derive(Clone, Copy)]
pub enum Content {
    /// A score, re-laid-out to the window width.
    Score(&'static [u8]),
    /// Task 2.3: one treble clef and one black note head, large, on a staff —
    /// the proof that Private Use Area glyphs render as text.
    GlyphProof,
}

/// The on-screen colour of an ink at an opacity.
fn ink(tone: Tone, opacity: f64) -> Hsla {
    let base: Hsla = match tone {
        Tone::Ink => rgb(0x111827).into(),
        Tone::Muted => rgb(0x6b7280).into(),
        Tone::Accent => rgb(0x2563eb).into(),
    };
    base.opacity(opacity as f32)
}

/// The view: the content, and the paint list built for the current width.
pub struct ScoreView {
    content: Content,
    mode: GlyphMode,
    painted: Option<Rc<Painted>>,
    width: f32,
}

impl ScoreView {
    pub fn new(content: Content, mode: GlyphMode) -> Self {
        Self {
            content,
            mode,
            painted: None,
            width: 0.0,
        }
    }

    /// The paint list for `width`, rebuilt only when the width changes.
    fn painted_for(&mut self, width: f32) -> Option<Rc<Painted>> {
        if self.painted.is_none() || (width - self.width).abs() > 0.5 {
            self.width = width;
            self.painted = match self.content {
                Content::Score(bytes) => paint_score(bytes, f64::from(width)).ok(),
                Content::GlyphProof => Some(glyph_proof(f64::from(width))),
            }
            .map(|painted| match self.mode {
                GlyphMode::Outline => painted.with_outlined_glyphs(),
                GlyphMode::Text => painted,
            })
            .map(Rc::new);
        }
        self.painted.clone()
    }

    /// The content size the canvas is given, for tests.
    pub fn content_size(&self) -> Option<(f64, f64)> {
        self.painted.as_ref().map(|p| (p.width, p.height))
    }
}

impl Render for ScoreView {
    fn render(&mut self, window: &mut Window, _cx: &mut Context<Self>) -> impl IntoElement {
        let width = f32::from(window.viewport_size().width);
        let scroller = div()
            .id("score-scroller")
            .size_full()
            .bg(gpui::white())
            .overflow_y_scroll();
        match self.painted_for(width) {
            Some(painted) => {
                let (w, h) = (painted.width as f32, painted.height as f32);
                // The sized box is what a test looks up; the canvas fills it.
                scroller.child(
                    div()
                        .debug_selector(|| CANVAS_SELECTOR.to_owned())
                        .w(px(w))
                        .h(px(h))
                        .child(
                            canvas(
                                |_, _, _| (),
                                move |bounds, (), window, cx| {
                                    replay(&painted, bounds.origin, window, cx);
                                    if QUIT_AFTER_FIRST_FRAME.swap(false, Ordering::Relaxed) {
                                        window.on_next_frame(|_, cx| cx.quit());
                                    }
                                },
                            )
                            .size_full(),
                        ),
                )
            }
            None => scroller.child("This score cannot be drawn."),
        }
    }
}

/// Draw every operation of `painted`, offset by the canvas origin.
pub fn replay(painted: &Painted, origin: Point<Pixels>, window: &mut Window, cx: &mut App) {
    for op in &painted.ops {
        match op {
            PaintOp::Line {
                x1,
                y1,
                x2,
                y2,
                stroke,
            } => line(window, origin, (*x1, *y1), (*x2, *y2), *stroke),
            PaintOp::Glyph {
                ch,
                x,
                y,
                font_size,
                ..
            } => glyph(window, origin, *ch, *x, *y, *font_size),
            PaintOp::Outline { segments, .. } => outline(window, origin, segments),
            PaintOp::Dot { cx: dx, cy: dy, r } => {
                let r = *r as f32;
                let bounds = Bounds {
                    origin: origin + point(px(*dx as f32 - r), px(*dy as f32 - r)),
                    size: size(px(2.0 * r), px(2.0 * r)),
                };
                window.paint_quad(disc(bounds, r, ink(Tone::Ink, 1.0)));
            }
            PaintOp::Label { text, x, y, size } => label(window, cx, origin, text, *x, *y, *size),
        }
    }
}

fn disc(bounds: Bounds<Pixels>, radius: f32, color: Hsla) -> gpui::PaintQuad {
    quad(
        bounds,
        px(radius),
        color,
        px(0.0),
        transparent_black(),
        BorderStyle::default(),
    )
}

/// A stroke. Every line of the engraving is horizontal or vertical, and GPUI's quad
/// is its sharpest primitive, so those become quads (rounded at the ends for a
/// round cap); anything oblique falls back to a stroked path.
fn line(
    window: &mut Window,
    origin: Point<Pixels>,
    (x1, y1): (f64, f64),
    (x2, y2): (f64, f64),
    stroke: Stroke,
) {
    let color = ink(stroke.tone(), stroke.opacity());
    let w = stroke.width() as f32;
    let cap = if stroke.round_cap() { w / 2.0 } else { 0.0 };
    let (x1, y1, x2, y2) = (x1 as f32, y1 as f32, x2 as f32, y2 as f32);

    let bounds = if x1 == x2 {
        Bounds {
            origin: origin + point(px(x1 - w / 2.0), px(y1.min(y2) - cap)),
            size: size(px(w), px((y2 - y1).abs() + 2.0 * cap)),
        }
    } else if y1 == y2 {
        Bounds {
            origin: origin + point(px(x1.min(x2) - cap), px(y1 - w / 2.0)),
            size: size(px((x2 - x1).abs() + 2.0 * cap), px(w)),
        }
    } else {
        let mut builder = PathBuilder::stroke(px(w));
        builder.move_to(origin + point(px(x1), px(y1)));
        builder.line_to(origin + point(px(x2), px(y2)));
        if let Ok(path) = builder.build() {
            window.paint_path(path, color);
        }
        return;
    };
    window.paint_quad(disc(bounds, cap, color));
}

/// A glyph outline, filled with the non-zero rule the font's contours assume.
fn outline(window: &mut Window, origin: Point<Pixels>, segments: &[PathSegment]) {
    let at = |x: f64, y: f64| origin + point(px(x as f32), px(y as f32));
    let fill_rule = FillOptions::default().with_fill_rule(FillRule::NonZero);
    let mut builder = PathBuilder::fill().with_style(PathStyle::Fill(fill_rule));
    for segment in segments {
        match *segment {
            PathSegment::MoveTo { x, y } => builder.move_to(at(x, y)),
            PathSegment::LineTo { x, y } => builder.line_to(at(x, y)),
            PathSegment::QuadTo { cx, cy, x, y } => builder.curve_to(at(x, y), at(cx, cy)),
            PathSegment::CubicTo {
                c1x,
                c1y,
                c2x,
                c2y,
                x,
                y,
            } => builder.cubic_bezier_to(at(x, y), at(c1x, c1y), at(c2x, c2y)),
            PathSegment::Close => builder.close(),
        }
    }
    if let Ok(path) = builder.build() {
        window.paint_path(path, ink(Tone::Ink, 1.0));
    }
}

/// One Bravura glyph with its baseline origin at `(x, y)`. The character is shaped
/// as a one-character line to obtain its glyph id, then painted at the baseline —
/// `ShapedLine::paint` would centre it in a line box instead.
fn glyph(window: &mut Window, origin: Point<Pixels>, ch: char, x: f64, y: f64, font_size: f64) {
    let color = ink(Tone::Ink, 1.0);
    let text: SharedString = ch.to_string().into();
    let run = TextRun {
        len: text.len(),
        font: font(FONT_FAMILY),
        color,
        background_color: None,
        underline: None,
        strikethrough: None,
    };
    let font_size = px(font_size as f32);
    let shaped = window
        .text_system()
        .shape_line(text, font_size, &[run], None);
    let baseline = origin + point(px(x as f32), px(y as f32));
    for run in &shaped.runs {
        for g in &run.glyphs {
            let at = baseline + point(g.position.x, px(0.0));
            // A glyph the atlas cannot rasterise is skipped, not fatal: the proof
            // screenshot is what catches it.
            let _ = window.paint_glyph(at, run.font_id, g.id, font_size, color);
        }
    }
}

/// Interface-font text (volta numbers), baseline at `y`.
fn label(
    window: &mut Window,
    cx: &mut App,
    origin: Point<Pixels>,
    text: &str,
    x: f64,
    y: f64,
    size: f64,
) {
    let text: SharedString = text.to_owned().into();
    let run = TextRun {
        len: text.len(),
        font: window.text_style().font(),
        color: ink(Tone::Ink, 1.0),
        background_color: None,
        underline: None,
        strikethrough: None,
    };
    let shaped = window
        .text_system()
        .shape_line(text, px(size as f32), &[run], None);
    let line_height = shaped.ascent + shaped.descent;
    let top_left = origin + point(px(x as f32), px(y as f32) - shaped.ascent);
    let _ = shaped.paint(top_left, line_height, window, cx);
}

/// Register Bravura with the text system. Must run before the first frame.
pub fn register_fonts(cx: &App) -> gpui::Result<()> {
    cx.text_system().add_fonts(vec![Cow::Borrowed(BRAVURA_OTF)])
}

/// Whether the font the text system resolves for "Bravura" really is Bravura: its
/// advance for the black note head must equal the one read from the font file. A
/// silent fallback to a system font has no such glyph, or another width.
pub fn bravura_is_resolved(cx: &App) -> bool {
    let text_system = cx.text_system();
    let font_id = text_system.resolve_font(&font(FONT_FAMILY));
    let (ch, expected) = music_ui_paint::font::Metrics::bravura().probe();
    text_system
        .advance(font_id, px(1000.0), ch)
        .is_ok_and(|a| (f64::from(f32::from(a.width)) / 1000.0 - expected).abs() < 0.002)
}

/// Open the window and run the application until it is closed.
pub fn run(content: Content, mode: GlyphMode, title: &'static str) {
    QUIT_AFTER_FIRST_FRAME.store(
        std::env::var_os("SCORE_QUIT_AFTER_FIRST_FRAME").is_some(),
        Ordering::Relaxed,
    );
    Application::new().run(move |cx: &mut App| {
        if let Err(error) = register_fonts(cx) {
            eprintln!("could not register Bravura: {error}");
        }
        println!(
            "glyph mode: {mode:?}; bravura resolved by the text system: {}",
            bravura_is_resolved(cx)
        );

        // A fixed position, so the evaluation's screen captures are reproducible.
        let bounds = Bounds {
            origin: point(px(60.0), px(60.0)),
            size: size(px(960.0), px(720.0)),
        };
        let options = WindowOptions {
            window_bounds: Some(WindowBounds::Windowed(bounds)),
            titlebar: Some(TitlebarOptions {
                title: Some(title.into()),
                ..Default::default()
            }),
            ..Default::default()
        };
        match cx.open_window(options, move |_, cx| {
            cx.new(|_| ScoreView::new(content, mode))
        }) {
            Ok(_) => cx.activate(true),
            Err(error) => {
                eprintln!("could not open the window: {error}");
                cx.quit();
            }
        }
        // Closing the only window ends the process.
        cx.on_window_closed(|cx| {
            if cx.windows().is_empty() {
                cx.quit();
            }
        })
        .detach();
    });
}

#[cfg(test)]
mod tests {
    use gpui::TestAppContext;
    use music_ui_paint::samples;

    use super::*;

    /// Design D9: mount the view headless and check the canvas is laid out at the
    /// paint list's content size — then that a narrower window re-flows the score.
    #[gpui::test]
    fn the_canvas_takes_the_paint_list_s_size(cx: &mut TestAppContext) {
        let (view, cx) = cx.add_window_view(|_, _| {
            ScoreView::new(Content::Score(samples::ODE_TO_JOY), GlyphMode::Outline)
        });
        cx.run_until_parked();

        let wide = cx
            .debug_bounds(CANVAS_SELECTOR)
            .expect("the canvas is laid out");
        let (width, height) = view
            .read_with(cx, |view, _| view.content_size())
            .expect("the score painted");
        assert_eq!(f32::from(wide.size.width), width as f32);
        assert_eq!(f32::from(wide.size.height), height as f32);

        let expected = paint_score(samples::ODE_TO_JOY, width).expect("paints");
        assert_eq!(height, expected.height);

        cx.simulate_resize(size(px(260.0), px(600.0)));
        cx.run_until_parked();
        let narrow = cx
            .debug_bounds(CANVAS_SELECTOR)
            .expect("the canvas is laid out");
        assert_eq!(f32::from(narrow.size.width), 260.0);
        assert!(
            narrow.size.height > wide.size.height,
            "fewer measures per line"
        );
    }

    #[gpui::test]
    fn a_score_that_cannot_be_drawn_has_no_canvas(cx: &mut TestAppContext) {
        let (view, cx) = cx.add_window_view(|_, _| {
            ScoreView::new(Content::Score(samples::ROCK_BASIQUE), GlyphMode::Outline)
        });
        cx.run_until_parked();
        assert!(cx.debug_bounds(CANVAS_SELECTOR).is_none());
        assert!(view.read_with(cx, |view, _| view.content_size()).is_none());
    }

    /// The finding of task 2.3, pinned: GPUI's text system does not resolve Bravura
    /// even after it is registered, because the font has no `m` glyph.
    #[gpui::test]
    fn the_text_system_does_not_resolve_bravura(cx: &mut TestAppContext) {
        cx.update(|cx| {
            register_fonts(cx).expect("registration itself succeeds");
            assert!(!bravura_is_resolved(cx));
        });
    }
}
