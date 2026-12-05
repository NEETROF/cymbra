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

//! The settings dialog: the app's `pre_play_setup_modal.dart`, less the choice of
//! a piano sound and of an audio device.
//!
//! It opens by itself when a score is opened, and again from the top bar's
//! settings button. It edits a draft: nothing changes until it is confirmed, and
//! closing it throws the draft away.

use music_ui_play::session::{FASTEST, SLOWEST, SPEED_STEP};
use music_ui_play::{Aid, Hands, KeyboardSize};
use nsh_core::prelude::*;

use crate::catalog::Entry;
use crate::library::badge;
use crate::play::Keyboards;
use crate::settings::{Mode, NotationTheme, ScoreSize, Settings};
use crate::stage::{Icon, icon};
use crate::theme::{self, c, ca};

/// The `testID` of the dialog's card, of its confirm button and of its close button.
pub const SETUP_TEST_ID: &str = "setup";
pub const CONFIRM_TEST_ID: &str = "setup-confirm";
pub const CLOSE_TEST_ID: &str = "setup-close";
pub const METRONOME_TEST_ID: &str = "setup-metronome";
/// The two buttons of "Keyboard display", which only the Staff view has.
pub const KEYBOARD_SHOWN_TEST_ID: &str = "setup-keyboard-shown";
pub const KEYBOARD_HIDDEN_TEST_ID: &str = "setup-keyboard-hidden";
pub const INSTRUMENT_TEST_ID: &str = "setup-instrument";

/// The `testID` of a hand's button.
pub fn hands_test_id(hands: Hands) -> &'static str {
    match hands {
        Hands::Left => "setup-hands-left",
        Hands::Right => "setup-hands-right",
        Hands::Both => "setup-hands-both",
    }
}

/// The `testID` of a level of the reading aid.
pub fn aid_test_id(aid: Aid) -> &'static str {
    match aid {
        Aid::Off => "setup-aid-off",
        Aid::Name => "setup-aid-name",
        Aid::NameAndRhythm => "setup-aid-rhythm",
    }
}

/// The `testID` of a stop of the tempo slider: 0 is the slowest.
pub fn speed_test_id(stop: usize) -> String {
    format!("setup-speed-{stop}")
}

pub fn keyboard_test_id(size: KeyboardSize) -> String {
    format!("setup-keyboard-{}", size.label().to_lowercase())
}

pub fn score_size_test_id(size: ScoreSize) -> String {
    format!("setup-size-{}", size.label().to_lowercase())
}

pub fn theme_test_id(theme: NotationTheme) -> String {
    format!("setup-theme-{}", theme.label().to_lowercase())
}

/// What the dialog says about the score.
#[derive(Clone, PartialEq, Debug)]
pub(crate) struct Facts {
    pub key: &'static str,
    pub time: String,
    pub bpm: u16,
    /// A score for one hand is not asked which hand to play.
    pub two_hands: bool,
}

/// How many stops the tempo slider has.
pub(crate) fn speed_stops() -> usize {
    ((FASTEST - SLOWEST) / SPEED_STEP).round() as usize + 1
}

fn speed_of(stop: usize) -> f64 {
    SLOWEST + SPEED_STEP * stop as f64
}

fn stop_of(speed: f64) -> usize {
    ((speed - SLOWEST) / SPEED_STEP).round().max(0.0) as usize
}

/// The dialog, over everything. `confirm` keeps the draft, `cancel` drops it.
#[allow(clippy::too_many_arguments)]
pub(crate) fn setup_dialog(
    entry: &'static Entry,
    facts: Facts,
    draft: Signal<Settings>,
    keyboards: Signal<Keyboards>,
    in_game: bool,
    // The view on screen, which decides what there is to set.
    mode: Mode,
    window_height: f32,
    confirm: impl Fn() + 'static,
    cancel: impl Fn() + 'static,
) -> AnyElement {
    // The app's rule: at most 92% of the height.
    let height = if window_height > 0.0 {
        (window_height * 0.92).min(720.0)
    } else {
        600.0
    };
    let bpm = facts.bpm;

    let mut body = view().flex_col().gap_y(px(8.0)).pb(px(8.0));
    if facts.two_hands {
        body = body.child(section("Play with")).child(
            row()
                .child(choice(
                    draft,
                    hands_test_id(Hands::Left),
                    "Left",
                    Hands::Left,
                    |s| s.hands,
                    |s, v| s.hands = v,
                ))
                .child(choice(
                    draft,
                    hands_test_id(Hands::Right),
                    "Right",
                    Hands::Right,
                    |s| s.hands,
                    |s, v| s.hands = v,
                ))
                .child(choice(
                    draft,
                    hands_test_id(Hands::Both),
                    "Both",
                    Hands::Both,
                    |s| s.hands,
                    |s, v| s.hands = v,
                )),
        );
    }
    body = body
        .child(switch_row(
            draft,
            METRONOME_TEST_ID,
            "Metronome",
            "A click on every beat.",
            |s| s.metronome,
            |s| s.metronome = !s.metronome,
        ))
        .child(section("Tempo"))
        .child(
            view()
                .flex_row()
                .items_center()
                .gap_x(px(12.0))
                .child(
                    view()
                        .flex_1()
                        .flex_row()
                        .children((0..speed_stops()).map(|stop| speed_stop(draft, stop))),
                )
                .child(
                    view()
                        .w(px(92.0))
                        .items_center()
                        .py(px(6.0))
                        .rounded(px(8.0))
                        .bg(c(theme::SURFACE_HIGH))
                        .child(
                            text(move || {
                                format!("{} BPM", (f64::from(bpm) * draft.get().speed).round())
                            })
                            .text_size(px(15.0))
                            .font_weight(FontWeight::BOLD)
                            .text_color(c(theme::ON_SURFACE)),
                        )
                        .child(
                            text(move || format!("{:.2}×", draft.get().speed))
                                .text_size(px(12.0))
                                .text_color(c(theme::ON_SURFACE_VARIANT)),
                        ),
                ),
        )
        .child(section("Note names"))
        .child(
            text("Shown while the score waits for you to play the note.")
                .text_size(px(12.0))
                .text_color(c(theme::ON_SURFACE_VARIANT)),
        )
        .child(row().children(Aid::ALL.map(|aid| {
            choice(
                draft,
                aid_test_id(aid),
                aid.label(),
                aid,
                |s| s.aid,
                |s, v| s.aid = v,
            )
        })))
        .child(switch_row(
            draft,
            INSTRUMENT_TEST_ID,
            "My instrument makes its own sound",
            "The app stops doubling the notes you play on it.",
            |s| s.instrument_sounds_itself,
            |s| s.instrument_sounds_itself = !s.instrument_sounds_itself,
        ))
        .child(section("Keyboard size"))
        .child(row().children(KeyboardSize::ALL.map(|size| {
            choice(
                draft,
                &keyboard_test_id(size),
                size.label(),
                size,
                |s| s.keyboard,
                |s, v| s.keyboard = v,
            )
        })));
    if mode == Mode::Staff {
        // Only the Staff view can do without its keyboard.
        body = body.child(section("Keyboard display")).child(
            row()
                .child(choice(
                    draft,
                    KEYBOARD_SHOWN_TEST_ID,
                    "Shown",
                    true,
                    |s| s.keyboard_visible,
                    |s, v| s.keyboard_visible = v,
                ))
                .child(choice(
                    draft,
                    KEYBOARD_HIDDEN_TEST_ID,
                    "Hidden",
                    false,
                    |s| s.keyboard_visible,
                    |s, v| s.keyboard_visible = v,
                )),
        );
    }
    body = body
        .child(section("Score size"))
        .child(row().children(ScoreSize::ALL.map(|size| {
            choice(
                draft,
                &score_size_test_id(size),
                size.label(),
                size,
                |s| s.score_size,
                |s, v| s.score_size = v,
            )
        })))
        .child(section("Score theme"))
        .child(row().children(NotationTheme::ALL.map(|look| {
            choice(
                draft,
                &theme_test_id(look),
                look.label(),
                look,
                |s| s.theme,
                |s, v| s.theme = v,
            )
        })))
        .child(section("MIDI device"))
        .child(
            text(move || match keyboards.get() {
                Keyboards::Searching => "Looking for a MIDI keyboard…".to_owned(),
                Keyboards::Listening(names) if !names.is_empty() => names.join(", "),
                Keyboards::Listening(_) => "No device detected".to_owned(),
                Keyboards::Unavailable(reason) => format!("No device detected ({reason})"),
            })
            .text_size(px(14.0))
            .text_color(c(theme::ON_SURFACE)),
        );

    view()
        .absolute()
        .inset(px(0.0))
        .items_center()
        .justify_center()
        .pt_safe_area_plus(px(16.0))
        .pr_safe_area_plus(px(16.0))
        .pb_safe_area_plus(px(16.0))
        .pl_safe_area_plus(px(16.0))
        .bg(ca(0x000000, 0.55))
        .child(
            view()
                .test_id(SETUP_TEST_ID)
                .w_full()
                .max_w(px(460.0))
                .h(px(height))
                .flex_col()
                .gap_y(px(12.0))
                .px(px(20.0))
                .py(px(16.0))
                .rounded(px(16.0))
                .bg(c(theme::SURFACE_LOW))
                .border(px(1.0))
                .border_color(c(theme::OUTLINE_VARIANT))
                .child(
                    view()
                        .flex_row()
                        .gap_x(px(12.0))
                        .child(
                            view()
                                .flex_1()
                                .flex_col()
                                .gap_y(px(4.0))
                                .child(
                                    text(entry.title)
                                        .text_size(px(20.0))
                                        .font_weight(FontWeight::BOLD)
                                        .number_of_lines(2)
                                        .text_color(c(theme::ON_SURFACE)),
                                )
                                .child(
                                    text(entry.composer)
                                        .text_size(px(14.0))
                                        .text_color(c(theme::ON_SURFACE_VARIANT)),
                                )
                                .child(view().flex_row().pt(px(2.0)).child(badge(entry.level))),
                        )
                        .child(
                            view()
                                .test_id(CLOSE_TEST_ID)
                                .p(px(6.0))
                                .cursor_pointer()
                                .on_press(move |_: &()| cancel())
                                .child(icon(Icon::Close, 22.0, c(theme::ON_SURFACE_VARIANT))),
                        ),
                )
                .child(
                    row()
                        .child(fact(format!("Key · {}", facts.key)))
                        .child(fact(format!("Time · {}", facts.time)))
                        .child(fact(format!("Tempo: {}", facts.bpm))),
                )
                .child(scroll().flex_1().child(body))
                .child(
                    view()
                        .test_id(CONFIRM_TEST_ID)
                        .h(px(48.0))
                        .items_center()
                        .justify_center()
                        .rounded_full()
                        .bg(c(theme::PRIMARY_CONTAINER))
                        .cursor_pointer()
                        .on_press(move |_: &()| confirm())
                        .child(
                            text(if in_game { "Apply" } else { "Play" })
                                .text_size(px(15.0))
                                .font_weight(FontWeight::BOLD)
                                .text_color(c(theme::WHITE)),
                        ),
                ),
        )
        .into_element()
}

fn row() -> View {
    view().flex_row().gap_x(px(8.0))
}

/// A fact about the score, in a chip.
fn fact(label: String) -> impl IntoElement {
    view()
        .px(px(10.0))
        .py(px(6.0))
        .rounded(px(8.0))
        .bg(c(theme::SURFACE_HIGH))
        .child(
            text(label)
                .text_size(px(13.0))
                .text_color(c(theme::ON_SURFACE)),
        )
}

/// The title of a group of settings.
fn section(title: &'static str) -> impl IntoElement {
    text(title)
        .text_size(px(12.0))
        .font_weight(FontWeight::BOLD)
        .letter_spacing(px(0.4))
        .pt(px(8.0))
        .text_color(c(theme::ON_SURFACE_VARIANT))
}

/// One of several values to pick: a button as wide as its neighbours, outlined in
/// green when it is the one chosen.
fn choice<T: Copy + PartialEq + 'static>(
    draft: Signal<Settings>,
    test_id: &str,
    label: &'static str,
    value: T,
    get: fn(&Settings) -> T,
    set: fn(&mut Settings, T),
) -> View {
    let chosen = move || draft.with(|settings| get(settings) == value);
    view()
        .test_id(test_id)
        .flex_1()
        .min_h(px(44.0))
        .items_center()
        .justify_center()
        .rounded(px(10.0))
        .border(px(1.0))
        .border_color(move || {
            c(if chosen() {
                theme::TERTIARY
            } else {
                theme::OUTLINE_VARIANT
            })
        })
        .bg(move || ca(theme::TERTIARY, if chosen() { 0.22 } else { 0.0 }))
        .cursor_pointer()
        .on_press(move |_: &()| draft.update(|settings| set(settings, value)))
        .child(
            text(label)
                .text_size(px(14.0))
                .font_weight(FontWeight::SEMIBOLD)
                .text_color(move || {
                    c(if chosen() {
                        theme::ON_SURFACE
                    } else {
                        theme::ON_SURFACE_VARIANT
                    })
                }),
        )
}

/// A setting that is on or off: its name, what it does, and a switch.
fn switch_row(
    draft: Signal<Settings>,
    test_id: &'static str,
    title: &'static str,
    caption: &'static str,
    get: fn(&Settings) -> bool,
    flip: fn(&mut Settings),
) -> impl IntoElement {
    let on = move || draft.with(get);
    view()
        .test_id(test_id)
        .flex_row()
        .items_center()
        .gap_x(px(12.0))
        .pt(px(8.0))
        .cursor_pointer()
        .on_press(move |_: &()| draft.update(flip))
        .child(
            view()
                .flex_1()
                .flex_col()
                .gap_y(px(2.0))
                .child(
                    text(title)
                        .text_size(px(15.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(c(theme::ON_SURFACE)),
                )
                .child(
                    text(caption)
                        .text_size(px(12.0))
                        .text_color(c(theme::ON_SURFACE_VARIANT)),
                ),
        )
        .child(
            view()
                .w(px(48.0))
                .h(px(28.0))
                .flex_row()
                .items_center()
                .px(px(3.0))
                .rounded_full()
                .bg(move || {
                    c(if on() {
                        theme::TERTIARY
                    } else {
                        theme::OUTLINE_VARIANT
                    })
                })
                // The thumb is pushed to the right by a spacer that is there only
                // when the switch is on.
                .child(dynamic(move || on().then(|| view().flex_1())))
                .child(
                    view()
                        .w(px(22.0))
                        .h(px(22.0))
                        .rounded_full()
                        .bg(c(theme::WHITE)),
                ),
        )
}

/// A stop of the tempo slider: the line through it, filled up to the stop chosen,
/// and the thumb if it is that one.
fn speed_stop(draft: Signal<Settings>, stop: usize) -> impl IntoElement {
    let line = |filled: bool| {
        view().flex_1().h(px(4.0)).bg(c(if filled {
            theme::PRIMARY
        } else {
            theme::SURFACE_HIGH
        }))
    };
    view()
        .test_id(&speed_test_id(stop))
        .flex_1()
        .h(px(40.0))
        .flex_row()
        .items_center()
        .cursor_pointer()
        .on_press(move |_: &()| draft.update(|settings| settings.speed = speed_of(stop)))
        .child(dynamic(move || {
            let chosen = stop_of(draft.get().speed);
            let size = if stop == chosen { 20.0 } else { 6.0 };
            view()
                .flex_1()
                .flex_row()
                .items_center()
                .child(line(stop <= chosen))
                .child(
                    view()
                        .w(px(size))
                        .h(px(size))
                        .rounded_full()
                        .bg(c(if stop <= chosen {
                            theme::PRIMARY
                        } else {
                            theme::OUTLINE
                        })),
                )
                .child(line(stop < chosen))
        }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_tempo_slider_runs_from_a_quarter_to_twice_the_tempo() {
        assert_eq!(speed_stops(), 8);
        assert_eq!(speed_of(0), 0.25);
        assert_eq!(speed_of(3), 1.0);
        assert_eq!(speed_of(7), 2.0);
        for stop in 0..speed_stops() {
            assert_eq!(stop_of(speed_of(stop)), stop);
        }
    }

    #[test]
    fn every_setting_has_its_own_test_id() {
        assert_eq!(keyboard_test_id(KeyboardSize::Auto), "setup-keyboard-auto");
        assert_eq!(keyboard_test_id(KeyboardSize::Keys88), "setup-keyboard-88");
        assert_eq!(score_size_test_id(ScoreSize::Large), "setup-size-large");
        assert_eq!(theme_test_id(NotationTheme::Paper), "setup-theme-paper");
        assert_eq!(speed_test_id(3), "setup-speed-3");
    }
}
