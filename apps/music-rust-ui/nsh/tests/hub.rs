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

//! The hub on nsh's headless driver: the server is asked when someone presses,
//! signing in shows the catalogue, and what goes wrong is said in plain words.
//!
//! Nothing here touches a network: the backend and Google are doubles
//! (`music-ui-online`'s generated ones), and the browser is a script that answers
//! as Google's page would send the person back.

use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use music_ui_nsh::app::{cymbra_window, cymbra_window_with};
use music_ui_nsh::hub::{
    Backend, Browser, GIVE_UP_TEST_ID, HUB_TEST_ID, Opens, REACH_TEST_ID, SIGN_IN_TEST_ID,
    SIGN_OUT_TEST_ID,
};
use music_ui_nsh::inbox::Inbox;
use music_ui_nsh::library::{LIBRARY_TEST_ID, card_test_id};
use music_ui_nsh::play::Keys;
use music_ui_online::{
    Catalog, Config, Desktop, Failure, Hit, MockGoogle, MockServer, Online, Tokens,
};
use nsh_core::element::Root;
use nsh_core::prelude::*;
use nsh_engine::EngineConfig;
use nsh_testing::Headless;

fn config() -> Config {
    Config {
        endpoint: "https://api.example.com:443".to_owned(),
        google_client: "123-app.apps.googleusercontent.com".to_owned(),
        google_audience: "123-server.apps.googleusercontent.com".to_owned(),
        app_id: "com.example.app".to_owned(),
        desktop: None,
    }
}

/// The same app, built with the Google client a desktop signs in with.
fn desktop_config() -> Config {
    Config {
        desktop: Desktop::of(
            Some("123-desktop.apps.googleusercontent.com"),
            Some("not-a-secret"),
        ),
        ..config()
    }
}

fn start<C: Component>() -> Headless
where
    C::Props: Default,
{
    let mut app =
        Headless::start(EngineConfig::new(Root::of::<C>())).expect("the headless engine starts");
    app.set_viewport(size(px(1180.0), px(820.0)))
        .expect("the window is resized");
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the app opens on the library");
    app
}

fn id(test_id: &str) -> String {
    format!("id:{test_id}")
}

/// The app over `server`, a Google that names someone, and `browser`.
fn app(server: MockServer, browser: Browser) -> impl IntoElement {
    app_built(server, browser, config())
}

fn app_built(server: MockServer, browser: Browser, config: Config) -> impl IntoElement {
    let mut google = MockGoogle::new();
    google
        .expect_identity()
        .withf(|exchange| exchange.code == "one-time")
        .returning(|_| Ok("identity".to_owned()));
    let online = Online::with(Arc::new(server), Arc::new(google), config).expect("a handle");
    cymbra_window_with(Keys::From(Inbox::new()), Some(Backend { online, browser }))
}

/// A browser in which the person says yes: Google sends them back to the app's
/// address with the attempt's own `state` and a one-time code.
fn saying_yes() -> Browser {
    Browser::Scripted(Arc::new(|page, scheme| {
        let state = page
            .split(['?', '&'])
            .find_map(|pair| pair.strip_prefix("state="))
            .expect("the page carries a state");
        Some(format!(
            "{scheme}:/oauthredirect?state={state}&code=one-time"
        ))
    }))
}

/// A browser the person closes without signing in.
fn giving_up() -> Browser {
    Browser::Scripted(Arc::new(|_, _| None))
}

fn tokens() -> Tokens {
    Tokens {
        access: "access".to_owned(),
        refresh: "refresh".to_owned(),
    }
}

fn page() -> Catalog {
    let hit = |id: &str, title: &str, composer: &str, level: Option<&str>| Hit {
        id: id.to_owned(),
        title: title.to_owned(),
        composer: composer.to_owned(),
        level: level.map(str::to_owned),
    };
    Catalog {
        hits: vec![
            hit("a", "Gymnopédie No. 1", "Erik Satie", Some("beginner")),
            hit("b", "Untitled", "", None),
        ],
        total: 1234,
    }
}

#[component]
fn Reached() -> impl IntoElement {
    let mut server = MockServer::new();
    server.expect_flags().returning(|| Ok(67));
    app(server, giving_up())
}

#[test]
fn the_server_is_asked_when_someone_presses_and_its_answer_is_shown() {
    let mut app = start::<Reached>();
    app.wait_for(&id(HUB_TEST_ID)).expect("the hub is there");
    // Before anyone asks: the server's name, and nothing claimed about it.
    app.wait_for("text:api.example.com:443")
        .expect("the server's name");
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered");

    app.press(&id(REACH_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:api.example.com:443 answered · 67 feature flags")
        .expect("the answer");
}

#[component]
fn Unreachable() -> impl IntoElement {
    let mut server = MockServer::new();
    server
        .expect_flags()
        .returning(|| Err(Failure::Unreachable("tcp connect error".to_owned())));
    app(server, giving_up())
}

#[test]
fn a_server_that_cannot_be_reached_is_said_so_without_its_cause() {
    let mut app = start::<Unreachable>();
    app.press(&id(REACH_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:The server could not be reached. Check the connection.")
        .expect("what a person is told");
    assert!(!app.shows("tcp connect error"));
    // Asking again is still possible.
    app.wait_for(&id(REACH_TEST_ID)).expect("the button stays");
}

static SIGNED_OUT: AtomicUsize = AtomicUsize::new(0);

#[component]
fn SignedIn() -> impl IntoElement {
    let mut server = MockServer::new();
    server
        .expect_sign_in()
        .withf(|id_token| id_token == "identity")
        .returning(|_| Ok(tokens()));
    server
        .expect_catalog()
        .withf(|access, _| access == "access")
        .returning(|_, _| Ok(page()));
    server
        .expect_sign_out()
        .withf(|refresh| refresh == "refresh")
        .returning(|_| {
            SIGNED_OUT.fetch_add(1, Ordering::SeqCst);
            Ok(())
        });
    app(server, saying_yes())
}

#[test]
fn signing_in_shows_the_catalogue_and_signing_out_ends_the_session() {
    let mut app = start::<SignedIn>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.wait_for("text:1234 scores in the catalogue · the first 2")
        .expect("the catalogue's size");
    app.wait_for("text:Gymnopédie No. 1").expect("a score");
    app.wait_for("text:Erik Satie · beginner")
        .expect("its composer and level");
    app.wait_for("text:Composer unknown")
        .expect("a score the catalogue knows little of");
    app.wait_for_gone(&id(SIGN_IN_TEST_ID), GONE)
        .expect("nobody is asked to sign in twice");
    // Signing out is where it is found: above the rows, not a screen under them.
    let top = |selector: &str| {
        app.screen()
            .layout(selector)
            .expect("one such view")
            .expect("it is on screen")
            .bounds
            .origin
            .y
            .0
    };
    assert!(top(&id(SIGN_OUT_TEST_ID)) < top("text:Gymnopédie No. 1"));

    // The session is the app's: a score opened and left, it is still there.
    app.press(&id(&card_test_id("ode-to-joy")))
        .expect("a bundled score is opened");
    app.wait_for_gone(&id(LIBRARY_TEST_ID), GONE)
        .expect("the library is left");
    app.press(&id(music_ui_nsh::setup::CLOSE_TEST_ID))
        .expect("the settings are closed");
    app.press(&id(music_ui_nsh::player::BACK_TEST_ID))
        .expect("the player is left");
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the library again");
    app.wait_for("text:Gymnopédie No. 1")
        .expect("the catalogue is still shown");

    app.press(&id(SIGN_OUT_TEST_ID))
        .expect("sign-out is pressed");
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered again");
    assert!(!app.shows("Gymnopédie No. 1"));
    assert_eq!(SIGNED_OUT.load(Ordering::SeqCst), 1);
}

const GONE: std::time::Duration = std::time::Duration::from_secs(5);

#[component]
fn GaveUp() -> impl IntoElement {
    // No expectation: the backend hearing of someone who gave up fails the test.
    app(MockServer::new(), giving_up())
}

#[test]
fn giving_up_at_the_sign_in_page_is_not_an_error() {
    let mut app = start::<GaveUp>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.settle();
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered again");
    assert!(!app.shows("Signing in did not complete."));
    assert!(!app.shows("scores in the catalogue"));
}

#[component]
fn Refused() -> impl IntoElement {
    let mut server = MockServer::new();
    server
        .expect_sign_in()
        .returning(|_| Err(Failure::Refused("unknown audience".to_owned())));
    app(server, saying_yes())
}

#[test]
fn an_account_the_backend_refuses_is_told_so_and_may_try_again() {
    let mut app = start::<Refused>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.wait_for("text:The server did not accept this account.")
        .expect("what a person is told");
    assert!(!app.shows("unknown audience"));
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered again");
}

#[component]
fn NoCatalogue() -> impl IntoElement {
    let mut server = MockServer::new();
    server.expect_sign_in().returning(|_| Ok(tokens()));
    server
        .expect_catalog()
        .returning(|_, _| Err(Failure::Server("Internal: boom".to_owned())));
    server.expect_sign_out().returning(|_| Ok(()));
    app(server, saying_yes())
}

#[test]
fn a_catalogue_that_fails_leaves_someone_signed_in_who_can_sign_out() {
    let mut app = start::<NoCatalogue>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.wait_for("text:The server could not answer. Try again later.")
        .expect("what a person is told");
    app.press(&id(SIGN_OUT_TEST_ID))
        .expect("sign-out is pressed");
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered again");
}

#[component]
fn OnADesktop() -> impl IntoElement {
    let online = Online::with(
        Arc::new(MockServer::new()),
        Arc::new(MockGoogle::new()),
        config(),
    )
    .expect("a handle");
    cymbra_window_with(
        Keys::From(Inbox::new()),
        Some(Backend {
            online,
            browser: Browser::Unavailable,
        }),
    )
}

#[test]
fn a_desktop_app_built_without_its_google_client_does_not_offer_signing_in() {
    let mut app = start::<OnADesktop>();
    app.wait_for("text:Signing in on a desktop needs its Google client: see HUB.md.")
        .expect("why there is no button");
    assert_eq!(app.screen().matches(&id(SIGN_IN_TEST_ID)), Ok(false));
}

/// What `name` is in the page asked of Google, as the browser would read it.
fn asked(page: &str, name: &str) -> String {
    page.split(['?', '&'])
        .find_map(|pair| pair.strip_prefix(&format!("{name}=")))
        .expect("the page asks for it")
        .replace("%3A", ":")
        .replace("%2F", "/")
}

/// A person's own browser in which they say yes: Google sends it to the port
/// the page named, with the attempt's `state` and a one-time code.
fn a_browser_coming_back_to_the_port() -> Browser {
    Browser::Port(Opens::Scripted(Arc::new(|page| {
        use std::io::{Read, Write};

        let (address, state) = (asked(page, "redirect_uri"), asked(page, "state"));
        let port = address
            .strip_prefix("http://")
            .expect("a port of this machine")
            .to_owned();
        std::thread::spawn(move || {
            let mut stream = std::net::TcpStream::connect(&port).expect("the port is open");
            write!(
                stream,
                "GET /?state={state}&code=one-time HTTP/1.1\r\nHost: {port}\r\n\r\n"
            )
            .expect("the request is sent");
            let mut reply = String::new();
            let _ = stream.read_to_string(&mut reply);
        });
        true
    })))
}

#[component]
fn OnADesktopWithItsClient() -> impl IntoElement {
    let mut server = MockServer::new();
    server.expect_sign_in().returning(|_| Ok(tokens()));
    server.expect_catalog().returning(|_, _| Ok(page()));
    app_built(
        server,
        a_browser_coming_back_to_the_port(),
        desktop_config(),
    )
}

#[test]
fn a_desktop_signs_in_through_the_persons_own_browser() {
    let mut app = start::<OnADesktopWithItsClient>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.wait_for("text:1234 scores in the catalogue · the first 2")
        .expect("the catalogue's size");
    app.wait_for("text:Gymnopédie No. 1").expect("a score");
    app.wait_for(&id(SIGN_OUT_TEST_ID))
        .expect("signing out is offered");
    assert_eq!(app.screen().matches(&id(GIVE_UP_TEST_ID)), Ok(false));
}

#[component]
fn OnADesktopLeftWaiting() -> impl IntoElement {
    // The page opens, and the person closes its tab: nothing comes back.
    app_built(
        MockServer::new(),
        Browser::Port(Opens::Scripted(Arc::new(|_| true))),
        desktop_config(),
    )
}

#[test]
fn a_desktop_sign_in_nobody_comes_back_from_can_be_given_up() {
    let mut app = start::<OnADesktopLeftWaiting>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.wait_for("text:Waiting for your browser…")
        .expect("the app says what it waits for");
    app.press(&id(GIVE_UP_TEST_ID)).expect("it is given up");
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered again");
    assert!(!app.shows("Signing in did not complete."));
}

#[component]
fn OnADesktopWithoutABrowser() -> impl IntoElement {
    app_built(
        MockServer::new(),
        Browser::Port(Opens::Scripted(Arc::new(|_| false))),
        desktop_config(),
    )
}

#[test]
fn a_browser_that_does_not_open_is_told() {
    let mut app = start::<OnADesktopWithoutABrowser>();
    app.press(&id(SIGN_IN_TEST_ID)).expect("sign-in is pressed");
    app.wait_for("text:The browser could not be opened.")
        .expect("what went wrong");
    app.wait_for(&id(SIGN_IN_TEST_ID))
        .expect("signing in is offered again");
}

#[component]
fn Played() -> impl IntoElement {
    cymbra_window(Keys::From(Inbox::new()))
}

#[test]
fn the_app_a_test_plays_has_no_hub() {
    let app = start::<Played>();
    assert_eq!(app.screen().matches(&id(HUB_TEST_ID)), Ok(false));
}
