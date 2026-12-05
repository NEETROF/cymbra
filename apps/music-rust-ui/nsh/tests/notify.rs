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

//! Pushes on nsh's headless driver: nobody is asked before they press, an
//! address is shown or said to be missing, a push that arrives is told, and one
//! that is pressed opens the score it names — the one that started the app too.
//!
//! No system is involved: it is a script that answers as iOS would, and a queue
//! the test speaks through later, as iOS does. What the real one does is in
//! PUSH.md, tried by hand in a simulator.

use std::sync::{Arc, Mutex, OnceLock};
use std::time::Duration;

use music_ui_nsh::app::{cymbra_window, cymbra_window_notified};
use music_ui_nsh::inbox::Inbox;
use music_ui_nsh::library::LIBRARY_TEST_ID;
use music_ui_nsh::notify::{ALLOW_TEST_ID, Ask, Firebase, NOTIFY_TEST_ID, Push, Pushes, Told};
use music_ui_nsh::play::Keys;
use music_ui_nsh::player::{BACK_TEST_ID, PLAYER_TEST_ID};
use music_ui_nsh::setup::{CLOSE_TEST_ID, SETUP_TEST_ID};
use nsh_core::element::Root;
use nsh_core::notifications::NotificationPermission;
use nsh_core::prelude::*;
use nsh_engine::EngineConfig;
use nsh_testing::Headless;

const GONE: Duration = Duration::from_secs(5);

/// One root component per test, with the queue its system speaks through and
/// the record of what that system was asked: tests run side by side in one
/// process, and a root is mounted by type, with no arguments.
macro_rules! app {
    ($root:ident, $told:ident, $asked:ident, $script:expr) => {
        static $told: OnceLock<Inbox<Told>> = OnceLock::new();
        static $asked: Mutex<Vec<Ask>> = Mutex::new(Vec::new());

        #[component]
        fn $root() -> impl IntoElement {
            let script: fn(Ask) -> Vec<Told> = $script;
            let pushes = Pushes::Scripted(
                Arc::new(move |ask| {
                    $asked.lock().expect("the record").push(ask);
                    script(ask)
                }),
                $told.get_or_init(Inbox::new).clone(),
            );
            cymbra_window_notified(Keys::From(Inbox::new()), pushes)
        }
    };
}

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

fn on_the_library<C: Component>() -> Headless
where
    C::Props: Default,
{
    let mut app = start::<C>();
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the app opens on the library");
    app
}

fn id(test_id: &str) -> String {
    format!("id:{test_id}")
}

fn put_to(record: &Mutex<Vec<Ask>>) -> Vec<Ask> {
    record.lock().expect("the record").clone()
}

fn allowed() -> Told {
    Told::Permission(NotificationPermission::Granted)
}

fn never_asked() -> Told {
    Told::Permission(NotificationPermission::Default)
}

fn address() -> Told {
    Told::Address((0..32).collect())
}

/// The push the simulator trial sends, and one for a score nobody has.
fn practise(score: &str) -> Push {
    Push {
        title: "Time to practise".to_owned(),
        body: "Ode to Joy is waiting.".to_owned(),
        score: Some(score.to_owned()),
    }
}

const WORDS: &str = "Time to practise — Ode to Joy is waiting.";

app!(Asked, ASKED_TOLD, ASKED, |ask| match ask {
    Ask::Look => vec![never_asked()],
    Ask::Allow => vec![allowed(), address()],
});

#[test]
fn nobody_is_asked_until_they_press_and_the_address_follows() {
    let mut app = on_the_library::<Asked>();
    app.wait_for(&id(NOTIFY_TEST_ID))
        .expect("the section is there");
    app.wait_for("text:Nobody is asked until then.")
        .expect("nothing claimed before anyone asks");
    // The system was looked at, which shows a person nothing.
    assert_eq!(put_to(&ASKED), [Ask::Look]);
    assert!(!app.shows("address for pushes"));

    app.press(&id(ALLOW_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:Notifications are allowed.")
        .expect("what the person answered");
    app.wait_for("text:This device's address for pushes: 00010203… (32 bytes)")
        .expect("the address, by its start and its size");
    assert_eq!(put_to(&ASKED), [Ask::Look, Ask::Allow]);
}

app!(Earlier, EARLIER_TOLD, EARLIER, |ask| match ask {
    Ask::Look => vec![allowed(), address()],
    Ask::Allow => Vec::new(),
});

#[test]
fn someone_who_allowed_on_an_earlier_day_is_not_asked_again() {
    let mut app = on_the_library::<Earlier>();
    app.wait_for("text:Notifications are allowed.")
        .expect("known without a press");
    app.wait_for("text:This device's address for pushes: 00010203… (32 bytes)")
        .expect("the address from the first screen on");
    assert_eq!(put_to(&EARLIER), [Ask::Look]);
}

app!(Refusing, REFUSING_TOLD, REFUSING, |ask| match ask {
    Ask::Look => vec![never_asked()],
    Ask::Allow => vec![Told::Permission(NotificationPermission::Denied)],
});

#[test]
fn a_refusal_is_said_with_the_way_out() {
    let mut app = on_the_library::<Refusing>();
    app.press(&id(ALLOW_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:Notifications are refused: only the system's settings change that.")
        .expect("what a person is told");
    assert!(!app.shows("address for pushes"));
}

app!(
    Unaddressed,
    UNADDRESSED_TOLD,
    UNADDRESSED,
    |ask| match ask {
        Ask::Look => vec![never_asked()],
        Ask::Allow => vec![
            allowed(),
            Told::NoAddress("no valid “aps-environment” entitlement string found".to_owned()),
        ],
    }
);

#[test]
fn a_device_without_an_address_is_said_so_without_the_cause() {
    let mut app = on_the_library::<Unaddressed>();
    app.press(&id(ALLOW_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:The system gave this device no address for pushes.")
        .expect("what a person is told");
    assert!(!app.shows("aps-environment"));
    // Allowed all the same: the two are separate answers.
    app.wait_for("text:Notifications are allowed.")
        .expect("what the person answered");
}

app!(Open, OPEN_TOLD, OPEN, |_| vec![allowed()]);

#[test]
fn a_push_that_arrives_while_the_app_is_open_is_told_and_opens_nothing() {
    let mut app = on_the_library::<Open>();
    OPEN_TOLD
        .get()
        .expect("the app is mounted")
        .push(Told::Arrived(practise("ode-to-joy")));
    app.wait_for(&format!("text:Arrived while the app was open: {WORDS}"))
        .expect("the push, in a line");
    assert_eq!(app.screen().matches(&id(PLAYER_TEST_ID)), Ok(false));
}

app!(Pressed, PRESSED_TOLD, PRESSED, |_| vec![allowed()]);

#[test]
fn a_pressed_push_opens_the_score_it_names() {
    let mut app = on_the_library::<Pressed>();
    PRESSED_TOLD
        .get()
        .expect("the app is mounted")
        .push(Told::Pressed(practise("ode-to-joy")));
    app.wait_for(&id(SETUP_TEST_ID))
        .expect("the score opens as a card would open it");
    app.wait_for("text:Now Playing: Ode to Joy (theme)")
        .expect("the score the push named");

    // Back in the library, the section says where the person came from.
    app.press(&id(CLOSE_TEST_ID)).expect("closed");
    app.wait_for_gone(&id(SETUP_TEST_ID), GONE)
        .expect("the dialog closes");
    app.press(&id(BACK_TEST_ID)).expect("back");
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the library is back");
    app.wait_for(&format!("text:Opened from a notification: {WORDS}"))
        .expect("the push, in a line");
}

app!(Started, STARTED_TOLD, STARTED, |_| vec![allowed()]);

#[test]
fn the_press_that_started_the_app_opens_its_score_too() {
    // The system heard the press before there was a screen to tell.
    STARTED_TOLD
        .get_or_init(Inbox::new)
        .push(Told::Pressed(practise("ode-to-joy")));
    let mut app = start::<Started>();
    app.wait_for("text:Now Playing: Ode to Joy (theme)")
        .expect("the app starts on the score the push named");
}

app!(Lost, LOST_TOLD, LOST, |_| vec![allowed()]);

#[test]
fn a_pressed_push_for_a_score_nobody_has_opens_nothing() {
    let mut app = on_the_library::<Lost>();
    LOST_TOLD
        .get()
        .expect("the app is mounted")
        .push(Told::Pressed(practise("a-score-withdrawn-since")));
    app.wait_for(&format!("text:Opened from a notification: {WORDS}"))
        .expect("the push, in a line");
    assert_eq!(app.screen().matches(&id(PLAYER_TEST_ID)), Ok(false));
}

app!(Relayed, RELAYED_TOLD, RELAYED, |_| vec![
    allowed(),
    address(),
    Told::Firebase(Firebase::Address(
        "dQw4w9WgXcQ:APA91bHun4MxP5egoKMwt2KZFBaFUH".to_owned()
    )),
]);

#[test]
fn firebases_address_is_shown_beside_apples() {
    let mut app = on_the_library::<Relayed>();
    app.wait_for("text:This device's address for pushes: 00010203… (32 bytes)")
        .expect("Apple's");
    app.wait_for("text:Firebase's address for this device: dQw4w9Wg… (42 characters)")
        .expect("Firebase's, by its start and its size");
}

app!(Unrelayed, UNRELAYED_TOLD, UNRELAYED, |_| vec![
    allowed(),
    address(),
    Told::Firebase(Firebase::NoAddress(
        "API key not valid. Please pass a valid API key.".to_owned()
    )),
]);

#[test]
fn a_refusal_of_firebases_is_said_without_the_cause() {
    let mut app = on_the_library::<Unrelayed>();
    app.wait_for("text:Firebase gave this device no address.")
        .expect("what a person is told");
    assert!(!app.shows("API key"));
    // Apple's address is its own answer, and stays.
    app.wait_for("text:This device's address for pushes: 00010203… (32 bytes)")
        .expect("Apple's");
}

app!(Projectless, PROJECTLESS_TOLD, PROJECTLESS, |_| vec![
    allowed(),
    Told::Firebase(Firebase::NoProject),
]);

#[test]
fn a_build_with_firebase_and_no_project_says_so() {
    let mut app = on_the_library::<Projectless>();
    app.wait_for("text:Firebase is in this build, with no project to speak to.")
        .expect("what a person is told");
}

#[test]
fn where_firebase_says_nothing_nothing_is_said_of_it() {
    // The build most people make: its library is not there at all.
    let mut app = on_the_library::<Earlier>();
    app.wait_for("text:Notifications are allowed.")
        .expect("the section is settled");
    assert!(!app.shows("Firebase"));
}

#[component]
fn Elsewhere() -> impl IntoElement {
    cymbra_window_notified(Keys::From(Inbox::new()), Pushes::Unavailable)
}

#[test]
fn where_pushes_are_not_tried_nobody_is_offered_them() {
    let mut app = on_the_library::<Elsewhere>();
    app.wait_for("text:Pushes are tried on iOS only.")
        .expect("what a person is told");
    assert_eq!(app.screen().matches(&id(ALLOW_TEST_ID)), Ok(false));
}

#[component]
fn Played() -> impl IntoElement {
    cymbra_window(Keys::From(Inbox::new()))
}

#[test]
fn the_app_a_test_plays_has_no_pushes() {
    let app = on_the_library::<Played>();
    assert_eq!(app.screen().matches(&id(NOTIFY_TEST_ID)), Ok(false));
}
