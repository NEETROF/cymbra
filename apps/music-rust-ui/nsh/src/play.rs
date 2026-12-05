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

//! The play screen: a score that waits for the keyboard.
//!
//! ```text
//! ┌ status: the keyboard heard, the step waited on, the wrong notes, Restart ┐
//! ├───────────────────────────────────────────────────────────────────────────┤
//! │ scroll view                                                               │
//! │   canvas — the score, drawn once per width                                │
//! │   canvas — on top: the cursor and the heads still to strike, redrawn at   │
//! │            every key                                                      │
//! └───────────────────────────────────────────────────────────────────────────┘
//! ```
//!
//! As in the render screen, nothing musical is decided here: which notes are
//! expected, where they are and what a key does all come from `music-ui-play`.
//! This file wires three sources of keys (a real keyboard, a demo that plays the
//! score by itself, a test) to that game, and the game to two canvases.

use std::cell::Cell;
use std::rc::Rc;
use std::time::Duration;

use music_ui_paint::Tone;
use music_ui_play::{Engraving, Hands, KeyEvent, Score, WaitMode, note_name};
use nsh_core::canvas::{CanvasTextAlign, CanvasTextBaseline};
use nsh_core::element::desktop::window as app_window;
use nsh_core::prelude::*;

use crate::inbox::{Inbox, Message};
use crate::{
    CANVAS_TEST_ID, FontState, GlyphMode, SCROLL_TEST_ID, bravura, draw, export_png, ink, midi,
    replay, replay_onto,
};

/// Where the keys come from.
#[derive(Clone)]
pub enum Keys {
    /// Every MIDI keyboard connected to the machine.
    Midi,
    /// The same, with the demo already running: the score plays itself at its own
    /// tempo, over and over. What shows the screen working where no keyboard can be
    /// plugged in (a simulator, a desk with no piano on it).
    Demo,
    /// Whoever holds the other end of this inbox: a test.
    From(Inbox),
}

/// A picture of the screen's two canvases to write once a step is reached.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Shot {
    pub path: &'static str,
    /// The step that must be current (0: as soon as the score is drawn).
    pub at_step: usize,
}

/// What the play screen is asked to show.
#[derive(Clone)]
pub struct Play {
    pub score: &'static [u8],
    pub title: &'static str,
    pub mode: GlyphMode,
    pub keys: Keys,
    /// Which hand the score waits for at first; a button changes it.
    pub hands: Hands,
    pub shot: Option<Shot>,
}

impl Default for Play {
    /// Ode to Joy, waiting for the right hand of a MIDI keyboard.
    fn default() -> Self {
        Self {
            score: music_ui_paint::samples::ODE_TO_JOY,
            title: "Ode to Joy",
            mode: GlyphMode::Text,
            keys: Keys::Midi,
            hands: Hands::Right,
            shot: None,
        }
    }
}

/// The `testID` of the canvas drawn over the score: the cursor and the lit heads.
pub const OVERLAY_TEST_ID: &str = "play-overlay";
/// The `testID` of the line naming the keyboard.
pub const KEYBOARD_TEST_ID: &str = "play-keyboard";
/// The `testID` of the line saying where the game is.
pub const PROGRESS_TEST_ID: &str = "play-progress";
/// The `testID` of the Restart button.
pub const RESTART_TEST_ID: &str = "play-restart";
/// The `testID` of the button that starts and stops the demo.
pub const DEMO_TEST_ID: &str = "play-demo";
/// The `testID` of the button that chooses the hand to play.
pub const HANDS_TEST_ID: &str = "play-hands";

/// What is known about the keyboards.
#[derive(Clone, PartialEq, Debug)]
pub(crate) enum Keyboards {
    /// Asked, not answered yet.
    Searching,
    Listening(Vec<String>),
    Unavailable(String),
}

impl Keyboards {
    fn describe(&self) -> String {
        match self {
            Self::Searching => "Looking for a MIDI keyboard…".to_owned(),
            Self::Listening(names) if names.is_empty() => {
                "No MIDI keyboard connected — plug one in".to_owned()
            }
            Self::Listening(names) => format!("Listening to {}", names.join(", ")),
            Self::Unavailable(reason) => format!("No MIDI keyboard: {reason}"),
        }
    }
}

/// Where the game is, in words.
fn describe_progress(game: &WaitMode) -> String {
    let (done, total) = game.progress();
    let wrong = match game.wrong_notes() {
        0 => String::new(),
        1 => " · 1 wrong note".to_owned(),
        n => format!(" · {n} wrong notes"),
    };
    if game.is_finished() {
        return format!("Finished — {total} steps{wrong}");
    }
    let missing: Vec<String> = game.missing().into_iter().map(note_name).collect();
    format!(
        "Step {} of {total} · play {}{wrong}",
        done + 1,
        missing.join(" ")
    )
}

/// What the scroll view holds.
#[derive(Clone, PartialEq)]
enum Page {
    /// Nothing yet: no width measured, or the font not registered.
    Waiting,
    Ready(Rc<Engraving>),
    Message(String),
}

/// The score as each choice of hands plays it: the same page, different steps.
pub(crate) struct Parts {
    both: Score,
    right: Score,
    left: Score,
}

impl Parts {
    pub(crate) fn of(both: Score) -> Self {
        Self {
            right: both.for_hands(Hands::Right),
            left: both.for_hands(Hands::Left),
            both,
        }
    }

    pub(crate) fn played_by(&self, hands: Hands) -> &Score {
        match hands {
            Hands::Both => &self.both,
            Hands::Right => &self.right,
            Hands::Left => &self.left,
        }
    }
}

/// The window, as an app declares it.
pub fn play_window(play: Play) -> impl IntoElement {
    app_window()
        .id("main")
        .content(move || play_view(play.clone()))
}

/// The screen.
pub fn play_view(play: Play) -> AnyElement {
    let Play {
        score,
        title,
        mode,
        keys,
        hands,
        shot,
    } = play;
    let parts = match Score::parse(score) {
        Ok(score) => Rc::new(Parts::of(score)),
        Err(reason) => {
            return view()
                .flex_1()
                .bg(white())
                .p_4()
                .child(
                    text(format!("This score cannot be played: {reason}."))
                        .text_color(ink(Tone::Ink, 1.0)),
                )
                .into_element();
        }
    };

    let width = signal(0.0_f32);
    let viewport = signal(0.0_f32);
    let font = bravura(mode);
    let hands = signal(hands);
    let game = signal(WaitMode::new(
        parts.played_by(hands.get_untracked()).steps(),
    ));
    let keyboards = signal(Keyboards::Searching);
    // Another hand is another list of steps: the game begins again.
    let change_hands = {
        let parts = parts.clone();
        move || {
            let next = hands.get_untracked().next();
            hands.set(next);
            game.set(WaitMode::new(parts.played_by(next).steps()));
        }
    };

    let demo_on = signal(matches!(keys, Keys::Demo));

    let inbox = match keys {
        Keys::From(inbox) => inbox,
        Keys::Midi | Keys::Demo => {
            let inbox = Inbox::new();
            midi::listen(inbox.clone());
            inbox
        }
    };
    // The demo is a task of this effect: turning it off re-runs the effect, which
    // ends the task.
    effect({
        let (parts, inbox) = (parts.clone(), inbox.clone());
        move || {
            if demo_on.get() {
                let _demo = spawn(demo(parts.clone(), hands, game, inbox.clone()));
            }
        }
    });
    let _keys = spawn(async move {
        loop {
            for message in inbox.next().await {
                match message {
                    Message::Key(KeyEvent::Down { pitch, .. }) => game.update(|game| {
                        game.note_on(pitch);
                    }),
                    // Wait mode asks for attacks; how long a key is held is not
                    // its business.
                    Message::Key(KeyEvent::Up { .. }) => {}
                    Message::Keyboards(names) => keyboards.set(Keyboards::Listening(names)),
                    Message::Unavailable(reason) => keyboards.set(Keyboards::Unavailable(reason)),
                    // This screen has no clock: the score waits.
                    Message::Tick(_) => {}
                }
            }
        }
    });

    let page = computed({
        let parts = parts.clone();
        move || {
            let width = width.get();
            if width <= 0.0 {
                return Page::Waiting;
            }
            match font.get() {
                FontState::Pending => return Page::Waiting,
                FontState::Failed(reason) => {
                    return Page::Message(format!("Bravura could not be registered: {reason}"));
                }
                FontState::NotNeeded | FontState::Ready => {}
            }
            match parts.played_by(hands.get()).engrave(f64::from(width)) {
                Ok(engraving) => Page::Ready(Rc::new(match mode {
                    GlyphMode::Text => engraving,
                    GlyphMode::Outline => engraving.with_outlined_glyphs(),
                })),
                Err(reason) => Page::Message(format!("This score cannot be drawn: {reason}.")),
            }
        }
    });

    // Keep the system being played in view: a third of the way down when the page
    // is taller than the window. A memo, so that the scroll view is told once per
    // system and not once per key.
    let scroller = element_ref();
    let target = computed(move || {
        let Page::Ready(engraving) = page.get() else {
            return None;
        };
        let step = game.with(WaitMode::current)?;
        let mark = engraving.marks.get(step)?;
        let (viewport, height) = (viewport.get(), engraving.painted.height as f32);
        if viewport <= 0.0 || height <= viewport {
            return None;
        }
        let (top, bottom) = (mark.top as f32, mark.bottom as f32);
        let above = ((viewport - (bottom - top)) / 3.0).max(0.0);
        Some((top - above).clamp(0.0, height - viewport))
    });
    effect(move || {
        if let Some(y) = target.get() {
            scroller.scroll_to(point(px(0.0), px(y)), true);
        }
    });

    if let Some(shot) = shot {
        let taken = Rc::new(Cell::new(false));
        effect(move || {
            let Page::Ready(engraving) = page.get() else {
                return;
            };
            let (current, missing) = game.with(|game| (game.current(), game.missing()));
            if taken.get() || game.with(|game| game.progress().0) < shot.at_step {
                return;
            }
            taken.set(true);
            let (w, h) = (
                engraving.painted.width as f32,
                engraving.painted.height as f32,
            );
            let picture = Painter::new().fill_color(white()).fill_rect(0.0, 0.0, w, h);
            let picture = replay_onto(picture, &engraving.painted);
            let picture = overlay_onto(picture, &engraving, current, &missing);
            let _export = spawn(export_png(picture, (w, h), shot.path));
        });
    }

    view()
        .flex_1()
        .flex_col()
        .bg(white())
        .pt_safe_area()
        .child(status_bar(
            title,
            keyboards,
            game,
            demo_on,
            hands,
            change_hands,
        ))
        .child(
            view()
                .flex_1()
                .on_layout(move |frame: &Bounds<Points>| {
                    width.set(frame.size.width.0);
                    viewport.set(frame.size.height.0);
                })
                .child(
                    scroll()
                        .element_ref(&scroller)
                        .test_id(SCROLL_TEST_ID)
                        .flex_1()
                        .child(dynamic(move || match page.get() {
                            Page::Waiting => view().into_element(),
                            Page::Message(message) => view()
                                .p_4()
                                .child(text(message).text_color(ink(Tone::Ink, 1.0)))
                                .into_element(),
                            Page::Ready(engraving) => sheet(engraving, game),
                        })),
                ),
        )
        .into_element()
}

/// The score and, exactly over it, the cursor.
fn sheet(engraving: Rc<Engraving>, game: Signal<WaitMode>) -> AnyElement {
    let (w, h) = (
        px(engraving.painted.width as f32),
        px(engraving.painted.height as f32),
    );
    let score = canvas(replay(&engraving.painted))
        .test_id(CANVAS_TEST_ID)
        .w(w)
        .h(h);
    let cursor = canvas(move || {
        let (current, missing) = game.with(|game| (game.current(), game.missing()));
        overlay_onto(Painter::new(), &engraving, current, &missing)
    })
    .test_id(OVERLAY_TEST_ID)
    .absolute()
    .top(px(0.0))
    .left(px(0.0))
    .w(w)
    .h(h);
    view().w(w).h(h).child(score).child(cursor).into_element()
}

/// The cursor band of step `current` and its heads still to strike, in the accent
/// ink. Nothing once the piece is finished.
fn overlay_onto(
    p: Painter,
    engraving: &Engraving,
    current: Option<usize>,
    missing: &[u8],
) -> Painter {
    let mut p = p
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    let Some((step, mark)) = current.and_then(|step| Some((step, engraving.marks.get(step)?)))
    else {
        return p;
    };
    p = p.fill_color(ink(Tone::Accent, 0.16)).fill_rect(
        (mark.x - mark.width / 2.0) as f32,
        mark.top as f32,
        mark.width as f32,
        (mark.bottom - mark.top) as f32,
    );
    for op in engraving.highlight(step, missing) {
        p = draw(p, &op, Tone::Accent);
    }
    p
}

/// A small press target in the accent ink.
fn button(label: impl IntoReactive<SharedString>, test_id: &'static str) -> View {
    view()
        .test_id(test_id)
        .px_3()
        .py_1()
        .rounded_md()
        .bg(ink(Tone::Accent, 0.12))
        .child(text(label).text_color(ink(Tone::Accent, 1.0)).text_sm())
}

fn status_bar(
    title: &'static str,
    keyboards: Signal<Keyboards>,
    game: Signal<WaitMode>,
    demo_on: Signal<bool>,
    hands: Signal<Hands>,
    change_hands: impl Fn() + 'static,
) -> impl IntoElement {
    let muted = ink(Tone::Muted, 1.0);
    view()
        .flex_row()
        .flex_wrap()
        .items_center()
        .gap_x(px(16.0))
        .gap_y(px(4.0))
        .px_4()
        .py_2()
        .border_b_1()
        .border_color(ink(Tone::Muted, 0.3))
        .child(
            text(title)
                .text_color(ink(Tone::Ink, 1.0))
                .font_weight(FontWeight::SEMIBOLD),
        )
        .child(
            text(move || {
                if demo_on.get() {
                    "Demo — the score plays itself".to_owned()
                } else {
                    keyboards.with(Keyboards::describe)
                }
            })
            .test_id(KEYBOARD_TEST_ID)
            .text_color(muted)
            .text_sm(),
        )
        .child(
            text(move || game.with(describe_progress))
                .test_id(PROGRESS_TEST_ID)
                .text_color(ink(Tone::Ink, 1.0))
                .text_sm()
                .flex_1(),
        )
        .child(
            button(move || hands.get().label(), HANDS_TEST_ID)
                .on_press(move |_: &()| change_hands()),
        )
        .child(
            button(
                move || if demo_on.get() { "Stop demo" } else { "Demo" },
                DEMO_TEST_ID,
            )
            .on_press(move |_: &()| demo_on.update(|on| *on = !*on)),
        )
        .child(
            button("Restart", RESTART_TEST_ID)
                .on_press(move |_: &()| game.update(WaitMode::restart)),
        )
}

/// Play the score to the game through `inbox`, at the score's tempo, for ever:
/// strike what the game waits for, wait for the next step's time, start again at
/// the end. It reads the game instead of counting on its own, so it picks up from
/// wherever the player was, and Restart works during a demo too.
async fn demo(parts: Rc<Parts>, hands: Signal<Hands>, game: Signal<WaitMode>, inbox: Inbox) {
    const BEFORE_STARTING: Duration = Duration::from_millis(800);
    const AFTER_THE_END: Duration = Duration::from_millis(2500);
    /// A grace note's step is a few milliseconds long; give the eye a chance.
    const SHORTEST: u32 = 90;
    /// How long the last step lasts on screen.
    const LAST: u32 = 800;

    timer(BEFORE_STARTING).await;
    loop {
        // Read again at every step: the hand may have changed meanwhile.
        let steps = parts.played_by(hands.get_untracked()).steps();
        let current = game.with_untracked(WaitMode::current);
        let Some((current, step)) = current.and_then(|at| Some((at, steps.get(at)?))) else {
            timer(AFTER_THE_END).await;
            game.update(WaitMode::restart);
            timer(BEFORE_STARTING).await;
            continue;
        };
        inbox.extend(step.pitches.iter().map(|&pitch| {
            Message::Key(KeyEvent::Down {
                pitch,
                velocity: 80,
            })
        }));
        let lasts = steps
            .get(current + 1)
            .map_or(LAST, |next| next.onset_ms - step.onset_ms);
        timer(Duration::from_millis(u64::from(lasts.max(SHORTEST)))).await;
    }
}

#[cfg(test)]
mod tests {
    use music_ui_paint::samples;
    use nsh_core::canvas::CanvasOp;

    use super::*;

    fn game() -> (Score, WaitMode) {
        let score = Score::parse(samples::ODE_TO_JOY).expect("parses");
        let game = WaitMode::new(score.steps());
        (score, game)
    }

    #[test]
    fn the_progress_line_names_the_keys_to_strike_then_counts_the_mistakes() {
        let (score, mut game) = game();
        let total = score.steps().len();
        assert_eq!(
            describe_progress(&game),
            format!("Step 1 of {total} · play C3 G3 E4")
        );
        game.note_on(64);
        game.note_on(61);
        assert_eq!(
            describe_progress(&game),
            format!("Step 1 of {total} · play C3 G3 · 1 wrong note")
        );
        game.note_on(61);
        // The rest of the first chord, then every other step.
        for pitch in game.missing() {
            game.note_on(pitch);
        }
        for step in &score.steps()[1..] {
            for &pitch in &step.pitches {
                game.note_on(pitch);
            }
        }
        assert_eq!(
            describe_progress(&game),
            format!("Finished — {total} steps · 2 wrong notes")
        );
    }

    #[test]
    fn the_keyboard_line_says_what_is_heard() {
        assert_eq!(
            Keyboards::Listening(vec![]).describe(),
            "No MIDI keyboard connected — plug one in"
        );
        assert_eq!(
            Keyboards::Listening(vec!["Roland FP-30".into(), "Launchkey".into()]).describe(),
            "Listening to Roland FP-30, Launchkey"
        );
        assert!(
            Keyboards::Unavailable("nope".into())
                .describe()
                .ends_with("nope")
        );
    }

    /// The overlay of the first step: one translucent band, then one glyph per head
    /// still to strike; nothing at all once the piece is finished.
    #[test]
    fn the_overlay_is_a_band_and_the_heads_still_to_strike() {
        let (score, game) = game();
        let engraving = score.engrave(900.0).expect("engraves");
        let count = |current, missing: &[u8]| {
            let drawing = overlay_onto(Painter::new(), &engraving, current, missing).finish();
            let rects = drawing
                .ops
                .iter()
                .filter(|op| matches!(op, CanvasOp::FillRect { .. }))
                .count();
            let glyphs = drawing
                .ops
                .iter()
                .filter(|op| matches!(op, CanvasOp::FillText { .. }))
                .count();
            (rects, glyphs)
        };
        assert_eq!(count(game.current(), &game.missing()), (1, 3));
        assert_eq!(count(Some(0), &[55]), (1, 1));
        assert_eq!(count(None, &[]), (0, 0));
    }
}
