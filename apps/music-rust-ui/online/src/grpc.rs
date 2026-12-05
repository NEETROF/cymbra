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

//! The backend over gRPC: the tonic client `build.rs` generates from the
//! backend's own `.proto` files. A thin adapter — a request is built, the call is
//! made, the answer is turned into this crate's words.

use std::time::Duration;

use async_trait::async_trait;
use tonic::metadata::MetadataValue;
use tonic::transport::{Channel, ClientTlsConfig, Endpoint};
use tonic::{Code, Request, Status};

use crate::proto::auth::auth_service_client::AuthServiceClient;
use crate::proto::auth::{LogoutRequest, SignInOidcRequest};
use crate::proto::flags::GetEffectiveFlagsRequest;
use crate::proto::flags::flag_service_client::FlagServiceClient;
use crate::proto::music::score_service_client::ScoreServiceClient;
use crate::proto::music::{CatalogHit, SearchCatalogRequest};
use crate::{APP, Catalog, Config, Failure, Hit, Server, Tokens};

/// How long a connection may take to be made, and an answer to come: the app's
/// own bounds are of this order (`rpc_deadlines.dart`).
pub(crate) const CONNECT: Duration = Duration::from_secs(10);
pub(crate) const ANSWER: Duration = Duration::from_secs(15);

pub(crate) struct Grpc {
    channel: Channel,
}

impl Grpc {
    /// Must be called inside a tokio runtime. Connects when first asked.
    pub(crate) fn new(config: &Config) -> Result<Self, Failure> {
        let invalid = |error: tonic::transport::Error| {
            Failure::Unreachable(format!("{}: {error}", config.endpoint))
        };
        let mut endpoint = Endpoint::from_shared(config.endpoint.clone())
            .map_err(invalid)?
            .connect_timeout(CONNECT)
            .timeout(ANSWER);
        if config.endpoint.starts_with("https://") {
            // Mozilla's certificate authorities, compiled in: the same on every
            // platform, with nothing asked of the device's own store.
            endpoint = endpoint
                .tls_config(ClientTlsConfig::new().with_webpki_roots())
                .map_err(invalid)?;
        }
        Ok(Self {
            channel: endpoint.connect_lazy(),
        })
    }
}

#[async_trait]
impl Server for Grpc {
    async fn flags(&self) -> Result<usize, Failure> {
        let answer = FlagServiceClient::new(self.channel.clone())
            .get_effective_flags(GetEffectiveFlagsRequest {
                known_version: String::new(),
                app: APP.to_owned(),
            })
            .await
            .map_err(failure)?;
        Ok(answer.into_inner().flags.len())
    }

    async fn sign_in(&self, id_token: String) -> Result<Tokens, Failure> {
        let pair = AuthServiceClient::new(self.channel.clone())
            .sign_in_oidc(SignInOidcRequest {
                id_token,
                audience: APP.to_owned(),
            })
            .await
            .map_err(failure)?
            .into_inner();
        Ok(Tokens {
            access: pair.access_token,
            refresh: pair.refresh_token,
        })
    }

    async fn catalog(&self, access: String, limit: u32) -> Result<Catalog, Failure> {
        let request = SearchCatalogRequest {
            limit: i32::try_from(limit).unwrap_or(i32::MAX),
            ..Default::default()
        };
        let page = ScoreServiceClient::new(self.channel.clone())
            .search_catalog(in_the_name_of(&access, request)?)
            .await
            .map_err(failure)?
            .into_inner();
        Ok(Catalog {
            hits: page.hits.into_iter().map(hit).collect(),
            total: u32::try_from(page.total).unwrap_or(0),
        })
    }

    async fn sign_out(&self, refresh: String) -> Result<(), Failure> {
        AuthServiceClient::new(self.channel.clone())
            .logout(LogoutRequest {
                refresh_token: refresh,
            })
            .await
            .map_err(failure)?;
        Ok(())
    }
}

/// `message`, with the session's access token: `authorization: Bearer …`.
fn in_the_name_of<T>(access: &str, message: T) -> Result<Request<T>, Failure> {
    let mut bearer: MetadataValue<_> = format!("Bearer {access}")
        .parse()
        .map_err(|_| Failure::Refused("the session cannot be sent".to_owned()))?;
    bearer.set_sensitive(true);
    let mut request = Request::new(message);
    request.metadata_mut().insert("authorization", bearer);
    Ok(request)
}

/// A gRPC status, in this crate's words.
fn failure(status: Status) -> Failure {
    let why = status.message().to_owned();
    match status.code() {
        Code::Unavailable | Code::DeadlineExceeded | Code::Cancelled => Failure::Unreachable(why),
        Code::Unauthenticated | Code::PermissionDenied => Failure::Refused(why),
        code => Failure::Server(format!("{code:?}: {why}")),
    }
}

fn hit(hit: CatalogHit) -> Hit {
    Hit {
        id: hit.id,
        title: hit
            .title
            .filter(|title| !title.trim().is_empty())
            .unwrap_or_else(|| "Untitled".to_owned()),
        composer: hit.composer.unwrap_or_default(),
        level: hit.level.filter(|level| !level.is_empty()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_status_says_whether_to_try_again_sign_in_again_or_neither() {
        for code in [Code::Unavailable, Code::DeadlineExceeded, Code::Cancelled] {
            assert_eq!(
                failure(Status::new(code, "no route")),
                Failure::Unreachable("no route".to_owned())
            );
        }
        for code in [Code::Unauthenticated, Code::PermissionDenied] {
            assert_eq!(
                failure(Status::new(code, "missing bearer")),
                Failure::Refused("missing bearer".to_owned())
            );
        }
        assert_eq!(
            failure(Status::new(Code::Internal, "boom")),
            Failure::Server("Internal: boom".to_owned())
        );
    }

    #[test]
    fn a_hit_is_readable_whatever_the_catalogue_left_out() {
        let full = hit(CatalogHit {
            id: "a".to_owned(),
            title: Some("Gymnopédie No. 1".to_owned()),
            composer: Some("Erik Satie".to_owned()),
            level: Some("beginner".to_owned()),
            ..Default::default()
        });
        assert_eq!(
            full,
            Hit {
                id: "a".to_owned(),
                title: "Gymnopédie No. 1".to_owned(),
                composer: "Erik Satie".to_owned(),
                level: Some("beginner".to_owned()),
            }
        );
        let bare = hit(CatalogHit {
            id: "b".to_owned(),
            title: Some("  ".to_owned()),
            level: Some(String::new()),
            ..Default::default()
        });
        assert_eq!(
            bare,
            Hit {
                id: "b".to_owned(),
                title: "Untitled".to_owned(),
                composer: String::new(),
                level: None,
            }
        );
    }

    #[test]
    fn a_call_in_someone_s_name_carries_their_session_and_hides_it() {
        let request = in_the_name_of("abc.def", ()).expect("a request");
        let bearer = request.metadata().get("authorization").expect("a bearer");
        assert_eq!(bearer.to_str().ok(), Some("Bearer abc.def"));
        assert!(bearer.is_sensitive());
        // A token no header can hold is refused here, not sent mangled.
        assert_eq!(
            in_the_name_of("line\nbreak", ()).err(),
            Some(Failure::Refused("the session cannot be sent".to_owned()))
        );
    }

    #[tokio::test]
    async fn an_address_that_is_none_is_refused_before_anything_is_sent() {
        let config = |endpoint: &str| Config {
            endpoint: endpoint.to_owned(),
            google_client: String::new(),
            google_audience: String::new(),
            app_id: String::new(),
            desktop: None,
        };
        assert!(matches!(
            Grpc::new(&config("not an address")).err(),
            Some(Failure::Unreachable(_))
        ));
        assert!(Grpc::new(&config("https://api.example.com:443")).is_ok());
        assert!(Grpc::new(&config("http://localhost:50051")).is_ok());
    }
}
