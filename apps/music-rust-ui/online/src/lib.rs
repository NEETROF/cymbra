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

//! The app's backend, as a Rust app reaches it: is the server there, who is this
//! person, what is in the catalogue.
//!
//! The contract is the backend's own `.proto` files, compiled into a tonic client
//! by `build.rs` — the Flutter app generates its Dart client from the same files.
//! Nothing here knows of a screen: a shell asks, and awaits the answer from
//! whatever runs its own tasks ([`Online`] owns the threads the network needs).
//!
//! What is deliberately not here, because this is a trial: the session is kept in
//! memory only (nothing is written to the device), it is not refreshed when it
//! expires, and no score is downloaded — reading one counts against the account's
//! daily allowance.

pub mod flow;
mod google;
mod grpc;
pub mod loopback;

use std::fmt;
use std::future::Future;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};

use async_trait::async_trait;
use tokio::runtime::Runtime;
use tokio::sync::oneshot;

/// The backend's contract, as `build.rs` compiles it.
#[allow(clippy::all, clippy::pedantic, missing_docs, unreachable_pub)]
pub(crate) mod proto {
    pub(crate) mod auth {
        tonic::include_proto!("cymbra.auth.v1");
    }
    pub(crate) mod flags {
        tonic::include_proto!("cymbra.flags.v1");
    }
    pub(crate) mod music {
        tonic::include_proto!("cymbra.music.v1");
    }
}

/// The app the session is asked for: what the backend calls an audience.
pub const APP: &str = "music";

/// The Flutter app's identifier on iOS and Android, which its Google client is
/// registered for (`PRODUCT_BUNDLE_IDENTIFIER` in `apps/music/ios`).
pub const APP_ID: &str = "com.cymbra.music";

/// How many scores of the catalogue are asked for.
pub const PAGE: u32 = 20;

/// Where the backend is, and which Google clients sign in.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Config {
    /// The server's address, as a URL: `https://api.example.com:443`.
    pub endpoint: String,
    /// The Google client of the app itself: who asks for the identity.
    pub google_client: String,
    /// The Google client the backend trusts: whom the identity is made out to.
    pub google_audience: String,
    /// The app's identifier, as Google knows that client's app
    /// (`com.example.app`): the scheme of the address a sign-in comes back to.
    pub app_id: String,
    /// The Google client a desktop signs in with, when the app was built with
    /// one: without it, signing in is a phone's only.
    pub desktop: Option<Desktop>,
}

/// Google's "desktop" kind of client: the only kind allowed to come back to a
/// port of the machine ([`flow`]).
#[derive(Clone, PartialEq, Eq)]
pub struct Desktop {
    pub client: String,
    /// What Google calls this client's secret and does not treat as one — it
    /// ships inside every desktop app. Kept out of logs all the same.
    pub secret: String,
}

impl fmt::Debug for Desktop {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Desktop")
            .field("client", &self.client)
            .finish_non_exhaustive()
    }
}

impl Desktop {
    /// The client those two values make, if both are there.
    pub fn of(client: Option<&str>, secret: Option<&str>) -> Option<Self> {
        let filled = |value: Option<&str>| {
            value
                .map(str::trim)
                .filter(|value| !value.is_empty())
                .map(str::to_owned)
        };
        Some(Self {
            client: filled(client)?,
            secret: filled(secret)?,
        })
    }
}

impl Config {
    /// The Flutter app's own environment file, read when this crate was built
    /// (see `build.rs`), and the desktop Google client of the environment the
    /// build ran in — `DESKTOP_GOOGLE_CLIENT_ID` and
    /// `DESKTOP_GOOGLE_CLIENT_SECRET`, the names the Flutter app is built with.
    pub fn bundled() -> Self {
        let scheme = if env!("CYMBRA_GRPC_SECURE") == "true" {
            "https"
        } else {
            "http"
        };
        Self {
            endpoint: format!(
                "{scheme}://{}:{}",
                env!("CYMBRA_GRPC_HOST"),
                env!("CYMBRA_GRPC_PORT")
            ),
            google_client: env!("GOOGLE_CLIENT_ID").to_owned(),
            google_audience: env!("GOOGLE_SERVER_CLIENT_ID").to_owned(),
            app_id: APP_ID.to_owned(),
            desktop: Desktop::of(
                option_env!("DESKTOP_GOOGLE_CLIENT_ID"),
                option_env!("DESKTOP_GOOGLE_CLIENT_SECRET"),
            ),
        }
    }

    /// The server's name, for a person to read: the address without its scheme.
    pub fn host(&self) -> &str {
        self.endpoint
            .split_once("://")
            .map_or(self.endpoint.as_str(), |(_, host)| host)
    }
}

/// Why something asked of the backend did not happen.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Failure {
    /// The server could not be reached, or did not answer in time.
    Unreachable(String),
    /// The server answered, and said no to this caller.
    Refused(String),
    /// Signing in was given up, or what came back is not what was asked for.
    SignIn(String),
    /// Anything else the server answered that is not what was asked for.
    Server(String),
}

impl fmt::Display for Failure {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unreachable(why) => write!(f, "the server could not be reached: {why}"),
            Self::Refused(why) => write!(f, "the server refused: {why}"),
            Self::SignIn(why) => write!(f, "signing in did not complete: {why}"),
            Self::Server(why) => write!(f, "the server answered an error: {why}"),
        }
    }
}

impl std::error::Error for Failure {}

/// A session: what the backend hands out once it knows who is there.
#[derive(Clone, PartialEq, Eq)]
pub struct Tokens {
    /// Sent with every call made in the person's name. Short-lived.
    pub access: String,
    /// What a new access token is asked with; also what signing out revokes.
    pub refresh: String,
}

impl fmt::Debug for Tokens {
    // Never in a log, whatever is printed around it.
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Tokens(..)")
    }
}

/// One score of the public catalogue, without its notes.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Hit {
    pub id: String,
    pub title: String,
    /// Empty when the catalogue names none.
    pub composer: String,
    /// `beginner`, `intermediate` or `advanced`, when the catalogue says.
    pub level: Option<String>,
}

/// A page of the catalogue.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct Catalog {
    pub hits: Vec<Hit>,
    /// How many scores the catalogue holds in all, this page or not.
    pub total: u32,
}

/// The backend. The seam a test replaces: nothing above it touches the network.
#[cfg_attr(any(test, feature = "mock"), mockall::automock)]
#[async_trait]
pub trait Server: Send + Sync {
    /// How many feature flags the server holds for the app — a question anyone
    /// may ask, signed in or not: the proof that the server is there.
    async fn flags(&self) -> Result<usize, Failure>;
    /// A session for whoever `id_token` (an identity signed by Google) names.
    async fn sign_in(&self, id_token: String) -> Result<Tokens, Failure>;
    /// The first `limit` scores of the catalogue, asked in the name of `access`.
    async fn catalog(&self, access: String, limit: u32) -> Result<Catalog, Failure>;
    /// End the session `refresh` belongs to.
    async fn sign_out(&self, refresh: String) -> Result<(), Failure>;
}

/// Google's side of signing in, after the person has said yes in a browser.
#[cfg_attr(any(test, feature = "mock"), mockall::automock)]
#[async_trait]
pub trait Google: Send + Sync {
    /// The person's identity token, for the code Google redirected with.
    async fn identity(&self, exchange: flow::Exchange) -> Result<String, Failure>;
}

/// The handle a shell keeps: every question it has for the backend.
///
/// Cloning it gives another handle on the same connection and the same session.
#[derive(Clone)]
pub struct Online {
    runtime: Arc<Runtime>,
    server: Arc<dyn Server>,
    google: Arc<dyn Google>,
    config: Arc<Config>,
    session: Arc<Mutex<Option<Tokens>>>,
}

impl Online {
    /// The real thing. Nothing is sent yet: the connection is made by the first
    /// question.
    pub fn open(config: Config) -> Result<Self, Failure> {
        let runtime = runtime()?;
        let server = {
            // tonic sets its connection up as a task of the runtime it is in.
            let _inside = runtime.enter();
            grpc::Grpc::new(&config)?
        };
        Ok(Self::assemble(
            runtime,
            Arc::new(server),
            Arc::new(google::Accounts::new()?),
            config,
        ))
    }

    /// The same handle over a server and a Google of the caller's: how a test
    /// drives everything above the network.
    pub fn with(
        server: Arc<dyn Server>,
        google: Arc<dyn Google>,
        config: Config,
    ) -> Result<Self, Failure> {
        Ok(Self::assemble(runtime()?, server, google, config))
    }

    fn assemble(
        runtime: Runtime,
        server: Arc<dyn Server>,
        google: Arc<dyn Google>,
        config: Config,
    ) -> Self {
        Self {
            runtime: Arc::new(runtime),
            server,
            google,
            config: Arc::new(config),
            session: Arc::default(),
        }
    }

    pub fn config(&self) -> &Config {
        &self.config
    }

    fn session(&self) -> MutexGuard<'_, Option<Tokens>> {
        // A panic while the lock was held leaves a session that is still one.
        self.session.lock().unwrap_or_else(PoisonError::into_inner)
    }

    /// Whether someone is signed in.
    pub fn signed_in(&self) -> bool {
        self.session().is_some()
    }

    /// Ask the server whether it is there: how many flags it holds for the app.
    pub async fn reach(&self) -> Result<usize, Failure> {
        let server = self.server.clone();
        self.run(async move { server.flags().await }).await
    }

    /// A new attempt at signing in: the page to show the person, and what to
    /// check when Google sends them back.
    pub fn attempt(&self) -> Result<flow::Attempt, Failure> {
        flow::Attempt::new(&self.config)
    }

    /// A desktop's attempt: a port of this machine is opened for the browser to
    /// come back to, and the page asks Google to send it there. Refused when
    /// the app was built without a desktop Google client.
    pub async fn attempt_through_port(&self) -> Result<(flow::Attempt, loopback::Door), Failure> {
        if self.config.desktop.is_none() {
            return Err(Failure::SignIn("no desktop Google client".to_owned()));
        }
        let door = self.run(loopback::Door::open()).await?;
        let attempt = flow::Attempt::through_port(&self.config, door.port())
            .ok_or_else(|| Failure::SignIn("no desktop Google client".to_owned()))??;
        Ok((attempt, door))
    }

    /// Wait at `door` for the person's browser: the address it came back to, or
    /// `None` — they gave up ([`loopback::Shut`]), or never came.
    pub async fn came_back(&self, door: loopback::Door) -> Option<String> {
        self.run(async move { Ok(door.came_back(loopback::PATIENCE).await) })
            .await
            .ok()
            .flatten()
    }

    /// The rest of signing in, once the browser came back to `redirect`: Google
    /// names the person, the backend opens a session, and the catalogue is read
    /// with it.
    pub async fn sign_in(
        &self,
        attempt: flow::Attempt,
        redirect: String,
    ) -> Result<Catalog, Failure> {
        let exchange = attempt.exchange(&redirect)?;
        let (server, google, session) = (
            self.server.clone(),
            self.google.clone(),
            self.session.clone(),
        );
        self.run(async move {
            let id_token = google.identity(exchange).await?;
            let tokens = server.sign_in(id_token).await?;
            let catalog = server.catalog(tokens.access.clone(), PAGE).await;
            // Signed in even if the catalogue then fails: signing out still has
            // a session to end.
            *session.lock().unwrap_or_else(PoisonError::into_inner) = Some(tokens);
            catalog
        })
        .await
    }

    /// Forget the session, and have the server end it. The device forgets it
    /// whatever the server answers.
    pub async fn sign_out(&self) -> Result<(), Failure> {
        let Some(tokens) = self.session().take() else {
            return Ok(());
        };
        let server = self.server.clone();
        self.run(async move { server.sign_out(tokens.refresh).await })
            .await
    }

    /// Run `question` on the network's threads; the answer can be awaited from
    /// any thread, by any executor.
    async fn run<T: Send + 'static>(
        &self,
        question: impl Future<Output = Result<T, Failure>> + Send + 'static,
    ) -> Result<T, Failure> {
        let (answer, answered) = oneshot::channel();
        self.runtime.spawn(async move {
            // Nobody waiting any more is not an error.
            let _ = answer.send(question.await);
        });
        answered
            .await
            .unwrap_or_else(|_| Err(Failure::Server("the question was dropped".to_owned())))
    }
}

/// One thread is plenty for a handful of calls.
fn runtime() -> Result<Runtime, Failure> {
    tokio::runtime::Builder::new_multi_thread()
        .worker_threads(1)
        .thread_name("cymbra-online")
        .enable_all()
        .build()
        .map_err(|error| Failure::Unreachable(format!("no thread for the network: {error}")))
}

#[cfg(test)]
mod tests {
    use mockall::predicate::eq;

    use super::*;

    fn config() -> Config {
        Config {
            endpoint: "https://api.example.com:443".to_owned(),
            google_client: "123-app.apps.googleusercontent.com".to_owned(),
            google_audience: "123-server.apps.googleusercontent.com".to_owned(),
            app_id: "com.example.app".to_owned(),
            desktop: None,
        }
    }

    /// Await `answer` the way a shell does: from a thread that is not the
    /// network's, on an executor that is not tokio's multi-threaded one.
    fn wait<T>(answer: impl Future<Output = T>) -> T {
        tokio::runtime::Builder::new_current_thread()
            .build()
            .expect("a thread to wait on")
            .block_on(answer)
    }

    fn online(server: MockServer, google: MockGoogle) -> Online {
        Online::with(Arc::new(server), Arc::new(google), config()).expect("a handle")
    }

    /// The address Google sends the browser back to for `attempt`.
    fn came_back(attempt: &flow::Attempt) -> String {
        let state = url::Url::parse(attempt.url())
            .expect("a URL")
            .query_pairs()
            .find(|(key, _)| key == "state")
            .map(|(_, value)| value.into_owned())
            .expect("a state");
        format!(
            "{}:/oauthredirect?state={state}&code=one-time",
            attempt.callback_scheme()
        )
    }

    fn tokens() -> Tokens {
        Tokens {
            access: "access".to_owned(),
            refresh: "refresh".to_owned(),
        }
    }

    fn page() -> Catalog {
        Catalog {
            hits: vec![Hit {
                id: "a".to_owned(),
                title: "Gymnopédie No. 1".to_owned(),
                composer: "Erik Satie".to_owned(),
                level: Some("beginner".to_owned()),
            }],
            total: 1234,
        }
    }

    /// A Google that names someone, once, for the one-time code.
    fn google_naming_someone() -> MockGoogle {
        let mut google = MockGoogle::new();
        google
            .expect_identity()
            .withf(|exchange| {
                exchange.code == "one-time"
                    && exchange.client == "123-app.apps.googleusercontent.com"
                    && exchange.audience.as_deref() == Some("123-server.apps.googleusercontent.com")
                    && exchange.secret.is_none()
            })
            .times(1)
            .returning(|_| Ok("identity".to_owned()));
        google
    }

    fn desktop() -> Desktop {
        Desktop {
            client: "123-desktop.apps.googleusercontent.com".to_owned(),
            secret: "not-a-secret".to_owned(),
        }
    }

    #[test]
    fn a_desktop_client_is_both_of_its_values_or_nothing() {
        assert_eq!(
            Desktop::of(
                Some(" 123-desktop.apps.googleusercontent.com "),
                Some("not-a-secret")
            ),
            Some(desktop())
        );
        assert_eq!(Desktop::of(Some("123"), None), None);
        assert_eq!(Desktop::of(None, Some("not-a-secret")), None);
        assert_eq!(Desktop::of(Some("123"), Some("  ")), None);
        // What Google calls a secret is in no log.
        assert!(!format!("{:?}", desktop()).contains("not-a-secret"));
    }

    #[test]
    fn a_desktop_signs_in_through_a_port_of_the_machine() {
        use std::io::{Read, Write};

        let mut server = MockServer::new();
        server
            .expect_sign_in()
            .with(eq("identity".to_owned()))
            .times(1)
            .returning(|_| Ok(tokens()));
        server.expect_catalog().returning(|_, _| Ok(page()));
        let mut google = MockGoogle::new();
        google
            .expect_identity()
            .withf(|exchange| {
                exchange.code == "one-time"
                    && exchange.client == "123-desktop.apps.googleusercontent.com"
                    && exchange.secret.as_deref() == Some("not-a-secret")
                    && exchange.audience.is_none()
                    && exchange.redirect.starts_with("http://127.0.0.1:")
            })
            .times(1)
            .returning(|_| Ok("identity".to_owned()));
        let online = Online::with(
            Arc::new(server),
            Arc::new(google),
            Config {
                desktop: Some(desktop()),
                ..config()
            },
        )
        .expect("a handle");

        let (attempt, door) = wait(online.attempt_through_port()).expect("a port");
        let page_asked = url::Url::parse(attempt.url()).expect("a URL");
        let asked = |name: &str| {
            page_asked
                .query_pairs()
                .find(|(key, _)| key == name)
                .map(|(_, value)| value.into_owned())
                .expect(name)
        };
        let (redirect, state) = (asked("redirect_uri"), asked("state"));
        assert_eq!(redirect, format!("http://127.0.0.1:{}", door.port()));

        // The person's browser, sent back by Google.
        let browser = std::thread::spawn({
            let port = door.port();
            move || {
                let mut stream =
                    std::net::TcpStream::connect(("127.0.0.1", port)).expect("the port is open");
                write!(
                    stream,
                    "GET /?state={state}&code=one-time HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n"
                )
                .expect("the request is sent");
                let mut reply = String::new();
                stream
                    .read_to_string(&mut reply)
                    .expect("the reply is read");
                reply
            }
        });
        let came_back_to = wait(online.came_back(door)).expect("the browser came back");
        assert!(
            browser
                .join()
                .expect("the browser's thread ends")
                .contains("Back to Cymbra")
        );
        assert_eq!(wait(online.sign_in(attempt, came_back_to)), Ok(page()));
        assert!(online.signed_in());
    }

    #[test]
    fn without_a_desktop_client_no_port_is_opened_and_giving_up_shuts_one() {
        let online_without = online(MockServer::new(), MockGoogle::new());
        assert!(matches!(
            wait(online_without.attempt_through_port()),
            Err(Failure::SignIn(_))
        ));

        let online = Online::with(
            Arc::new(MockServer::new()),
            Arc::new(MockGoogle::new()),
            Config {
                desktop: Some(desktop()),
                ..config()
            },
        )
        .expect("a handle");
        let (_attempt, door) = wait(online.attempt_through_port()).expect("a port");
        door.shut().now();
        assert_eq!(wait(online.came_back(door)), None);
        assert!(!online.signed_in());
    }

    #[test]
    fn reaching_the_server_is_one_question_anyone_may_ask() {
        let mut server = MockServer::new();
        server.expect_flags().times(1).returning(|| Ok(67));
        let online = online(server, MockGoogle::new());
        assert_eq!(wait(online.reach()), Ok(67));
        assert!(!online.signed_in());
    }

    #[test]
    fn signing_in_names_the_person_opens_a_session_and_reads_the_catalogue_with_it() {
        let mut server = MockServer::new();
        server
            .expect_sign_in()
            .with(eq("identity".to_owned()))
            .times(1)
            .returning(|_| Ok(tokens()));
        server
            .expect_catalog()
            .with(eq("access".to_owned()), eq(PAGE))
            .times(1)
            .returning(|_, _| Ok(page()));
        let online = online(server, google_naming_someone());

        let attempt = online.attempt().expect("an attempt");
        let redirect = came_back(&attempt);
        assert_eq!(wait(online.sign_in(attempt, redirect)), Ok(page()));
        assert!(online.signed_in());
    }

    #[test]
    fn an_answer_that_is_not_to_the_attempt_asks_nothing_of_anyone() {
        // No expectation: a call to either would fail the test.
        let online = online(MockServer::new(), MockGoogle::new());
        let attempt = online.attempt().expect("an attempt");
        let redirect = format!(
            "{}:/oauthredirect?state=someone-else&code=one-time",
            attempt.callback_scheme()
        );
        assert_eq!(
            wait(online.sign_in(attempt, redirect)),
            Err(Failure::SignIn(
                "the answer is not to this attempt".to_owned()
            ))
        );
        assert!(!online.signed_in());
    }

    #[test]
    fn a_google_that_names_no_one_never_reaches_the_backend() {
        let mut google = MockGoogle::new();
        google
            .expect_identity()
            .times(1)
            .returning(|_| Err(Failure::SignIn("invalid_grant".to_owned())));
        let online = online(MockServer::new(), google);
        let attempt = online.attempt().expect("an attempt");
        let redirect = came_back(&attempt);
        assert_eq!(
            wait(online.sign_in(attempt, redirect)),
            Err(Failure::SignIn("invalid_grant".to_owned()))
        );
        assert!(!online.signed_in());
    }

    #[test]
    fn a_backend_that_trusts_no_such_identity_leaves_nobody_signed_in() {
        let mut server = MockServer::new();
        server
            .expect_sign_in()
            .times(1)
            .returning(|_| Err(Failure::Refused("unknown audience".to_owned())));
        let online = online(server, google_naming_someone());
        let attempt = online.attempt().expect("an attempt");
        let redirect = came_back(&attempt);
        assert_eq!(
            wait(online.sign_in(attempt, redirect)),
            Err(Failure::Refused("unknown audience".to_owned()))
        );
        assert!(!online.signed_in());
    }

    #[test]
    fn signing_out_ends_the_session_once_and_forgets_it_whatever_the_server_says() {
        let mut server = MockServer::new();
        server.expect_sign_in().returning(|_| Ok(tokens()));
        // The catalogue failing does not undo the session: there is one to end.
        server
            .expect_catalog()
            .returning(|_, _| Err(Failure::Unreachable("no route".to_owned())));
        server
            .expect_sign_out()
            .with(eq("refresh".to_owned()))
            .times(1)
            .returning(|_| Err(Failure::Unreachable("no route".to_owned())));
        let online = online(server, google_naming_someone());
        let attempt = online.attempt().expect("an attempt");
        let redirect = came_back(&attempt);
        assert_eq!(
            wait(online.sign_in(attempt, redirect)),
            Err(Failure::Unreachable("no route".to_owned()))
        );
        assert!(online.signed_in());

        assert_eq!(
            wait(online.sign_out()),
            Err(Failure::Unreachable("no route".to_owned()))
        );
        assert!(!online.signed_in());
        // Nobody is signed in: nothing is asked of the server.
        assert_eq!(wait(online.sign_out()), Ok(()));
    }

    #[test]
    fn the_bundled_environment_is_the_app_s() {
        let config = Config::bundled();
        assert!(config.endpoint.starts_with("http"));
        assert_eq!(
            config.endpoint,
            format!(
                "{}://{}",
                config.endpoint.split("://").next().unwrap_or(""),
                config.host()
            )
        );
        assert!(
            config
                .google_client
                .ends_with(".apps.googleusercontent.com")
        );
        assert!(
            config
                .google_audience
                .ends_with(".apps.googleusercontent.com")
        );
        assert_ne!(config.google_client, config.google_audience);
        assert_eq!(config.app_id, APP_ID);
        // The real handle is built without anything being sent.
        let online = Online::open(config.clone()).expect("a handle");
        assert_eq!(online.config(), &config);
    }

    #[test]
    fn a_session_is_never_printed_and_a_failure_says_which_kind_it_is() {
        assert_eq!(format!("{:?}", tokens()), "Tokens(..)");
        for (failure, begins) in [
            (
                Failure::Unreachable("x".to_owned()),
                "the server could not be reached",
            ),
            (Failure::Refused("x".to_owned()), "the server refused"),
            (
                Failure::SignIn("x".to_owned()),
                "signing in did not complete",
            ),
            (
                Failure::Server("x".to_owned()),
                "the server answered an error",
            ),
        ] {
            assert!(failure.to_string().starts_with(begins), "{failure}");
        }
    }
}
