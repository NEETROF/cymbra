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

//! Tonic adapter of `DailySessionService` (change: add-music-daily-session). The caller
//! is the token's user, never the request body.

#![allow(clippy::result_large_err)]

use std::sync::Arc;

use cymbra_platform::AuthIdentity;
use tonic::{Request, Response, Status};

use crate::daily_session::{
    ActivityKind, DailyGoal, DailySessionRepo, DayState, DoneActivity, PathPlacement, admissible,
    parse_day,
};
use crate::erasure::ErasureMarks;
use crate::proto::daily_session_service_server::DailySessionService;
use crate::proto::{
    ActivityKind as ProtoKind, DailyGoal as ProtoGoal, DoneActivity as ProtoDone,
    PathPlacement as ProtoPlacement, SyncDayRequest, SyncDayResponse,
};

pub struct DailySessionGrpc {
    repo: Arc<dyn DailySessionRepo>,
    erasures: ErasureMarks,
}

impl DailySessionGrpc {
    pub fn new(repo: Arc<dyn DailySessionRepo>, erasures: ErasureMarks) -> Self {
        Self { repo, erasures }
    }
}

fn done_of(a: ProtoDone) -> Result<DoneActivity, Status> {
    let kind = match a.kind() {
        ProtoKind::Lesson => ActivityKind::Lesson,
        ProtoKind::Piece => ActivityKind::Piece,
        ProtoKind::Review => ActivityKind::Review,
        ProtoKind::Unspecified => {
            return Err(Status::invalid_argument("unknown kind of activity"));
        }
    };
    Ok(DoneActivity {
        kind,
        local_day: parse_day(&a.local_day)?,
        item_id: a.item_id,
        done_at_ms: a.done_at_ms,
    })
}

fn to_proto(a: DoneActivity) -> ProtoDone {
    let kind = match a.kind {
        ActivityKind::Lesson => ProtoKind::Lesson,
        ActivityKind::Piece => ProtoKind::Piece,
        ActivityKind::Review => ProtoKind::Review,
    };
    ProtoDone {
        kind: kind.into(),
        item_id: a.item_id,
        local_day: a.local_day.to_string(),
        done_at_ms: a.done_at_ms,
    }
}

#[tonic::async_trait]
impl DailySessionService for DailySessionGrpc {
    async fn sync_day(
        &self,
        req: Request<SyncDayRequest>,
    ) -> Result<Response<SyncDayResponse>, Status> {
        let user = req
            .extensions()
            .get::<AuthIdentity>()
            .map(|id| id.user_id.clone())
            .ok_or_else(|| Status::unauthenticated("missing identity"))?;
        let body = req.into_inner();
        let day = parse_day(&body.local_day)?;
        let news = DayState {
            done: body
                .done
                .into_iter()
                .map(done_of)
                .collect::<Result<_, _>>()?,
            goal: body.goal.map(|g| DailyGoal {
                activities: g.activities,
                changed_at_ms: g.changed_at_ms,
            }),
            placement: body.placement.map(|p| PathPlacement {
                lesson_id: p.lesson_id,
                placed_at_ms: p.placed_at_ms,
            }),
        };
        let erased_at = self.erasures.erased_at(&user).await?;
        let news = admissible(news, erased_at, chrono::Utc::now().timestamp_millis())?;
        let known = self.repo.sync(&user, day, news).await?;
        Ok(Response::new(SyncDayResponse {
            done: known.done.into_iter().map(to_proto).collect(),
            goal: known.goal.map(|g| ProtoGoal {
                activities: g.activities,
                changed_at_ms: g.changed_at_ms,
            }),
            placement: known.placement.map(|p| ProtoPlacement {
                lesson_id: p.lesson_id,
                placed_at_ms: p.placed_at_ms,
            }),
        }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::daily_session::MockDailySessionRepo;
    use crate::erasure::MockMusicDataRepo;

    fn signed_in(body: SyncDayRequest) -> Request<SyncDayRequest> {
        let mut req = Request::new(body);
        req.extensions_mut().insert(AuthIdentity {
            user_id: "u1".into(),
            ..AuthIdentity::default()
        });
        req
    }

    fn done(kind: ProtoKind, item: &str, at: i64) -> ProtoDone {
        ProtoDone {
            kind: kind.into(),
            item_id: item.into(),
            local_day: "2026-12-31".into(),
            done_at_ms: at,
        }
    }

    fn today(done: Vec<ProtoDone>) -> SyncDayRequest {
        SyncDayRequest {
            local_day: "2026-12-31".into(),
            done,
            goal: Some(ProtoGoal {
                activities: 3,
                changed_at_ms: 20,
            }),
            placement: Some(ProtoPlacement {
                lesson_id: "u4".into(),
                placed_at_ms: 20,
            }),
        }
    }

    fn erased(at: i64) -> ErasureMarks {
        let mut data = MockMusicDataRepo::new();
        data.expect_erased_at().returning(move |_| Ok(at));
        ErasureMarks::new(Arc::new(data))
    }

    #[tokio::test]
    async fn keeps_what_the_caller_did_and_answers_the_day() {
        let mut repo = MockDailySessionRepo::new();
        repo.expect_sync().times(1).returning(|user, day, news| {
            assert_eq!(user, "u1");
            assert_eq!(day.to_string(), "2026-12-31");
            // The lesson is from before the erasure.
            assert_eq!(news.done.len(), 2);
            Ok(news)
        });
        let sent = vec![
            done(ProtoKind::Lesson, "l", 5),
            done(ProtoKind::Piece, "p", 15),
            done(ProtoKind::Review, "r", 16),
        ];
        let answer = DailySessionGrpc::new(Arc::new(repo), erased(10))
            .sync_day(signed_in(today(sent.clone())))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(answer.done, sent[1..]);
        assert_eq!(answer.goal.unwrap().activities, 3);
        assert_eq!(answer.placement.unwrap().lesson_id, "u4");
    }

    #[tokio::test]
    async fn a_lesson_reads_back_as_a_lesson() {
        let mut repo = MockDailySessionRepo::new();
        repo.expect_sync().returning(|_, _, news| Ok(news));
        let sent = vec![done(ProtoKind::Lesson, "l", 5)];
        let answer = DailySessionGrpc::new(Arc::new(repo), ErasureMarks::default())
            .sync_day(signed_in(SyncDayRequest {
                goal: None,
                placement: None,
                ..today(sent.clone())
            }))
            .await
            .unwrap()
            .into_inner();
        assert_eq!(answer.done, sent);
        assert_eq!(answer.goal, None);
        assert_eq!(answer.placement, None);
    }

    #[tokio::test]
    async fn refuses_a_call_without_identity_and_what_it_cannot_read() {
        let grpc = DailySessionGrpc::new(Arc::new(MockDailySessionRepo::new()), erased(0));
        let anonymous = grpc.sync_day(Request::new(today(vec![]))).await;
        assert_eq!(anonymous.unwrap_err().code(), tonic::Code::Unauthenticated);
        let mut bad_day = done(ProtoKind::Lesson, "l", 5);
        bad_day.local_day = "yesterday".into();
        for body in [
            today(vec![done(ProtoKind::Unspecified, "l", 5)]),
            today(vec![bad_day]),
            today(vec![done(ProtoKind::Lesson, "", 5)]),
            SyncDayRequest::default(),
        ] {
            let refused = grpc.sync_day(signed_in(body)).await;
            assert_eq!(refused.unwrap_err().code(), tonic::Code::InvalidArgument);
        }
    }
}
