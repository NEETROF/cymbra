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

//! Google's token endpoint: one HTTPS request, the last step of [`crate::flow`].
//! A thin adapter — what is sent is decided by the flow, and tested there.

use async_trait::async_trait;
use serde::Deserialize;

use crate::flow::Exchange;
use crate::{Failure, Google};

const TOKEN: &str = "https://oauth2.googleapis.com/token";

pub(crate) struct Accounts {
    http: reqwest::Client,
}

/// What Google answers: an identity, or why not.
#[derive(Deserialize)]
struct Answer {
    id_token: Option<String>,
    error: Option<String>,
    error_description: Option<String>,
}

impl Accounts {
    pub(crate) fn new() -> Result<Self, Failure> {
        let http = reqwest::Client::builder()
            .connect_timeout(crate::grpc::CONNECT)
            .timeout(crate::grpc::ANSWER)
            .build()
            .map_err(|error| Failure::Unreachable(error.to_string()))?;
        Ok(Self { http })
    }
}

#[async_trait]
impl Google for Accounts {
    async fn identity(&self, exchange: Exchange) -> Result<String, Failure> {
        let form = [
            ("grant_type", "authorization_code"),
            ("code", exchange.code.as_str()),
            ("code_verifier", exchange.verifier.as_str()),
            ("client_id", exchange.client.as_str()),
            ("audience", exchange.audience.as_str()),
            ("redirect_uri", exchange.redirect.as_str()),
        ];
        let answer: Answer = self
            .http
            .post(TOKEN)
            .form(&form)
            .send()
            .await
            // The error names the address, never what was sent to it.
            .map_err(|error| Failure::Unreachable(error.without_url().to_string()))?
            .json()
            .await
            .map_err(|error| Failure::SignIn(error.without_url().to_string()))?;
        identity(answer)
    }
}

fn identity(answer: Answer) -> Result<String, Failure> {
    match answer {
        Answer {
            id_token: Some(token),
            ..
        } if !token.is_empty() => Ok(token),
        Answer {
            error: Some(error),
            error_description,
            ..
        } => Err(Failure::SignIn(match error_description {
            Some(detail) => format!("{error}: {detail}"),
            None => error,
        })),
        _ => Err(Failure::SignIn("Google named no one".to_owned())),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn answer(json: &str) -> Result<String, Failure> {
        identity(serde_json_like(json))
    }

    /// The three fields, from `key=value` pairs: no JSON reader is among this
    /// crate's own dependencies.
    fn serde_json_like(pairs: &str) -> Answer {
        let field = |name: &str| {
            pairs
                .split(';')
                .filter_map(|pair| pair.split_once('='))
                .find(|(key, _)| *key == name)
                .map(|(_, value)| value.to_owned())
        };
        Answer {
            id_token: field("id_token"),
            error: field("error"),
            error_description: field("error_description"),
        }
    }

    #[test]
    fn an_identity_is_what_google_answers_or_the_reason_it_gave() {
        assert_eq!(answer("id_token=a.b.c"), Ok("a.b.c".to_owned()));
        assert_eq!(
            answer("error=invalid_grant;error_description=Bad Request"),
            Err(Failure::SignIn("invalid_grant: Bad Request".to_owned()))
        );
        assert_eq!(
            answer("error=invalid_client"),
            Err(Failure::SignIn("invalid_client".to_owned()))
        );
        assert_eq!(
            answer("id_token="),
            Err(Failure::SignIn("Google named no one".to_owned()))
        );
        assert_eq!(
            answer(""),
            Err(Failure::SignIn("Google named no one".to_owned()))
        );
    }
}
