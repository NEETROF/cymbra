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

//! The library: the bundled scores as cards, by level, for the instrument chosen
//! — the app's `library_screen.dart` as a guest sees it, without what needs an
//! account (favourites, the hub, leaderboards).

use std::f32::consts::TAU;
use std::rc::Rc;

use nsh_core::canvas::{CanvasGradient, CanvasTextAlign, CanvasTextBaseline};
use nsh_core::prelude::*;

use crate::catalog::{BUNDLED, Entry, Instrument, Level};
use crate::hub::{Hub, hub_view};
use crate::notify::{Notify, notify_view};
use crate::shop::{Shop, shop_view};
use crate::theme::{self, c, ca};

/// The `testID` of the screen.
pub const LIBRARY_TEST_ID: &str = "library";
/// The `testID` of the scroll view that holds the cards.
pub const LIBRARY_SCROLL_TEST_ID: &str = "library-scroll";

/// The `testID` of a score's card.
pub fn card_test_id(id: &str) -> String {
    format!("card-{id}")
}

/// The `testID` of an instrument's segment.
pub fn instrument_test_id(instrument: Instrument) -> &'static str {
    match instrument {
        Instrument::Keyboard => "instrument-piano",
        Instrument::Percussion => "instrument-drums",
    }
}

/// The app's grid: cards at most 320 points wide, 16 apart and from the edges,
/// 0.78 times as wide as they are high.
const EDGE: f32 = 16.0;
const GAP: f32 = 16.0;
const WIDEST_CARD: f32 = 320.0;
const CARD_ASPECT: f32 = 0.78;

/// How many cards a row of `width` points holds, and the size of each.
pub fn grid(width: f32) -> (usize, f32, f32) {
    let available = (width - 2.0 * EDGE).max(1.0);
    // Flutter's `SliverGridDelegateWithMaxCrossAxisExtent`.
    let columns = (available / (WIDEST_CARD + GAP)).ceil().max(1.0);
    // A hair under the exact share, so that rounding never wraps the last card.
    let card = ((available - GAP * (columns - 1.0)) / columns).floor();
    (columns as usize, card, (card / CARD_ASPECT).round())
}

/// What is shown above the shelves, if there is any: the app's, so that each
/// outlives this screen.
#[derive(Clone, Default)]
pub(crate) struct Sections {
    pub(crate) hub: Option<Hub>,
    pub(crate) shop: Option<Shop>,
    pub(crate) notify: Option<Notify>,
}

/// The screen. `open` is told which score was pressed; `sections` are shown
/// above the shelves.
pub(crate) fn library_view(
    instrument: Signal<Instrument>,
    sections: Sections,
    open: impl Fn(&'static Entry) + 'static,
) -> AnyElement {
    let width = signal(0.0_f32);
    let open: Rc<dyn Fn(&'static Entry)> = Rc::new(open);
    view()
        .test_id(LIBRARY_TEST_ID)
        .flex_1()
        .flex_col()
        .bg(c(theme::BACKGROUND))
        .child(app_bar(instrument))
        .child(
            // Beside the camera when the phone lies on its side, the page is
            // inset; what is measured is what is left.
            view().flex_1().pl_safe_area().pr_safe_area().child(
                view()
                    .flex_1()
                    .on_layout(move |frame: &Bounds<Points>| width.set(frame.size.width.0))
                    .child(
                        scroll()
                            .test_id(LIBRARY_SCROLL_TEST_ID)
                            .flex_1()
                            .child(dynamic(move || {
                                let width = width.get();
                                if width <= 0.0 {
                                    return view().into_element();
                                }
                                shelves(width, instrument.get(), &sections, &open)
                            })),
                    ),
            ),
        )
        .into_element()
}

fn app_bar(instrument: Signal<Instrument>) -> impl IntoElement {
    view()
        .bg(c(theme::SURFACE_LOWEST))
        .pt_safe_area()
        .child(
            view()
                .h(px(56.0))
                .pl_safe_area_plus(px(16.0))
                .pr_safe_area_plus(px(16.0))
                .justify_center()
                .child(
                    text("Cymbra — Score Library")
                        .text_size(px(22.0))
                        .text_color(c(theme::ON_SURFACE)),
                ),
        )
        .child(
            view()
                .h(px(54.0))
                .pl_safe_area_plus(px(16.0))
                .pr_safe_area_plus(px(16.0))
                .pb(px(10.0))
                .flex_row()
                .items_center()
                .child(
                    view()
                        .flex_row()
                        .rounded_full()
                        .overflow_hidden()
                        .border(px(1.0))
                        .border_color(c(theme::OUTLINE))
                        .child(segment(instrument, Instrument::Keyboard))
                        .child(segment(instrument, Instrument::Percussion)),
                ),
        )
}

/// One half of the instrument switch.
fn segment(chosen: Signal<Instrument>, instrument: Instrument) -> impl IntoElement {
    view()
        .test_id(instrument_test_id(instrument))
        .cursor_pointer()
        .on_press(move |_: &()| chosen.set(instrument))
        .child(dynamic(move || {
            let on = chosen.get() == instrument;
            view()
                .px(px(18.0))
                .py(px(8.0))
                .bg(c(if on {
                    theme::PRIMARY_CONTAINER
                } else {
                    theme::SURFACE_HIGH
                }))
                .child(
                    text(instrument.label())
                        .text_size(px(14.0))
                        .font_weight(FontWeight::MEDIUM)
                        .text_color(c(if on {
                            theme::ON_SURFACE
                        } else {
                            theme::ON_SURFACE_VARIANT
                        })),
                )
        }))
}

/// A header and a grid of cards per level that has scores for `instrument`.
fn shelves(
    width: f32,
    instrument: Instrument,
    sections: &Sections,
    open: &Rc<dyn Fn(&'static Entry)>,
) -> AnyElement {
    let (_, card_w, card_h) = grid(width);
    // The last row ends above the home indicator.
    let mut page = view().flex_col().pb_safe_area_plus(px(24.0));
    if let Some(hub) = &sections.hub {
        page = page.child(hub_view(hub));
    }
    if let Some(shop) = &sections.shop {
        page = page.child(shop_view(shop));
    }
    if let Some(notify) = &sections.notify {
        page = page.child(notify_view(notify));
    }
    for level in Level::ALL {
        let entries: Vec<&'static Entry> = BUNDLED
            .iter()
            .filter(|entry| entry.level == level && entry.instrument == instrument)
            .collect();
        if entries.is_empty() {
            continue;
        }
        let mut row = view()
            .flex_row()
            .flex_wrap()
            .px(px(EDGE))
            .gap_x(px(GAP))
            .gap_y(px(GAP));
        for entry in entries {
            row = row.child(card(entry, card_w, card_h, open.clone()));
        }
        page = page
            .child(
                view().px(px(16.0)).pt(px(20.0)).pb(px(8.0)).child(
                    text(level.label())
                        .text_size(px(15.0))
                        .font_weight(FontWeight::EXTRA_BOLD)
                        .letter_spacing(px(0.5))
                        .text_color(c(theme::PRIMARY)),
                ),
            )
            .child(row);
    }
    page.into_element()
}

fn card(
    entry: &'static Entry,
    w: f32,
    h: f32,
    open: Rc<dyn Fn(&'static Entry)>,
) -> impl IntoElement {
    let cover_h = (w * 11.0 / 16.0).round();
    let mut words = view()
        .flex_1()
        .flex_col()
        .px(px(14.0))
        .py(px(12.0))
        .gap_y(px(4.0))
        .child(
            text(entry.title)
                .text_size(px(16.0))
                .font_weight(FontWeight::BOLD)
                .number_of_lines(2)
                .text_color(c(theme::ON_SURFACE)),
        )
        .child(
            text(entry.composer)
                .text_size(px(13.0))
                .number_of_lines(1)
                .text_color(c(theme::ON_SURFACE_VARIANT)),
        );
    if entry.instrument == Instrument::Percussion {
        words = words.child(
            text("♪ Drums")
                .text_size(px(11.0))
                .text_color(c(theme::OUTLINE)),
        );
    }
    view()
        .test_id(&card_test_id(entry.id))
        .w(px(w))
        .h(px(h))
        .rounded(px(18.0))
        .overflow_hidden()
        .bg(c(theme::SURFACE_LOW))
        .cursor_pointer()
        .on_press(move |_: &()| open(entry))
        .child(
            view()
                .w(px(w))
                .h(px(cover_h))
                .child(canvas(cover_art(entry, w, cover_h)).w(px(w)).h(px(cover_h)))
                .child(
                    view()
                        .absolute()
                        .top(px(10.0))
                        .left(px(10.0))
                        .child(badge(entry.level)),
                ),
        )
        .child(words)
}

/// The level, in its colour: a tinted pill with a border.
pub(crate) fn badge(level: Level) -> impl IntoElement {
    view()
        .px(px(10.0))
        .py(px(4.0))
        .rounded(px(8.0))
        .bg(ca(level.color(), 0.22))
        .border(px(1.0))
        .border_color(ca(level.color(), 0.6))
        .child(
            text(level.label().to_uppercase())
                .text_size(px(10.0))
                .font_weight(FontWeight::EXTRA_BOLD)
                .letter_spacing(px(0.5))
                .text_color(c(level.color())),
        )
}

/// A card's cover, as the app's `_CoverPainter` draws it for a score with no
/// catalogue facets: a gradient, four soft discs, a wave (three for an advanced
/// score), small notes above it and a large one in the middle.
pub(crate) fn cover_art(entry: &Entry, w: f32, h: f32) -> Painter {
    let cover = &entry.cover;
    let busy = f32::from(entry.level.intensity());
    let corner = |x: f32, y: f32| point(px(x), px(y));

    let gradient = CanvasGradient::linear(corner(0.0, 0.0), corner(w, h))
        .add_color_stop(Percentage(0.0), c(cover.dark))
        .add_color_stop(Percentage(1.0), c(cover.accent));
    let mut p = Painter::new()
        .fill_style(gradient)
        .fill_rect(0.0, 0.0, w, h);

    // The app blurs its discs (sigma 18); a radial fade says the same thing.
    const BLUR: f32 = 18.0;
    for [x, y, r, a] in cover.blobs {
        let (cx, cy) = (x * w, y * h);
        let radius = w.min(h) * (0.18 + 0.22 * r);
        let (alpha, outer) = (0.05 + 0.06 * a, radius + 1.5 * BLUR);
        let soft = CanvasGradient::radial(corner(cx, cy), px(0.0), corner(cx, cy), px(outer))
            .add_color_stop(Percentage(0.0), ca(theme::WHITE, alpha))
            .add_color_stop(
                Percentage(((radius - BLUR) / outer).max(0.0)),
                ca(theme::WHITE, alpha),
            )
            .add_color_stop(Percentage(1.0), ca(theme::WHITE, 0.0));
        p = p
            .fill_style(soft)
            .begin_path()
            .arc(cx, cy, outer, 0.0_f32, TAU)
            .fill();
    }

    let base = h * (0.55 + 0.18 * cover.wave[0]);
    let phase = TAU * cover.wave[1];
    let (freq, amp) = (2.0 + busy, h * (0.05 + 0.035 * busy) * (1.0 + 0.15 * busy));
    p = wave(
        p,
        w,
        (base, amp, freq, phase),
        (0.16 + 0.05 * busy, 2.0 + 0.4 * busy),
    );
    if entry.level == Level::Advanced {
        p = wave(
            p,
            w,
            (base, amp * 0.55, freq * 2.0, phase + 1.0),
            (0.17, 1.3),
        );
        p = wave(
            p,
            w,
            (base, amp * 0.3, freq * 3.0, phase + 2.2),
            (0.09, 1.0),
        );
    }

    p = p
        .text_align(CanvasTextAlign::Center)
        .text_baseline(CanvasTextBaseline::Middle);
    let glyph = if entry.level == Level::Beginner {
        "♪"
    } else {
        "♫"
    };
    let count = cover.notes.len() as f32;
    for (i, [jitter, y, size, opacity]) in cover.notes.iter().enumerate() {
        let along = if count <= 1.0 {
            0.5
        } else {
            (i as f32 + 0.5) / count
        };
        let x = w * (0.14 + 0.72 * along) + (jitter - 0.5) * 0.05 * w;
        let y = base - amp - h * (0.12 + 0.10 * y);
        p = p
            .fill_color(ca(theme::WHITE, 0.18 + 0.08 * opacity))
            .font(&format!("{}px system-ui", 14.0 + 5.0 * size))
            .fill_text(glyph, x, y);
    }
    p.fill_color(ca(theme::WHITE, 0.18))
        .font("60px system-ui")
        .fill_text("♪", w / 2.0, h / 2.0)
}

/// A sine across the cover, sampled every 6 points.
fn wave(
    p: Painter,
    w: f32,
    (base, amp, freq, phase): (f32, f32, f32, f32),
    (alpha, stroke): (f32, f32),
) -> Painter {
    let at = |x: f32| base + (x / w * TAU * freq + phase).sin() * amp;
    let mut p = p.begin_path().move_to(0.0_f32, at(0.0));
    let mut x = 6.0;
    while x < w {
        p = p.line_to(x, at(x));
        x += 6.0;
    }
    p.line_to(w, at(w))
        .stroke_color(ca(theme::WHITE, alpha))
        .line_width(stroke)
        .stroke()
}

#[cfg(test)]
mod tests {
    use nsh_core::canvas::CanvasOp;

    use super::*;

    #[test]
    fn the_grid_is_the_app_s() {
        // The app's own example: 1024 points wide, three cards of 320 by 410.
        assert_eq!(grid(1024.0), (3, 320.0, 410.0));
        // A phone held upright: one card across.
        let (columns, card, _) = grid(360.0);
        assert_eq!((columns, card), (1, 328.0));
        // Never wider than the app allows.
        for width in [320.0, 700.0, 820.0, 1180.0, 1366.0, 1920.0] {
            let (columns, card, _) = grid(width);
            assert!(card <= WIDEST_CARD + GAP, "{width}: {card}");
            let used = card * columns as f32 + GAP * (columns as f32 - 1.0);
            assert!(used <= width - 2.0 * EDGE, "{width}: {used}");
        }
    }

    #[test]
    fn a_cover_is_a_gradient_with_its_wave_and_notes() {
        let ode = crate::catalog::entry("ode-to-joy").expect("bundled");
        let ops = cover_art(ode, 320.0, 220.0).finish().ops;
        let texts = ops
            .iter()
            .filter(|op| matches!(op, CanvasOp::FillText { .. }))
            .count();
        // One small note for a beginner's score, and the large one.
        assert_eq!(texts, 2);

        let prelude = crate::catalog::entry("prelude-e-minor").expect("bundled");
        let ops = cover_art(prelude, 320.0, 220.0).finish().ops;
        let texts = ops
            .iter()
            .filter(|op| matches!(op, CanvasOp::FillText { .. }))
            .count();
        assert_eq!(texts, 4);
    }
}
