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

//! Tonic adapter of `MusicDataService` (change: add-music-data-erasure). The caller is
//! the token's user, never the request body.

#![allow(clippy::result_large_err)]

use std::sync::Arc;

use cymbra_platform::AuthIdentity;
use tonic::{Request, Response, Status};

use crate::erasure::MusicDataRepo;
use crate::proto::music_data_service_server::MusicDataService;
use crate::proto::{
    EraseMyDataRequest, EraseMyDataResponse, GetDataStateRequest, GetDataStateResponse,
};

pub struct MusicDataGrpc {
    repo: Arc<dyn MusicDataRepo>,
}

impl MusicDataGrpc {
    pub fn new(repo: Arc<dyn MusicDataRepo>) -> Self {
        Self { repo }
    }
}

fn caller<T>(req: &Request<T>) -> Result<&str, Status> {
    req.extensions()
        .get::<AuthIdentity>()
        .map(|id| id.user_id.as_str())
        .ok_or_else(|| Status::unauthenticated("missing identity"))
}

#[tonic::async_trait]
impl MusicDataService for MusicDataGrpc {
    async fn erase_my_data(
        &self,
        req: Request<EraseMyDataRequest>,
    ) -> Result<Response<EraseMyDataResponse>, Status> {
        let user = caller(&req)?;
        let now = chrono::Utc::now().timestamp_millis();
        let erased_at = self.repo.erase(user, now).await?;
        tracing::info!(user_id = %user, "music data erased");
        Ok(Response::new(EraseMyDataResponse { erased_at }))
    }

    async fn get_data_state(
        &self,
        req: Request<GetDataStateRequest>,
    ) -> Result<Response<GetDataStateResponse>, Status> {
        let erased_at = self.repo.erased_at(caller(&req)?).await?;
        Ok(Response::new(GetDataStateResponse { erased_at }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::erasure::MockMusicDataRepo;
    use cymbra_platform::AppError;
    use mockall::predicate::{always, eq};

    fn signed_in<T>(body: T) -> Request<T> {
        let mut req = Request::new(body);
        req.extensions_mut().insert(AuthIdentity {
            user_id: "u1".into(),
            ..AuthIdentity::default()
        });
        req
    }

    #[tokio::test]
    async fn erases_the_caller_and_returns_the_stored_mark() {
        let mut repo = MockMusicDataRepo::new();
        repo.expect_erase()
            .with(eq("u1"), always())
            .times(1)
            .returning(|_, now| {
                assert!(now > 1_700_000_000_000, "the server's own time");
                Ok(42)
            });
        let answer = MusicDataGrpc::new(Arc::new(repo))
            .erase_my_data(signed_in(EraseMyDataRequest {}))
            .await
            .unwrap();
        assert_eq!(answer.into_inner().erased_at, 42);
    }

    #[tokio::test]
    async fn reports_the_callers_mark() {
        let mut repo = MockMusicDataRepo::new();
        repo.expect_erased_at().with(eq("u1")).returning(|_| Ok(7));
        let answer = MusicDataGrpc::new(Arc::new(repo))
            .get_data_state(signed_in(GetDataStateRequest {}))
            .await
            .unwrap();
        assert_eq!(answer.into_inner().erased_at, 7);
    }

    #[tokio::test]
    async fn refuses_a_call_without_identity_and_reports_a_failure() {
        let mut repo = MockMusicDataRepo::new();
        repo.expect_erase()
            .returning(|_, _| Err(AppError::Internal(anyhow::anyhow!("db down"))));
        let grpc = MusicDataGrpc::new(Arc::new(repo));
        let anonymous = grpc
            .erase_my_data(Request::new(EraseMyDataRequest {}))
            .await;
        assert_eq!(anonymous.unwrap_err().code(), tonic::Code::Unauthenticated);
        let failed = grpc.erase_my_data(signed_in(EraseMyDataRequest {})).await;
        assert_eq!(failed.unwrap_err().code(), tonic::Code::Internal);
    }
}
