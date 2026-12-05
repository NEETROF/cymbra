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

//! The play screen on nsh's headless driver, played through the same inbox a MIDI
//! keyboard fills — from the test's thread, as CoreMIDI fills it from its own.
//!
//! What this can see: that a key reaches the game and the game reaches the screen
//! (the progress line), that the cursor's canvas lies exactly over the score's, and
//! that the page follows the music. What it cannot see is the colour of a note
//! head; the overlay's contents are checked on recorded canvas operations in
//! `src/play.rs`.

use std::sync::OnceLock;

use music_ui_nsh::inbox::{Inbox, Message};
use music_ui_nsh::play::{
    DEMO_TEST_ID, HANDS_TEST_ID, KEYBOARD_TEST_ID, Keys, OVERLAY_TEST_ID, PROGRESS_TEST_ID, Play,
    RESTART_TEST_ID, play_window,
};
use music_ui_nsh::{CANVAS_TEST_ID, GlyphMode};
use music_ui_paint::samples;
use music_ui_play::{Hands, KeyEvent, Score};
use nsh_core::element::Root;
use nsh_core::prelude::*;
use nsh_engine::EngineConfig;
use nsh_testing::Headless;

/// One root component and one inbox per test: tests run side by side in one
/// process, and a root is mounted by type, with no arguments.
macro_rules! screen {
    ($root:ident, $inbox:ident, $score:expr) => {
        screen!($root, $inbox, $score, Hands::Both);
    };
    ($root:ident, $inbox:ident, $score:expr, $hands:expr) => {
        static $inbox: OnceLock<Inbox> = OnceLock::new();

        #[component]
        fn $root() -> impl IntoElement {
            play_window(Play {
                score: $score,
                title: "Test piece",
                mode: GlyphMode::Outline,
                keys: Keys::From($inbox.get_or_init(Inbox::new).clone()),
                hands: $hands,
                shot: None,
            })
        }
    };
}

screen!(Keyboard, KEYBOARD, samples::ODE_TO_JOY);
screen!(Geometry, GEOMETRY, samples::ODE_TO_JOY);
screen!(Following, FOLLOWING, samples::ODE_TO_JOY);
screen!(Names, NAMES, samples::ODE_TO_JOY);
screen!(Demo, DEMO, samples::ODE_TO_JOY);
screen!(RightHand, RIGHT_HAND, samples::ODE_TO_JOY, Hands::Right);
screen!(Drums, DRUMS, samples::ROCK_BASIQUE);

fn start<C: Component>() -> Headless
where
    C::Props: Default,
{
    Headless::start(EngineConfig::new(Root::of::<C>())).expect("the headless engine starts")
}

fn strike(inbox: &OnceLock<Inbox>, pitches: &[u8]) {
    inbox
        .get()
        .expect("the screen is mounted")
        .extend(pitches.iter().map(|&pitch| {
            Message::Key(KeyEvent::Down {
                pitch,
                velocity: 80,
            })
        }));
}

fn bounds(app: &Headless, test_id: &str) -> Bounds<Points> {
    app.screen()
        .layout(&format!("id:{test_id}"))
        .expect("one such view")
        .expect("it is on screen")
        .bounds
}

#[test]
fn keys_move_the_game_and_restart_begins_again() {
    let mut app = start::<Keyboard>();
    app.wait_for(&format!("id:{OVERLAY_TEST_ID}"))
        .expect("the cursor's canvas appears");
    app.wait_for("text:/Step 1 of \\d+ · play C3 G3 E4$/")
        .expect("the first step is announced");

    // Two of the three notes of the first chord: still step 1.
    strike(&KEYBOARD, &[64, 48]);
    app.wait_for("text:/Step 1 of \\d+ · play G3$/")
        .expect("one key is still missing");

    // A key the step does not ask for.
    strike(&KEYBOARD, &[61]);
    app.wait_for("text:/Step 1 of \\d+ · play G3 · 1 wrong note$/")
        .expect("the wrong note is counted");

    strike(&KEYBOARD, &[55]);
    app.wait_for("text:/Step 2 of \\d+ · play E4 · 1 wrong note$/")
        .expect("the chord is passed");

    app.press(&format!("id:{RESTART_TEST_ID}"))
        .expect("Restart is pressed");
    app.wait_for("text:/Step 1 of \\d+ · play C3 G3 E4$/")
        .expect("the game begins again, with a clean count");
}

#[test]
fn playing_every_step_finishes_the_piece() {
    let mut app = start::<Following>();
    app.wait_for(&format!("id:{OVERLAY_TEST_ID}"))
        .expect("the cursor's canvas appears");
    let score = Score::parse(samples::ODE_TO_JOY).expect("parses");
    for step in score.steps() {
        strike(&FOLLOWING, &step.pitches);
    }
    app.wait_for(&format!(
        "text:/^Finished — {} steps$/",
        score.steps().len()
    ))
    .expect("the piece is finished, with no wrong note");
}

#[test]
fn the_cursor_s_canvas_lies_exactly_over_the_score_s() {
    let mut app = start::<Geometry>();
    app.wait_for(&format!("id:{OVERLAY_TEST_ID}"))
        .expect("the cursor's canvas appears");
    let score = bounds(&app, CANVAS_TEST_ID);
    assert!(score.size.width.0 > 0.0 && score.size.height.0 > 0.0);
    assert_eq!(bounds(&app, OVERLAY_TEST_ID), score);

    // And still does after the page is re-engraved for a narrower window, with the
    // game where it was.
    strike(&GEOMETRY, &[48, 55, 64]);
    app.wait_for("text:/Step 2 of/").expect("step 2");
    app.set_viewport(size(px(260.0), px(600.0)))
        .expect("the viewport resizes");
    assert!(app.settle(), "the engine goes idle after the resize");
    let narrow = bounds(&app, CANVAS_TEST_ID);
    assert!(narrow.size.width.0 < score.size.width.0);
    assert!(narrow.size.height.0 > score.size.height.0);
    assert_eq!(bounds(&app, OVERLAY_TEST_ID), narrow);
    app.wait_for("text:/Step 2 of/")
        .expect("the game went on through the resize");
}

#[test]
fn the_keyboard_line_follows_what_is_plugged_in() {
    let mut app = start::<Names>();
    app.wait_for("text:Looking for a MIDI keyboard…")
        .expect("nothing is known at first");
    let inbox = NAMES.get().expect("the screen is mounted");

    inbox.push(Message::Keyboards(vec![]));
    app.wait_for("text:No MIDI keyboard connected — plug one in")
        .expect("no keyboard");
    inbox.push(Message::Keyboards(vec!["Roland FP-30".into()]));
    app.wait_for("text:Listening to Roland FP-30")
        .expect("one keyboard");
    inbox.push(Message::Unavailable("CoreMIDI said no".into()));
    app.wait_for("text:/CoreMIDI said no$/")
        .expect("the reason is shown");
    assert_eq!(app.screen().count(&format!("id:{KEYBOARD_TEST_ID}")), Ok(1));
    assert_eq!(app.screen().count(&format!("id:{PROGRESS_TEST_ID}")), Ok(1));
}

/// Right hand only: the tune alone moves the game, the left hand's keys are wrong
/// notes, and the button goes round the three choices, starting the game again.
#[test]
fn one_hand_is_asked_for_and_the_button_changes_which() {
    let mut app = start::<RightHand>();
    app.wait_for("text:Right hand").expect("the button says so");
    app.wait_for("text:/Step 1 of \\d+ · play E4$/")
        .expect("only the tune's note is asked for");

    // The left hand's chord is not asked for…
    strike(&RIGHT_HAND, &[48]);
    app.wait_for("text:/Step 1 of \\d+ · play E4 · 1 wrong note$/")
        .expect("a left-hand key is a wrong note");
    // …and the tune moves on without it.
    strike(&RIGHT_HAND, &[64, 64, 65]);
    app.wait_for("text:/Step 4 of \\d+ · play G4 · 1 wrong note$/")
        .expect("three notes of the tune");

    app.press(&format!("id:{HANDS_TEST_ID}"))
        .expect("the hands button is pressed");
    app.wait_for("text:Left hand").expect("the left hand");
    app.wait_for("text:/Step 1 of \\d+ · play C3 G3$/")
        .expect("the game begins again with the left hand's chord");

    app.press(&format!("id:{HANDS_TEST_ID}"))
        .expect("the hands button is pressed");
    app.wait_for("text:Both hands").expect("both hands");
    app.wait_for("text:/Step 1 of \\d+ · play C3 G3 E4$/")
        .expect("the whole first chord");
    // The cursor's canvas was rebuilt with the page and still covers it.
    assert_eq!(bounds(&app, OVERLAY_TEST_ID), bounds(&app, CANVAS_TEST_ID));
}

/// The demo strikes the keys itself, through the same inbox, and stops when told.
#[test]
fn the_demo_plays_the_score_by_itself_until_it_is_stopped() {
    let mut app = start::<Demo>();
    app.wait_for("text:/Step 1 of/").expect("step 1");
    app.press(&format!("id:{DEMO_TEST_ID}"))
        .expect("Demo is pressed");
    app.wait_for("text:Demo — the score plays itself")
        .expect("the keyboard line says so");
    app.wait_for("text:Stop demo").expect("the button changes");
    app.wait_for_within("text:/Step 3 of/", std::time::Duration::from_secs(10))
        .expect("the demo reaches the third step");

    app.press(&format!("id:{DEMO_TEST_ID}"))
        .expect("Stop demo is pressed");
    app.wait_for("text:Looking for a MIDI keyboard…")
        .expect("the keyboard line is back");
    assert_eq!(app.screen().count("text:Stop demo"), Ok(0));
}

#[test]
fn a_drum_score_says_it_cannot_be_played() {
    let mut app = start::<Drums>();
    app.wait_for("text:/This score cannot be played/")
        .expect("the message appears");
    assert_eq!(
        app.screen().count(&format!("id:{CANVAS_TEST_ID}")),
        Ok(0),
        "no canvas"
    );
}
