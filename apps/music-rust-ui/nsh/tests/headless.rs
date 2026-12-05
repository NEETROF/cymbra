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

//! The shell on nsh's headless driver: an engine with no window, whose mount
//! batches are applied to a model of the native views (design D9).
//!
//! What this can see is layout — that the canvas exists, has the paint list's size,
//! sits in a scroll view, and is rebuilt when the width changes. What it cannot see
//! is pixels: whether Bravura's glyphs are the right shapes is the screenshots' job.

use music_ui_nsh::{
    CANVAS_TEST_ID, Content, GlyphMode, Launch, SCROLL_TEST_ID, painted_for, score_window,
};
use music_ui_paint::samples;
use nsh_core::element::Root;
use nsh_core::prelude::*;
use nsh_engine::EngineConfig;
use nsh_testing::Headless;

const ODE: Content = Content::Score(samples::ODE_TO_JOY);

#[component]
fn OdeAsOutlines() -> impl IntoElement {
    score_window(Launch {
        content: ODE,
        mode: GlyphMode::Outline,
        ..Launch::default()
    })
}

#[component]
fn OdeAsText() -> impl IntoElement {
    score_window(Launch {
        content: ODE,
        mode: GlyphMode::Text,
        ..Launch::default()
    })
}

#[component]
fn NotAScore() -> impl IntoElement {
    score_window(Launch {
        content: Content::Score(b"not a score"),
        mode: GlyphMode::Outline,
        ..Launch::default()
    })
}

fn start<C: Component>() -> Headless
where
    C::Props: Default,
{
    Headless::start(EngineConfig::new(Root::of::<C>())).expect("the headless engine starts")
}

fn canvas_size(app: &Headless) -> (f32, f32) {
    let layout = app
        .screen()
        .layout(&format!("id:{CANVAS_TEST_ID}"))
        .expect("one canvas")
        .expect("the canvas is on screen");
    (layout.bounds.size.width.0, layout.bounds.size.height.0)
}

fn scroll_width(app: &Headless) -> f32 {
    let layout = app
        .screen()
        .layout(&format!("id:{SCROLL_TEST_ID}"))
        .expect("one scroll view")
        .expect("the scroll view is on screen");
    layout.bounds.size.width.0
}

#[test]
fn the_canvas_takes_the_paint_list_s_size_and_follows_the_width() {
    let mut app = start::<OdeAsOutlines>();
    app.wait_for(&format!("id:{CANVAS_TEST_ID}"))
        .expect("the canvas appears");

    let width = scroll_width(&app);
    let expected = painted_for(ODE, GlyphMode::Outline, f64::from(width)).expect("paints");
    let (w, h) = canvas_size(&app);
    assert!((w - expected.width as f32).abs() < 0.5, "width {w}");
    assert!((h - expected.height as f32).abs() < 0.5, "height {h}");

    // Narrower: fewer measures per system, so more systems and a taller canvas.
    app.set_viewport(size(px(260.0), px(600.0)))
        .expect("the viewport resizes");
    assert!(app.settle(), "the engine goes idle after the resize");
    let narrow = scroll_width(&app);
    assert!(narrow < width, "the scroll view narrowed: {narrow}");
    let expected = painted_for(ODE, GlyphMode::Outline, f64::from(narrow)).expect("paints");
    let (w, taller) = canvas_size(&app);
    assert!((w - expected.width as f32).abs() < 0.5, "width {w}");
    assert!(
        (taller - expected.height as f32).abs() < 0.5,
        "height {taller}"
    );
    assert!(taller > h, "{taller} should exceed {h}");
}

#[test]
fn the_canvas_scrolls_vertically() {
    let mut app = start::<OdeAsOutlines>();
    app.wait_for(&format!("id:{CANVAS_TEST_ID}"))
        .expect("the canvas appears");
    let scroll = app
        .screen()
        .layout_nodes()
        .into_iter()
        .find(|node| node.test_id.as_deref() == Some(SCROLL_TEST_ID))
        .expect("the scroll view")
        .scroll
        .expect("it scrolls");
    assert!(!scroll.horizontal);
}

#[test]
fn a_score_that_cannot_be_drawn_says_so_and_has_no_canvas() {
    let mut app = start::<NotAScore>();
    app.wait_for("text:/This score cannot be drawn/")
        .expect("the message appears");
    assert_eq!(
        app.screen().count(&format!("id:{CANVAS_TEST_ID}")),
        Ok(0),
        "no canvas"
    );
}

/// Text mode on the headless driver: its stand-in text engine accepts the font, so
/// the canvas is laid out exactly as in outline mode. Whether the glyphs then have
/// the right shapes is not something a driver without pixels can say — on macOS
/// they do (see the screenshots).
#[test]
fn text_mode_lays_out_the_same_canvas() {
    let mut app = start::<OdeAsText>();
    app.wait_for(&format!("id:{CANVAS_TEST_ID}"))
        .expect("the canvas appears");
    let width = scroll_width(&app);
    let expected = painted_for(ODE, GlyphMode::Text, f64::from(width)).expect("paints");
    let (w, h) = canvas_size(&app);
    assert!((w - expected.width as f32).abs() < 0.5, "width {w}");
    assert!((h - expected.height as f32).abs() < 0.5, "height {h}");
}
