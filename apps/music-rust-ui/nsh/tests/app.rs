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

//! The app on nsh's headless driver: from the library to a score's settings, to
//! the player, to the end of the piece and back.
//!
//! Keys and time both come through the inbox — the keys as a MIDI keyboard would
//! send them, the time as `Message::Tick`, since a headless screen has no frames.
//! What the canvases draw (the falling notes, the keys, the cursor) is checked on
//! recorded canvas operations in `src/stage.rs` and `src/player.rs`.

use std::sync::OnceLock;
use std::time::Duration;

use music_ui_nsh::app::cymbra_window;
use music_ui_nsh::catalog::Instrument;
use music_ui_nsh::inbox::{Inbox, Message};
use music_ui_nsh::library::{LIBRARY_TEST_ID, card_test_id, instrument_test_id};
use music_ui_nsh::play::Keys;
use music_ui_nsh::player::{
    BACK_TEST_ID, CASCADE_TEST_ID, CURSOR_TEST_ID, FASTER_TEST_ID, HELP_CLOSE_TEST_ID,
    HELP_TEST_ID, KEYBOARD_TEST_ID, MUTE_TEST_ID, PAGE_TEST_ID, PLAY_TEST_ID, PLAYER_TEST_ID,
    PLAYHEAD_TEST_ID, PROGRESS_TEST_ID, RETRY_TEST_ID, RHYTHM_TEST_ID, SCORE_TEST_ID,
    SETTINGS_TEST_ID, SHEET_TEST_ID, STAFF_TEST_ID, SUMMARY_TEST_ID, TIP_TEST_ID, WAIT_TEST_ID,
    mode_test_id,
};
use music_ui_nsh::settings::{Mode, NotationTheme, ScoreSize};
use music_ui_nsh::setup::{
    CLOSE_TEST_ID, CONFIRM_TEST_ID, INSTRUMENT_TEST_ID, KEYBOARD_HIDDEN_TEST_ID,
    KEYBOARD_SHOWN_TEST_ID, SETUP_TEST_ID, aid_test_id, hands_test_id, score_size_test_id,
    speed_test_id, theme_test_id,
};
use music_ui_paint::samples;
use music_ui_play::roll::Frame;
use music_ui_play::{Aid, Hands, KeyEvent, Score, explain};
use nsh_core::element::Root;
use nsh_core::geometry::Edges;
use nsh_core::prelude::*;
use nsh_engine::EngineConfig;
use nsh_testing::Headless;

/// One root component and one inbox per test: tests run side by side in one
/// process, and a root is mounted by type, with no arguments.
macro_rules! app {
    ($root:ident, $inbox:ident) => {
        static $inbox: OnceLock<Inbox> = OnceLock::new();

        #[component]
        fn $root() -> impl IntoElement {
            cymbra_window(Keys::From($inbox.get_or_init(Inbox::new).clone()))
        }
    };
}

app!(PlayedThrough, PLAYED_THROUGH);
app!(Tuned, TUNED);
app!(FreeRun, FREE_RUN);
app!(Leaving, LEAVING);
app!(Upright, UPRIGHT);
app!(Notched, NOTCHED);
app!(OnItsSide, ON_ITS_SIDE);
app!(OnTheStaff, ON_THE_STAFF);
app!(Shrunk, SHRUNK);

const GONE: Duration = Duration::from_secs(5);
/// Longer than any gap between two notes of the sample: wait mode stops the clock
/// at the next note whatever is left of the tick.
const LONG: u32 = 5_000;

/// The app in a window the size of a tablet held sideways.
fn start<C: Component>() -> Headless
where
    C::Props: Default,
{
    let mut app =
        Headless::start(EngineConfig::new(Root::of::<C>())).expect("the headless engine starts");
    app.set_viewport(size(px(1180.0), px(820.0)))
        .expect("the window is resized");
    app
}

fn id(test_id: &str) -> String {
    format!("id:{test_id}")
}

fn send(inbox: &OnceLock<Inbox>, messages: impl IntoIterator<Item = Message>) {
    inbox.get().expect("the app is mounted").extend(messages);
}

/// Ode to Joy as `hands` play it in wait mode: time up to each step, then its keys.
fn ode_to_joy(hands: Hands) -> Vec<Message> {
    let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
    let mut messages = Vec::new();
    for step in score.for_hands(hands).steps() {
        messages.push(Message::Tick(LONG));
        for &pitch in &step.pitches {
            messages.push(Message::Key(KeyEvent::Down {
                pitch,
                velocity: 80,
            }));
        }
        for &pitch in &step.pitches {
            messages.push(Message::Key(KeyEvent::Up { pitch }));
        }
    }
    // The last note rings out, and the piece ends.
    messages.extend([Message::Tick(LONG), Message::Tick(LONG)]);
    messages
}

fn bounds(app: &Headless, test_id: &str) -> Bounds<Points> {
    app.screen()
        .layout(&id(test_id))
        .expect("one such view")
        .expect("it is on screen")
        .bounds
}

/// How far the progress line is filled. Empty, it is not on screen at all.
fn progress(app: &Headless) -> f32 {
    app.screen()
        .layout(&id(PROGRESS_TEST_ID))
        .expect("one such view")
        .map_or(0.0, |layout| layout.bounds.size.width.0)
}

/// From the library to the player of Ode to Joy, its settings dialog open.
fn open_ode_to_joy(app: &mut Headless) {
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the app opens on the library");
    app.press(&id(&card_test_id("ode-to-joy")))
        .expect("the card is pressed");
    app.wait_for(&id(SETUP_TEST_ID))
        .expect("the settings open by themselves");
}

#[test]
fn a_score_is_opened_set_up_and_played_to_its_summary() {
    let mut app = start::<PlayedThrough>();
    open_ode_to_joy(&mut app);
    app.wait_for("text:Ode to Joy (theme)")
        .expect("the dialog names the score");
    app.wait_for("text:Key · C").expect("its key");
    app.wait_for("text:Time · 4/4").expect("its time signature");
    app.wait_for("text:Play")
        .expect("a first opening says Play");

    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    app.wait_for(&id(CASCADE_TEST_ID))
        .expect("the notes fall by default");
    app.wait_for("text:Now Playing: Ode to Joy (theme)")
        .expect("the top bar names the score");
    app.wait_for("text:100% SPD")
        .expect("the score's own tempo");

    // The keyboard is as wide as the cascade above it, and right under the
    // progress line.
    let (cascade, keyboard) = (
        bounds(&app, CASCADE_TEST_ID),
        bounds(&app, KEYBOARD_TEST_ID),
    );
    assert_eq!(cascade.size.width, keyboard.size.width);
    assert!(keyboard.origin.y > cascade.origin.y + cascade.size.height);
    assert_eq!(progress(&app), 0.0);

    // Confirming the settings does not start the piece: Play does. The right
    // hand alone is asked for, the default.
    app.press(&id(PLAY_TEST_ID)).expect("play is pressed");
    send(&PLAYED_THROUGH, ode_to_joy(Hands::Right));
    app.wait_for(&id(SUMMARY_TEST_ID))
        .expect("the piece ends on its summary");
    app.wait_for("text:100%").expect("every note was right");
    app.wait_for("text:/^\\d+ right · 0 wrong · 0 missed$/")
        .expect("the counts");
    assert_eq!(
        progress(&app),
        cascade.size.width.0,
        "the progress line is full"
    );

    app.press(&id(RETRY_TEST_ID)).expect("Retry is pressed");
    app.wait_for_gone(&id(SUMMARY_TEST_ID), GONE)
        .expect("the piece is ready again");
    assert_eq!(progress(&app), 0.0);
}

#[test]
fn the_settings_change_the_hands_the_tempo_and_the_page() {
    let mut app = start::<Tuned>();
    open_ode_to_joy(&mut app);
    app.press(&id(hands_test_id(Hands::Both)))
        .expect("both hands");
    app.press(&id(&speed_test_id(4))).expect("1.25×");
    app.wait_for("text:1.25×")
        .expect("the dialog says the speed");
    app.wait_for("text:113 BPM")
        .expect("and the tempo it makes");
    app.press(&id(&theme_test_id(NotationTheme::Paper)))
        .expect("paper");
    app.press(&id(&score_size_test_id(ScoreSize::Large)))
        .expect("large");
    app.press(&id(INSTRUMENT_TEST_ID))
        .expect("the piano makes its own sound");
    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for("text:125% SPD")
        .expect("the speed is the dialog's");
    app.wait_for("text:Tempo: 113")
        .expect("and so is the tempo");

    // The speaker mutes the written part, and gives it back.
    app.press(&id(MUTE_TEST_ID)).expect("muted");
    app.press(&id(MUTE_TEST_ID)).expect("heard again");

    app.press(&id(FASTER_TEST_ID)).expect("faster");
    app.wait_for("text:150% SPD")
        .expect("the rail changes it too");

    // Both hands are asked for: the right hand's keys alone do not end the piece.
    app.press(&id(PLAY_TEST_ID)).expect("play is pressed");
    send(&TUNED, ode_to_joy(Hands::Right));
    app.settle();
    assert_eq!(app.screen().count(&id(SUMMARY_TEST_ID)), Ok(0));

    // The same dialog again, mid-game: closing it keeps what was set.
    app.press(&id(SETTINGS_TEST_ID)).expect("the settings open");
    app.wait_for("text:Apply").expect("in a game it says Apply");
    app.press(&id(&speed_test_id(0))).expect("a draft");
    app.press(&id(CLOSE_TEST_ID)).expect("closed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    app.wait_for("text:150% SPD")
        .expect("the draft was dropped");

    // The engraved page instead of the falling notes: no keyboard under it, and
    // the cursor's canvas exactly over the page's.
    app.press(&id(mode_test_id(Mode::Partition)))
        .expect("the page");
    app.wait_for(&id(CURSOR_TEST_ID))
        .expect("the page is drawn");
    assert_eq!(app.screen().count(&id(KEYBOARD_TEST_ID)), Ok(0));
    assert_eq!(app.screen().count(&id(CASCADE_TEST_ID)), Ok(0));
    assert_eq!(bounds(&app, PAGE_TEST_ID), bounds(&app, CURSOR_TEST_ID));
    // The piece is under way: the line is on the page, as tall as its staves.
    app.wait_for(&id(PLAYHEAD_TEST_ID))
        .expect("the line is on the page");
    let line = bounds(&app, PLAYHEAD_TEST_ID);
    assert!(
        line.size.height.0 > 40.0 && line.size.width.0 < 5.0,
        "{line:?}"
    );

    app.press(&id(mode_test_id(Mode::Cascade)))
        .expect("the cascade");
    app.wait_for(&id(KEYBOARD_TEST_ID))
        .expect("the keyboard is back");
}

#[test]
fn without_wait_mode_the_piece_counts_in_and_runs_on_its_own() {
    let mut app = start::<FreeRun>();
    open_ode_to_joy(&mut app);
    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    app.press(&id(WAIT_TEST_ID)).expect("wait mode off");
    // No run, no pill; and nothing is held against the player before the
    // first key.
    assert_eq!(app.screen().count(&id(SCORE_TEST_ID)), Ok(0));
    app.press(&id(PLAY_TEST_ID)).expect("play is pressed");
    app.wait_for(&id(SCORE_TEST_ID)).expect("the run's pill");
    app.wait_for("text:100%").expect("a clean sheet");

    send(&FREE_RUN, [Message::Tick(100)]);
    app.wait_for("text:3").expect("the count-in starts on 3");
    send(&FREE_RUN, [Message::Tick(1_000)]);
    app.wait_for("text:2").expect("then 2");

    // Nobody plays: the piece runs to its end, every note missed.
    send(&FREE_RUN, (0..40).map(|_| Message::Tick(LONG)));
    app.wait_for(&id(SUMMARY_TEST_ID))
        .expect("the piece ends on its own");
    app.wait_for("text:0%").expect("nothing was played");
    app.wait_for("text:/^0 right · 0 wrong · \\d+ missed$/")
        .expect("the counts");
}

#[test]
fn the_player_goes_back_to_the_library_and_drums_are_not_played() {
    let mut app = start::<Leaving>();
    open_ode_to_joy(&mut app);
    // Closing the first dialog leaves the player on its defaults.
    app.press(&id(CLOSE_TEST_ID)).expect("closed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    app.wait_for(&id(PLAYER_TEST_ID)).expect("the player stays");

    app.press(&id(BACK_TEST_ID)).expect("back");
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the library is back");
    assert_eq!(app.screen().count(&id(PLAYER_TEST_ID)), Ok(0));

    // A key played at the library goes nowhere, and breaks nothing.
    send(
        &LEAVING,
        [Message::Key(KeyEvent::Down {
            pitch: 60,
            velocity: 80,
        })],
    );

    app.press(&id(instrument_test_id(Instrument::Percussion)))
        .expect("the drum scores");
    app.press(&id(&card_test_id("rock-basique")))
        .expect("a drum score is pressed");
    app.wait_for("text:/plays piano scores only/")
        .expect("it says it cannot play it");
    app.press(&id(BACK_TEST_ID)).expect("back");
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the library is back");
}

#[test]
fn on_a_phone_held_upright_the_whole_top_bar_stays_on_screen() {
    let mut app = start::<Upright>();
    let width = 390.0;
    app.set_viewport(size(px(width), px(844.0)))
        .expect("the window is resized");
    open_ode_to_joy(&mut app);
    let dialog = bounds(&app, SETUP_TEST_ID);
    assert!(dialog.origin.x.0 >= 0.0 && dialog.origin.x.0 + dialog.size.width.0 <= width);
    assert!(dialog.size.height.0 <= 844.0 * 0.92 + 0.5);

    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    for test_id in [
        BACK_TEST_ID,
        MUTE_TEST_ID,
        SETTINGS_TEST_ID,
        mode_test_id(Mode::Cascade),
        mode_test_id(Mode::Staff),
        PLAY_TEST_ID,
        WAIT_TEST_ID,
        KEYBOARD_TEST_ID,
    ] {
        let frame = bounds(&app, test_id);
        assert!(
            frame.origin.x.0 >= 0.0 && frame.origin.x.0 + frame.size.width.0 <= width + 0.5,
            "{test_id} is cut off: {frame:?}"
        );
    }
    // The views are on a row of their own, under the settings button.
    let (settings, modes) = (
        bounds(&app, SETTINGS_TEST_ID),
        bounds(&app, mode_test_id(Mode::Cascade)),
    );
    assert!(modes.origin.y >= settings.origin.y + settings.size.height);
    // A page needs room: it is not offered on a phone.
    assert_eq!(
        app.screen().count(&id(mode_test_id(Mode::Partition))),
        Ok(0)
    );

    // The staff fits there, with its keyboard and the tip about holding a symbol,
    // all inside the screen.
    app.press(&id(mode_test_id(Mode::Staff)))
        .expect("the staff");
    app.wait_for(&id(STAFF_TEST_ID))
        .expect("the staff is drawn");
    for test_id in [STAFF_TEST_ID, KEYBOARD_TEST_ID, TIP_TEST_ID] {
        let frame = bounds(&app, test_id);
        assert!(
            frame.origin.x.0 >= 0.0 && frame.origin.x.0 + frame.size.width.0 <= width + 0.5,
            "{test_id} is cut off: {frame:?}"
        );
    }
    let _ = &UPRIGHT;
}

/// The middle of a view, in the view.
fn middle(frame: Bounds<Points>) -> (f64, f64) {
    (
        f64::from(frame.size.width.0 / 2.0),
        f64::from(frame.size.height.0 / 2.0),
    )
}

#[test]
fn the_staff_scrolls_the_music_names_its_notes_and_explains_its_symbols() {
    let mut app = start::<OnTheStaff>();
    open_ode_to_joy(&mut app);
    // Three levels of aid; the last one adds the figure to the name.
    for aid in Aid::ALL {
        app.press(&id(aid_test_id(aid))).expect("a level of aid");
    }
    // Only the Staff view can do without its keyboard, and it is not on screen.
    assert_eq!(app.screen().count(&id(KEYBOARD_HIDDEN_TEST_ID)), Ok(0));
    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");

    // On a large screen, three views.
    for mode in Mode::ALL {
        bounds(&app, mode_test_id(mode));
    }
    assert_eq!(app.screen().count(&id(TIP_TEST_ID)), Ok(0));
    app.press(&id(mode_test_id(Mode::Staff)))
        .expect("the staff");
    app.wait_for(&id(STAFF_TEST_ID))
        .expect("the staff is drawn");
    assert_eq!(app.screen().count(&id(CASCADE_TEST_ID)), Ok(0));
    let (staff, keyboard) = (bounds(&app, STAFF_TEST_ID), bounds(&app, KEYBOARD_TEST_ID));
    assert_eq!(staff.size.width, keyboard.size.width);
    assert!(keyboard.origin.y > staff.origin.y + staff.size.height);
    // Written music: the tip about holding a symbol, until the gesture is found.
    app.wait_for(&id(TIP_TEST_ID)).expect("the tip is shown");

    // The aid speaks only while the score waits.
    assert_eq!(app.screen().count(&id(RHYTHM_TEST_ID)), Ok(0));
    app.press(&id(PLAY_TEST_ID)).expect("play is pressed");
    send(&ON_THE_STAFF, [Message::Tick(LONG)]);
    app.wait_for(&id(RHYTHM_TEST_ID))
        .expect("the figure of the awaited note");
    app.wait_for("text:quarter note").expect("its name");
    app.wait_for("text:hold 1 beat").expect("and its length");
    let card = bounds(&app, RHYTHM_TEST_ID);
    assert!(
        card.origin.y.0 >= staff.origin.y.0
            && card.origin.y.0 + card.size.height.0 <= staff.origin.y.0 + staff.size.height.0,
        "the card is over the staff: {card:?}"
    );

    // Hold the middle of the staff: whatever the music has there is explained.
    // Play on until something is there — the score waits at each note, so what
    // is drawn is known.
    let score = Score::parse(samples::ODE_TO_JOY)
        .expect("the sample parses")
        .for_hands(Hands::Right);
    let roll = score.roll();
    let (x, y) = middle(staff);
    let mut asked = None;
    for step in score.steps() {
        let picture = roll.draw(&Frame {
            width: f64::from(staff.size.width.0),
            height: f64::from(staff.size.height.0),
            elapsed_ms: f64::from(step.onset_ms),
            held: &[],
            scale: 1.0,
        });
        if let Some(symbol) = picture.spots.at(x, y) {
            asked = Some(symbol);
            break;
        }
        let keys = step.pitches.iter().flat_map(|&pitch| {
            [
                Message::Key(KeyEvent::Down {
                    pitch,
                    velocity: 80,
                }),
                Message::Key(KeyEvent::Up { pitch }),
            ]
        });
        send(
            &ON_THE_STAFF,
            keys.chain([Message::Tick(LONG)]).collect::<Vec<_>>(),
        );
    }
    let help = explain(asked.expect("a symbol goes through the middle of the staff"));
    app.settle();
    app.long_press(&id(STAFF_TEST_ID))
        .expect("the staff is held");
    app.wait_for(&id(HELP_TEST_ID)).expect("a card opens");
    app.wait_for(&format!("text:{}", help.title))
        .expect("about the symbol under the finger");
    let bubble = bounds(&app, HELP_TEST_ID);
    assert!(
        bubble.origin.x.0 >= 0.0
            && bubble.origin.y.0 >= 0.0
            && bubble.origin.x.0 + bubble.size.width.0 <= 1180.0
            && bubble.origin.y.0 + bubble.size.height.0 <= 820.0,
        "the card is in the window: {bubble:?}"
    );
    assert_eq!(
        app.screen().count(&id(TIP_TEST_ID)),
        Ok(0),
        "the gesture was found"
    );
    app.press(&id(HELP_CLOSE_TEST_ID)).expect("closed");
    app.wait_for_gone(&id(HELP_TEST_ID), GONE)
        .expect("the card closes");

    // The Staff view can give its keyboard's room to the staff.
    app.press(&id(SETTINGS_TEST_ID)).expect("the settings open");
    app.wait_for(&id(KEYBOARD_SHOWN_TEST_ID))
        .expect("the keyboard display is offered");
    app.press(&id(KEYBOARD_HIDDEN_TEST_ID)).expect("hidden");
    app.press(&id(CONFIRM_TEST_ID)).expect("applied");
    app.wait_for_gone(&id(KEYBOARD_TEST_ID), GONE)
        .expect("the keyboard is gone");
    assert!(bounds(&app, STAFF_TEST_ID).size.height.0 > staff.size.height.0);
}

#[test]
fn the_page_explains_its_symbols_and_gives_way_to_the_staff_on_a_phone() {
    let mut app = start::<Shrunk>();
    open_ode_to_joy(&mut app);
    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    app.press(&id(mode_test_id(Mode::Partition)))
        .expect("the page");
    app.wait_for(&id(SHEET_TEST_ID)).expect("the page is drawn");
    app.wait_for(&id(TIP_TEST_ID)).expect("the tip is shown");
    // The tip goes when it is pressed.
    app.press(&id(TIP_TEST_ID)).expect("read");
    app.wait_for_gone(&id(TIP_TEST_ID), GONE)
        .expect("the tip is gone");

    // The page can be held too. It is taller than the window, and where the
    // driver's finger lands on it is the driver's choice: which symbol a place
    // of the page gives is checked in `src/player.rs`. Here: if a card opens, a
    // press anywhere closes it.
    app.long_press(&id(SHEET_TEST_ID))
        .expect("the page is held");
    app.settle();
    if app.screen().count(&id(HELP_TEST_ID)) == Ok(1) {
        app.press(&id(HELP_TEST_ID)).expect("pressed");
        app.wait_for_gone(&id(HELP_TEST_ID), GONE)
            .expect("the card closes");
    }

    // The window becomes a phone's: no room for a page, the staff takes over —
    // and gives the page back when there is room again.
    app.set_viewport(size(px(390.0), px(844.0)))
        .expect("the window is resized");
    app.wait_for(&id(STAFF_TEST_ID))
        .expect("the staff instead of the page");
    assert_eq!(app.screen().count(&id(SHEET_TEST_ID)), Ok(0));
    assert_eq!(
        app.screen().count(&id(mode_test_id(Mode::Partition))),
        Ok(0)
    );
    app.set_viewport(size(px(1180.0), px(820.0)))
        .expect("the window is resized");
    app.wait_for(&id(SHEET_TEST_ID)).expect("the page is back");
    let _ = &SHRUNK;
}

/// The app on a screen with a camera housing and a home indicator: `insets` are
/// what the system reserves on each side (top, right, bottom, left).
fn start_on_a_phone<C: Component>((width, height): (f32, f32), insets: [f32; 4]) -> Headless
where
    C::Props: Default,
{
    let mut config = EngineConfig::new(Root::of::<C>());
    let [top, right, bottom, left] = insets.map(px);
    config.environment.safe_area = Edges {
        top,
        right,
        bottom,
        left,
    };
    let mut app = Headless::start(config).expect("the headless engine starts");
    app.set_viewport(size(px(width), px(height)))
        .expect("the window is resized");
    app
}

/// Every view named is wholly inside what the system leaves to the app.
fn assert_clear_of_the_edges(
    app: &Headless,
    (width, height): (f32, f32),
    [top, right, bottom, left]: [f32; 4],
    test_ids: &[&str],
) {
    for test_id in test_ids {
        let frame = bounds(app, test_id);
        let (x, y) = (frame.origin.x.0, frame.origin.y.0);
        let (w, h) = (frame.size.width.0, frame.size.height.0);
        assert!(
            x >= left - 0.5
                && y >= top - 0.5
                && x + w <= width - right + 0.5
                && y + h <= height - bottom + 0.5,
            "{test_id} is under a reserved edge: {frame:?}"
        );
    }
}

/// The library, the settings and the player, one after the other.
fn walk_through_clear_of_the_edges(app: &mut Headless, screen: (f32, f32), insets: [f32; 4]) {
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the app opens on the library");
    let card = card_test_id("ode-to-joy");
    assert_clear_of_the_edges(
        app,
        screen,
        insets,
        &[instrument_test_id(Instrument::Keyboard)],
    );
    // A card may run below the fold — the page scrolls — but never under a side.
    let frame = bounds(app, &card);
    assert!(
        frame.origin.x.0 >= insets[3]
            && frame.origin.x.0 + frame.size.width.0 <= screen.0 - insets[1],
        "the card is beside the camera: {frame:?}"
    );
    app.press(&id(&card)).expect("the card is pressed");
    app.wait_for(&id(SETUP_TEST_ID))
        .expect("the settings open by themselves");
    assert_clear_of_the_edges(app, screen, insets, &[SETUP_TEST_ID, CONFIRM_TEST_ID]);
    app.press(&id(CONFIRM_TEST_ID)).expect("Play is pressed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    assert_clear_of_the_edges(
        app,
        screen,
        insets,
        &[
            BACK_TEST_ID,
            MUTE_TEST_ID,
            SETTINGS_TEST_ID,
            mode_test_id(Mode::Staff),
            CASCADE_TEST_ID,
            KEYBOARD_TEST_ID,
            PLAY_TEST_ID,
            WAIT_TEST_ID,
        ],
    );
}

#[test]
fn nothing_is_drawn_under_the_camera_or_the_home_indicator_of_an_upright_phone() {
    let (screen, insets) = ((430.0, 932.0), [59.0, 0.0, 34.0, 0.0]);
    let mut app = start_on_a_phone::<Notched>(screen, insets);
    walk_through_clear_of_the_edges(&mut app, screen, insets);
    let _ = &NOTCHED;
}

#[test]
fn nothing_is_drawn_beside_the_camera_of_a_phone_on_its_side() {
    let (screen, insets) = ((932.0, 430.0), [0.0, 59.0, 21.0, 59.0]);
    let mut app = start_on_a_phone::<OnItsSide>(screen, insets);
    walk_through_clear_of_the_edges(&mut app, screen, insets);
    let _ = &ON_ITS_SIDE;
}
