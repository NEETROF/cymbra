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

//! Signing in with Google from an app that holds no secret: the person says yes
//! in a browser, Google sends them back with a one-time code, and the code is
//! traded for their identity (RFC 8252, with the proof of RFC 7636 so that a code
//! read on the way back is worth nothing to anyone else).
//!
//! Only what can be decided without a network is here: the page to open, and
//! what to make of the address the browser came back to.
//!
//! The browser comes back one of two ways. On a phone, to an address only the
//! app answers (`com.example.app:/…`): [`Attempt::new`]. On a desktop, where any
//! installed app may have registered that address, to a port of this machine
//! the app listens on (`http://127.0.0.1:<port>`): [`Attempt::through_port`],
//! which Google only allows a client of its "desktop" kind — one that also has
//! to send what Google calls a secret and does not treat as one.

use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use sha2::{Digest, Sha256};
use url::Url;

use crate::{Config, Desktop, Failure};

/// Where the person says yes.
const AUTHORIZE: &str = "https://accounts.google.com/o/oauth2/v2/auth";
/// What is asked of them: who they are, nothing of their data.
const SCOPE: &str = "openid email profile";

/// One attempt at signing in. Used once: what it holds must never serve twice.
#[derive(Clone, PartialEq, Eq)]
pub struct Attempt {
    url: String,
    redirect: String,
    state: String,
    verifier: String,
    client: String,
    audience: Option<String>,
    secret: Option<String>,
}

/// What Google is given in exchange for the person's identity.
#[derive(Clone, PartialEq, Eq)]
pub struct Exchange {
    /// The one-time code the browser came back with.
    pub code: String,
    /// The secret only this attempt knows, whose hash went out with the request.
    pub verifier: String,
    /// The Google client that asked.
    pub client: String,
    /// The Google client the identity is made out to, when it is another.
    pub audience: Option<String>,
    /// What a "desktop" client has to send along (see the module's words).
    pub secret: Option<String>,
    /// The address Google was asked to come back to, repeated as it was.
    pub redirect: String,
}

/// Fresh secrets for one attempt: what proves the code is ours, and what ties
/// the answer to the question.
fn secrets() -> Result<([u8; 32], [u8; 16]), Failure> {
    let (mut verifier, mut state) = ([0_u8; 32], [0_u8; 16]);
    for secret in [&mut verifier[..], &mut state[..]] {
        getrandom::getrandom(secret)
            .map_err(|error| Failure::SignIn(format!("no random numbers: {error}")))?;
    }
    Ok((verifier, state))
}

impl Attempt {
    /// A new attempt that comes back to the app's own address, with secrets of
    /// its own: a phone's.
    pub fn new(config: &Config) -> Result<Self, Failure> {
        let (verifier, state) = secrets()?;
        Ok(Self::seeded(config, &verifier, &state))
    }

    /// The attempt those secrets make: what [`Attempt::new`] draws at random.
    pub fn seeded(config: &Config, verifier: &[u8], state: &[u8]) -> Self {
        // Google takes two schemes for an app's client: the client's name
        // backwards, and the app's identifier. The second is the short one —
        // nsh's sign-in module refuses a scheme of more than 64 bytes, which the
        // first is for any real client.
        let redirect = format!("{}:/oauthredirect", config.app_id);
        Self::made(
            &config.google_client,
            // Have the identity made out to the backend's client rather than to
            // the app's: what Google's own sign-in library asks for a server.
            Some(&config.google_audience),
            None,
            redirect,
            verifier,
            state,
        )
    }

    /// A new attempt that comes back to `port` of this machine: a desktop's.
    /// `None` when the app was built without a "desktop" Google client.
    pub fn through_port(config: &Config, port: u16) -> Option<Result<Self, Failure>> {
        let desktop = config.desktop.as_ref()?;
        Some(
            secrets().map(|(verifier, state)| {
                Self::seeded_through_port(desktop, port, &verifier, &state)
            }),
        )
    }

    /// The attempt those secrets make: what [`Attempt::through_port`] draws at
    /// random.
    pub fn seeded_through_port(
        desktop: &Desktop,
        port: u16,
        verifier: &[u8],
        state: &[u8],
    ) -> Self {
        Self::made(
            &desktop.client,
            // The backend trusts the desktop client by name: the identity stays
            // made out to it, as the Flutter app's is on Windows and Linux.
            None,
            Some(desktop.secret.clone()),
            format!("http://127.0.0.1:{port}"),
            verifier,
            state,
        )
    }

    fn made(
        client: &str,
        audience: Option<&str>,
        secret: Option<String>,
        redirect: String,
        verifier: &[u8],
        state: &[u8],
    ) -> Self {
        let verifier = URL_SAFE_NO_PAD.encode(verifier);
        let state = URL_SAFE_NO_PAD.encode(state);
        let challenge = URL_SAFE_NO_PAD.encode(Sha256::digest(verifier.as_bytes()));
        let mut url = Url::parse(AUTHORIZE).expect("a constant address");
        {
            let mut asked = url.query_pairs_mut();
            asked
                .append_pair("client_id", client)
                .append_pair("redirect_uri", &redirect)
                .append_pair("response_type", "code")
                .append_pair("scope", SCOPE)
                .append_pair("code_challenge", &challenge)
                .append_pair("code_challenge_method", "S256")
                .append_pair("state", &state);
            if let Some(audience) = audience {
                asked.append_pair("audience", audience);
            }
        }
        Self {
            url: url.into(),
            redirect,
            state,
            verifier,
            client: client.to_owned(),
            audience: audience.map(str::to_owned),
            secret,
        }
    }

    /// The page to show the person.
    pub fn url(&self) -> &str {
        &self.url
    }

    /// The scheme of the address the browser comes back to: what tells the
    /// system that the sign-in page is done.
    pub fn callback_scheme(&self) -> &str {
        self.redirect
            .split_once(':')
            .map_or(self.redirect.as_str(), |(scheme, _)| scheme)
    }

    /// What to hand Google, given the address the browser came back to — or why
    /// that address is not the answer to this attempt.
    pub fn exchange(self, came_back_to: &str) -> Result<Exchange, Failure> {
        let url = Url::parse(came_back_to)
            .map_err(|_| Failure::SignIn("the browser came back to no address".to_owned()))?;
        let asked = Url::parse(&self.redirect).ok();
        let same_scheme = url.scheme().eq_ignore_ascii_case(self.callback_scheme());
        // A port of this machine is an address like any other: the one that was
        // asked for, and no other. (An app's own scheme has no host to compare.)
        let same_place = asked.is_none_or(|asked| {
            asked.host_str().is_none()
                || (asked.host_str() == url.host_str() && asked.port() == url.port())
        });
        if !(same_scheme && same_place) {
            return Err(Failure::SignIn(
                "the browser came back somewhere else".to_owned(),
            ));
        }
        let field = |name: &str| {
            url.query_pairs()
                .find(|(key, _)| key == name)
                .map(|(_, value)| value.into_owned())
        };
        if let Some(error) = field("error") {
            // `access_denied` is the person saying no on Google's page.
            return Err(Failure::SignIn(error));
        }
        if field("state").as_deref() != Some(self.state.as_str()) {
            return Err(Failure::SignIn(
                "the answer is not to this attempt".to_owned(),
            ));
        }
        let code = field("code")
            .filter(|code| !code.is_empty())
            .ok_or_else(|| Failure::SignIn("the answer holds no code".to_owned()))?;
        Ok(Exchange {
            code,
            verifier: self.verifier,
            client: self.client,
            audience: self.audience,
            secret: self.secret,
            redirect: self.redirect,
        })
    }
}

#[cfg(test)]
mod tests {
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

    fn desktop() -> Desktop {
        Desktop {
            client: "123-desktop.apps.googleusercontent.com".to_owned(),
            secret: "not-a-secret".to_owned(),
        }
    }

    fn attempt() -> Attempt {
        Attempt::seeded(&config(), &[7; 32], &[9; 16])
    }

    fn asked(attempt: &Attempt, name: &str) -> Option<String> {
        Url::parse(attempt.url())
            .expect("a URL")
            .query_pairs()
            .find(|(key, _)| key == name)
            .map(|(_, value)| value.into_owned())
    }

    const SCHEME: &str = "com.example.app";

    #[test]
    fn the_page_asks_google_for_a_code_made_out_to_the_backend() {
        let attempt = attempt();
        assert!(attempt.url().starts_with(AUTHORIZE));
        assert_eq!(
            asked(&attempt, "client_id").as_deref(),
            Some("123-app.apps.googleusercontent.com")
        );
        assert_eq!(
            asked(&attempt, "audience").as_deref(),
            Some("123-server.apps.googleusercontent.com")
        );
        assert_eq!(asked(&attempt, "response_type").as_deref(), Some("code"));
        assert_eq!(asked(&attempt, "scope").as_deref(), Some(SCOPE));
        assert_eq!(
            asked(&attempt, "redirect_uri"),
            Some(format!("{SCHEME}:/oauthredirect"))
        );
        assert_eq!(attempt.callback_scheme(), SCHEME);
    }

    #[test]
    fn the_challenge_is_the_hash_of_the_secret_and_never_the_secret() {
        let attempt = attempt();
        let verifier = URL_SAFE_NO_PAD.encode([7_u8; 32]);
        // RFC 7636: 43 to 128 characters.
        assert_eq!(verifier.len(), 43);
        assert_eq!(
            asked(&attempt, "code_challenge_method").as_deref(),
            Some("S256")
        );
        assert_eq!(
            asked(&attempt, "code_challenge"),
            Some(URL_SAFE_NO_PAD.encode(Sha256::digest(verifier.as_bytes())))
        );
        assert!(!attempt.url().contains(&verifier));
    }

    #[test]
    fn two_attempts_share_no_secret() {
        let (one, other) = (
            Attempt::new(&config()).expect("random numbers"),
            Attempt::new(&config()).expect("random numbers"),
        );
        assert_ne!(asked(&one, "state"), asked(&other, "state"));
        assert_ne!(
            asked(&one, "code_challenge"),
            asked(&other, "code_challenge")
        );
    }

    #[test]
    fn the_answer_to_the_attempt_gives_what_google_is_handed() {
        let attempt = attempt();
        let state = asked(&attempt, "state").expect("a state");
        let exchange = attempt
            .exchange(&format!(
                "{SCHEME}:/oauthredirect?state={state}&code=4%2Fabc&scope=openid"
            ))
            .expect("the answer");
        assert_eq!(exchange.code, "4/abc");
        assert_eq!(exchange.verifier, URL_SAFE_NO_PAD.encode([7_u8; 32]));
        assert_eq!(exchange.client, "123-app.apps.googleusercontent.com");
        assert_eq!(
            exchange.audience.as_deref(),
            Some("123-server.apps.googleusercontent.com")
        );
        assert_eq!(exchange.secret, None);
        assert_eq!(exchange.redirect, format!("{SCHEME}:/oauthredirect"));
    }

    #[test]
    fn a_desktop_asks_as_its_own_client_and_comes_back_to_a_port() {
        let attempt = Attempt::seeded_through_port(&desktop(), 53682, &[7; 32], &[9; 16]);
        assert_eq!(
            asked(&attempt, "client_id").as_deref(),
            Some("123-desktop.apps.googleusercontent.com")
        );
        assert_eq!(
            asked(&attempt, "redirect_uri").as_deref(),
            Some("http://127.0.0.1:53682")
        );
        // Made out to the desktop client itself, and proven the same way.
        assert_eq!(asked(&attempt, "audience"), None);
        assert_eq!(
            asked(&attempt, "code_challenge_method").as_deref(),
            Some("S256")
        );
        // What Google calls a secret goes with the code, never in the page.
        assert!(!attempt.url().contains("not-a-secret"));

        let state = asked(&attempt, "state").expect("a state");
        let exchange = attempt
            .clone()
            .exchange(&format!(
                "http://127.0.0.1:53682/?state={state}&code=4%2Fabc"
            ))
            .expect("the answer");
        assert_eq!(exchange.client, "123-desktop.apps.googleusercontent.com");
        assert_eq!(exchange.audience, None);
        assert_eq!(exchange.secret.as_deref(), Some("not-a-secret"));
        assert_eq!(exchange.redirect, "http://127.0.0.1:53682");

        // Another port, or another machine, is not where the answer was sent.
        for elsewhere in ["http://127.0.0.1:1/", "http://example.com:53682/"] {
            assert_eq!(
                attempt
                    .clone()
                    .exchange(&format!("{elsewhere}?state={state}&code=4%2Fabc"))
                    .map(|exchange| exchange.code),
                Err(Failure::SignIn(
                    "the browser came back somewhere else".to_owned()
                ))
            );
        }
    }

    #[test]
    fn an_app_built_without_a_desktop_client_has_no_attempt_through_a_port() {
        assert!(Attempt::through_port(&config(), 53682).is_none());
        let with = Config {
            desktop: Some(desktop()),
            ..config()
        };
        let attempt = Attempt::through_port(&with, 53682)
            .expect("a desktop client")
            .expect("random numbers");
        assert_eq!(
            asked(&attempt, "redirect_uri").as_deref(),
            Some("http://127.0.0.1:53682")
        );
    }

    #[test]
    fn anything_else_is_not_an_answer() {
        let state = asked(&attempt(), "state").expect("a state");
        let refused = |came_back_to: &str| match attempt().exchange(came_back_to) {
            Err(Failure::SignIn(why)) => why,
            other => panic!("{came_back_to}: {:?}", other.map(|exchange| exchange.code)),
        };
        // The person said no.
        assert_eq!(
            refused(&format!(
                "{SCHEME}:/oauthredirect?error=access_denied&state={state}"
            )),
            "access_denied"
        );
        // An answer to another attempt, or to none.
        assert_eq!(
            refused(&format!(
                "{SCHEME}:/oauthredirect?state=someone-else&code=4%2Fabc"
            )),
            "the answer is not to this attempt"
        );
        assert_eq!(
            refused(&format!("{SCHEME}:/oauthredirect?code=4%2Fabc")),
            "the answer is not to this attempt"
        );
        assert_eq!(
            refused(&format!("{SCHEME}:/oauthredirect?state={state}")),
            "the answer holds no code"
        );
        assert_eq!(
            refused(&format!("{SCHEME}:/oauthredirect?state={state}&code=")),
            "the answer holds no code"
        );
        assert_eq!(
            refused(&format!("https://example.com/?state={state}&code=4%2Fabc")),
            "the browser came back somewhere else"
        );
        assert_eq!(
            refused("not an address"),
            "the browser came back to no address"
        );
    }
}
