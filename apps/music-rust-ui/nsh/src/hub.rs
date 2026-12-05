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

//! The hub: the app's online catalogue, which the backend opens to an account —
//! what the library of [`crate::library`] left out.
//!
//! A trial of three things an app made with nsh has to be able to do: reach the
//! backend (gRPC over TLS), sign someone in with Google (a browser sheet, through
//! nsh's own `nsh-oauth2`; on a desktop, the person's own browser and a port of
//! the machine), and read something in their name (the first scores of the
//! catalogue). The network itself is `music-ui-online`; this is its screen.
//!
//! Nothing is asked of the server until someone presses, and no score is opened:
//! reading one counts against the account's daily allowance.

use std::sync::{Arc, Mutex, PoisonError};

#[cfg(test)]
use music_ui_online::Desktop;
use music_ui_online::flow::Attempt;
use music_ui_online::loopback::Shut;
use music_ui_online::{Catalog, Config, Failure, Hit, Online};
use nsh_core::prelude::*;

use crate::inbox::Inbox;
use crate::theme::{self, c};

/// The `testID` of the section.
pub const HUB_TEST_ID: &str = "hub";
/// The `testID` of the button that asks the server whether it is there.
pub const REACH_TEST_ID: &str = "hub-reach";
pub const SIGN_IN_TEST_ID: &str = "hub-sign-in";
pub const SIGN_OUT_TEST_ID: &str = "hub-sign-out";
/// The `testID` of the button that gives a sign-in up, where the app can tell
/// no other way: on a desktop, the page is in a browser the app does not see.
pub const GIVE_UP_TEST_ID: &str = "hub-give-up";

/// The scheme of the address a sign-in comes back to. On Android the app has to
/// claim it twice: to the system (the manifest) and to nsh (the root).
pub const SIGN_IN_SCHEME: &str = music_ui_online::APP_ID;

/// A test's browser: given the page and the scheme of the address to come back
/// to, where the browser came back — or `None`, the person having given up.
pub type Script = dyn Fn(&str, &str) -> Option<String> + Send + Sync;

/// A test's way of opening a page in the person's browser: given the page,
/// whether it opened.
pub type Open = dyn Fn(&str) -> bool + Send + Sync;

/// What opens a page in the person's own browser.
#[derive(Clone)]
pub enum Opens {
    /// The system, asked through nsh.
    System,
    /// A test's.
    Scripted(Arc<Open>),
}

/// Where a person signs in.
#[derive(Clone)]
pub enum Browser {
    /// The platform's own sign-in page: a sheet over the app on iOS, a browser
    /// tab on Android.
    System,
    /// A desktop's: the person's own browser, which comes back to a port of
    /// the machine. (nsh's module would have it come back to the app's address,
    /// which goes to whichever installed app registered it — the Flutter app,
    /// if it is there, and nobody for a program started from a terminal.)
    Port(Opens),
    /// Signing in is not offered: a desktop app built without the Google client
    /// a desktop needs.
    Unavailable,
    /// A test's.
    Scripted(Arc<Script>),
}

/// What shuts the port a desktop sign-in waits at, while one does.
type WayOut = Arc<Mutex<Option<Shut>>>;

impl Browser {
    pub fn of_this_platform(config: &Config) -> Self {
        Self::of(cfg!(any(target_os = "ios", target_os = "android")), config)
    }

    fn of(phone: bool, config: &Config) -> Self {
        match (phone, &config.desktop) {
            (true, _) => Self::System,
            (false, Some(_)) => Self::Port(Opens::System),
            (false, None) => Self::Unavailable,
        }
    }

    /// Take the person through signing in: the attempt, and the address their
    /// browser came back to — `None` if they gave up, or what to tell them when
    /// it could not even start.
    async fn ask(
        &self,
        online: &Online,
        way_out: &WayOut,
    ) -> Result<Option<(Attempt, String)>, &'static str> {
        let Self::Port(opens) = self else {
            let attempt = online.attempt().map_err(|failure| words(&failure))?;
            let came_back_to = self.show(&attempt).await?;
            return Ok(came_back_to.map(|address| (attempt, address)));
        };
        let (attempt, door) = online
            .attempt_through_port()
            .await
            .map_err(|failure| words(&failure))?;
        let shown = match opens {
            Opens::System => open_url(attempt.url()).await,
            Opens::Scripted(open) => open(attempt.url()),
        };
        if !shown {
            // The port closes with its door.
            return Err("The browser could not be opened.");
        }
        let lock = || way_out.lock().unwrap_or_else(PoisonError::into_inner);
        *lock() = Some(door.shut());
        let came_back_to = online.came_back(door).await;
        *lock() = None;
        Ok(came_back_to.map(|address| (attempt, address)))
    }

    /// Show `attempt`'s page and wait for the person: the address they came back
    /// to, `None` if they gave up, or what to tell them when the page never
    /// showed.
    async fn show(&self, attempt: &Attempt) -> Result<Option<String>, &'static str> {
        match self {
            Self::System => {
                // A session of its own, sharing nothing with the person's
                // browser: they sign in from scratch, and iOS has no "wants to
                // use google.com to sign in" question to ask first.
                let request =
                    nsh_oauth2::AuthSessionRequest::new(attempt.url(), attempt.callback_scheme())
                        .ephemeral(true);
                match nsh_oauth2::open_auth_session(request).await {
                    Ok(nsh_oauth2::AuthSessionOutcome::Completed(address)) => Ok(Some(address)),
                    Ok(_) => Ok(None),
                    Err(error) => {
                        log::warn!("the sign-in page: {} ({:?})", error.message, error.code);
                        Err("The sign-in page could not be opened.")
                    }
                }
            }
            Self::Port(_) | Self::Unavailable => Err(NOT_HERE),
            Self::Scripted(script) => Ok(script(attempt.url(), attempt.callback_scheme())),
        }
    }
}

const NOT_HERE: &str = "Signing in on a desktop needs its Google client: see HUB.md.";

/// What the hub talks to.
#[derive(Clone)]
pub struct Backend {
    pub online: Online,
    pub browser: Browser,
}

impl Backend {
    /// The backend the Flutter app is built for, and this platform's browser.
    /// `None` (and a line in the log) if the network cannot even be set up: the
    /// app then runs as it did without a hub.
    pub fn bundled() -> Option<Self> {
        let config = Config::bundled();
        let browser = Browser::of_this_platform(&config);
        match Online::open(config) {
            Ok(online) => Some(Self { online, browser }),
            Err(failure) => {
                log::warn!("no hub: {failure}");
                None
            }
        }
    }
}

/// Whether the server is there, as far as anyone asked.
#[derive(Clone, PartialEq, Debug)]
enum Reach {
    Unasked,
    Asking,
    /// It answered: how many feature flags it holds for the app.
    Reached(usize),
    Failed(&'static str),
}

/// Who is there.
#[derive(Clone, PartialEq, Debug)]
enum Session {
    /// Nobody, and what went wrong the last time someone tried.
    Out(Option<&'static str>),
    /// Someone is at the sign-in page.
    Away,
    /// They came back: Google and the backend are being asked.
    Entering,
    /// Someone, and the catalogue read in their name — or why it was not.
    In(Result<Catalog, &'static str>),
}

/// What a press asks for.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Ask {
    Reach,
    SignIn,
    /// Stop waiting for a browser that will not come back.
    GiveUp,
    SignOut,
}

/// The hub's state, which outlives the library screen: a score is opened and
/// left, the session stays.
#[derive(Clone)]
pub(crate) struct Hub {
    backend: Backend,
    reach: Signal<Reach>,
    session: Signal<Session>,
    asks: Inbox<Ask>,
    way_out: WayOut,
}

impl Hub {
    /// Call inside the app's view: what is asked is answered by a task of that
    /// view, which lasts as long as the app — a task of the library's would end
    /// with it, a sign-in left half done.
    pub(crate) fn new(backend: Backend) -> Self {
        let hub = Self {
            backend,
            reach: signal(Reach::Unasked),
            session: signal(Session::Out(None)),
            asks: Inbox::new(),
            way_out: WayOut::default(),
        };
        let _asks = spawn({
            let hub = hub.clone();
            async move {
                loop {
                    for ask in hub.asks.next().await {
                        // Each on its own: the server can be asked whether it is
                        // there while someone is away at the sign-in page.
                        let _answer = spawn(hub.clone().answer(ask));
                    }
                }
            }
        });
        hub
    }

    async fn answer(self, ask: Ask) {
        let online = &self.backend.online;
        match ask {
            Ask::Reach => {
                self.reach.set(Reach::Asking);
                self.reach.set(match online.reach().await {
                    Ok(flags) => Reach::Reached(flags),
                    Err(failure) => Reach::Failed(words(&failure)),
                });
            }
            Ask::SignIn => {
                let session = self.sign_in().await;
                self.session.set(session);
            }
            Ask::GiveUp => {
                let shut = self
                    .way_out
                    .lock()
                    .unwrap_or_else(PoisonError::into_inner)
                    .take();
                // The sign-in that waits is what says so on screen.
                if let Some(shut) = shut {
                    shut.now();
                }
            }
            Ask::SignOut => {
                // The device has forgotten the session whatever the server says.
                if let Err(failure) = online.sign_out().await {
                    log::warn!("signing out: {failure}");
                }
                self.session.set(Session::Out(None));
            }
        }
    }

    async fn sign_in(&self) -> Session {
        let online = &self.backend.online;
        self.session.set(Session::Away);
        let asked = self.backend.browser.ask(online, &self.way_out).await;
        let (attempt, came_back_to) = match asked {
            Ok(Some(back)) => back,
            // Giving up is not a failure: nothing to say.
            Ok(None) => return Session::Out(None),
            Err(trouble) => return Session::Out(Some(trouble)),
        };
        self.session.set(Session::Entering);
        match online.sign_in(attempt, came_back_to).await {
            Ok(catalog) => Session::In(Ok(catalog)),
            // Signed in, the catalogue failing: there is a session to end.
            Err(failure) if online.signed_in() => Session::In(Err(words(&failure))),
            Err(failure) => Session::Out(Some(words(&failure))),
        }
    }
}

/// What a person is told. The cause goes to the log: a server's own words, or a
/// network library's, are not for a screen.
fn words(failure: &Failure) -> &'static str {
    log::warn!("the hub: {failure}");
    match failure {
        Failure::Unreachable(_) => "The server could not be reached. Check the connection.",
        Failure::Refused(_) => "The server did not accept this account.",
        Failure::SignIn(_) => "Signing in did not complete.",
        Failure::Server(_) => "The server could not answer. Try again later.",
    }
}

/// The section, above the library's shelves.
pub(crate) fn hub_view(hub: &Hub) -> AnyElement {
    let (reach, session) = (hub.reach, hub.session);
    let ask = {
        let asks = hub.asks.clone();
        move |ask: Ask| {
            let asks = asks.clone();
            move |_: &()| asks.push(ask)
        }
    };
    let offered = !matches!(hub.backend.browser, Browser::Unavailable);
    let by_port = matches!(hub.backend.browser, Browser::Port(_));
    let (sign_in, sign_out) = (ask(Ask::SignIn), ask(Ask::SignOut));
    let give_up = ask(Ask::GiveUp);
    view()
        .test_id(HUB_TEST_ID)
        .flex_col()
        .px(px(16.0))
        .pt(px(20.0))
        .gap_y(px(10.0))
        .child(
            text("ONLINE CATALOGUE")
                .text_size(px(15.0))
                .font_weight(FontWeight::EXTRA_BOLD)
                .letter_spacing(px(0.5))
                .text_color(c(theme::PRIMARY)),
        )
        .child(
            view()
                .flex_row()
                .flex_wrap()
                .items_center()
                .gap_x(px(12.0))
                .gap_y(px(8.0))
                .child(button(
                    REACH_TEST_ID,
                    "Check the server",
                    false,
                    ask(Ask::Reach),
                ))
                .child(dynamic({
                    let host = hub.backend.online.config().host().to_owned();
                    move || match reach.get() {
                        Reach::Unasked => note(host.clone()),
                        Reach::Asking => note(format!("Asking {host}…")),
                        Reach::Reached(flags) => {
                            good(format!("{host} answered · {flags} feature flags"))
                        }
                        Reach::Failed(trouble) => bad(trouble),
                    }
                })),
        )
        .child(dynamic(move || match session.get() {
            Session::Out(trouble) => {
                let mut row = view()
                    .flex_row()
                    .flex_wrap()
                    .items_center()
                    .gap_x(px(12.0))
                    .gap_y(px(8.0));
                row = if offered {
                    row.child(button(
                        SIGN_IN_TEST_ID,
                        "Sign in with Google",
                        true,
                        sign_in.clone(),
                    ))
                } else {
                    row.child(note(NOT_HERE))
                };
                if let Some(trouble) = trouble {
                    row = row.child(bad(trouble));
                }
                row.into_element()
            }
            // The page is in a browser the app does not see: closing its tab
            // tells the app nothing, so the way out is here.
            Session::Away if by_port => view()
                .flex_row()
                .flex_wrap()
                .items_center()
                .gap_x(px(12.0))
                .gap_y(px(8.0))
                .child(button(GIVE_UP_TEST_ID, "Cancel", false, give_up.clone()))
                .child(note("Waiting for your browser…"))
                .into_element(),
            Session::Away => note("Waiting for the sign-in page…").into_element(),
            Session::Entering => note("Signing in…").into_element(),
            Session::In(read) => {
                // Signing out comes before the catalogue: under twenty rows it
                // was a screen and a half away, and nobody found it.
                let page = view()
                    .flex_col()
                    .gap_y(px(8.0))
                    .child(view().flex_row().child(button(
                        SIGN_OUT_TEST_ID,
                        "Sign out",
                        false,
                        sign_out.clone(),
                    )));
                match read {
                    Ok(catalog) => shelf(page, &catalog),
                    Err(trouble) => page.child(bad(trouble)),
                }
                .into_element()
            }
        }))
        .into_element()
}

/// The page of the catalogue: how much there is, then a line per score.
fn shelf(page: View, catalog: &Catalog) -> View {
    let mut page = page.child(good(heading(catalog)));
    for hit in &catalog.hits {
        page = page.child(
            view()
                .flex_col()
                .px(px(14.0))
                .py(px(10.0))
                .rounded(px(12.0))
                .bg(c(theme::SURFACE_LOW))
                .child(
                    text(hit.title.clone())
                        .text_size(px(15.0))
                        .font_weight(FontWeight::BOLD)
                        .number_of_lines(1)
                        .text_color(c(theme::ON_SURFACE)),
                )
                .child(note(byline(hit))),
        );
    }
    page
}

/// "1234 scores in the catalogue · the first 20".
pub fn heading(catalog: &Catalog) -> String {
    let shown = catalog.hits.len();
    match catalog.total {
        0 => "The catalogue is empty".to_owned(),
        1 => "1 score in the catalogue".to_owned(),
        total if (total as usize) <= shown => format!("{total} scores in the catalogue"),
        total => format!("{total} scores in the catalogue · the first {shown}"),
    }
}

/// "Erik Satie · beginner", with whichever of the two the catalogue has.
pub fn byline(hit: &Hit) -> String {
    match (hit.composer.trim(), hit.level.as_deref()) {
        ("", None) => "Composer unknown".to_owned(),
        ("", Some(level)) => level.to_owned(),
        (composer, None) => composer.to_owned(),
        (composer, Some(level)) => format!("{composer} · {level}"),
    }
}

pub(crate) fn button(
    test_id: &str,
    label: &'static str,
    primary: bool,
    on_press: impl Fn(&()) + 'static,
) -> impl IntoElement {
    view()
        .test_id(test_id)
        .cursor_pointer()
        .on_press(on_press)
        .px(px(18.0))
        .py(px(9.0))
        .rounded_full()
        .bg(c(if primary {
            theme::PRIMARY_CONTAINER
        } else {
            theme::SURFACE_HIGH
        }))
        .child(
            text(label)
                .text_size(px(14.0))
                .font_weight(FontWeight::MEDIUM)
                .text_color(c(theme::ON_SURFACE)),
        )
}

fn line(words: impl Into<String>, color: u32) -> Text {
    text(words.into()).text_size(px(13.0)).text_color(c(color))
}

pub(crate) fn note(words: impl Into<String>) -> Text {
    line(words, theme::ON_SURFACE_VARIANT)
}

pub(crate) fn good(words: impl Into<String>) -> Text {
    line(words, theme::TERTIARY)
}

pub(crate) fn bad(words: impl Into<String>) -> Text {
    line(words, theme::ERROR)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hit(composer: &str, level: Option<&str>) -> Hit {
        Hit {
            id: "a".to_owned(),
            title: "A piece".to_owned(),
            composer: composer.to_owned(),
            level: level.map(str::to_owned),
        }
    }

    #[test]
    fn a_score_s_second_line_says_what_the_catalogue_knows() {
        assert_eq!(
            byline(&hit("Erik Satie", Some("beginner"))),
            "Erik Satie · beginner"
        );
        assert_eq!(byline(&hit("Erik Satie", None)), "Erik Satie");
        assert_eq!(byline(&hit(" ", Some("advanced"))), "advanced");
        assert_eq!(byline(&hit("", None)), "Composer unknown");
    }

    #[test]
    fn the_heading_counts_the_catalogue_and_says_when_it_shows_a_part() {
        let catalog = |shown: usize, total: u32| Catalog {
            hits: vec![hit("", None); shown],
            total,
        };
        assert_eq!(heading(&catalog(0, 0)), "The catalogue is empty");
        assert_eq!(heading(&catalog(1, 1)), "1 score in the catalogue");
        assert_eq!(heading(&catalog(3, 3)), "3 scores in the catalogue");
        assert_eq!(
            heading(&catalog(20, 1234)),
            "1234 scores in the catalogue · the first 20"
        );
    }

    #[test]
    fn a_failure_is_told_in_words_for_a_person() {
        for failure in [
            Failure::Unreachable("tcp connect error".to_owned()),
            Failure::Refused("unknown audience".to_owned()),
            Failure::SignIn("invalid_grant".to_owned()),
            Failure::Server("Internal: boom".to_owned()),
        ] {
            let told = words(&failure);
            // Nothing of the cause, which is the log's.
            for cause in ["tcp", "audience", "invalid_grant", "Internal"] {
                assert!(!told.contains(cause), "{told}");
            }
            assert!(told.ends_with('.'));
        }
    }

    #[test]
    fn signing_in_is_offered_where_the_answer_has_a_way_back_to_this_app() {
        let built = |desktop: Option<Desktop>| Config {
            endpoint: "https://api.example.com:443".to_owned(),
            google_client: "123-app.apps.googleusercontent.com".to_owned(),
            google_audience: "123-server.apps.googleusercontent.com".to_owned(),
            app_id: "com.example.app".to_owned(),
            desktop,
        };
        let (without, with) = (
            built(None),
            built(Desktop::of(Some("123-desktop"), Some("not-a-secret"))),
        );
        // A phone has its own sign-in page, whatever else the app was built with.
        assert!(matches!(Browser::of(true, &without), Browser::System));
        assert!(matches!(Browser::of(true, &with), Browser::System));
        // A desktop needs the one kind of client Google lets come back to a port.
        assert!(matches!(
            Browser::of(false, &with),
            Browser::Port(Opens::System)
        ));
        assert!(matches!(Browser::of(false, &without), Browser::Unavailable));
    }
}
