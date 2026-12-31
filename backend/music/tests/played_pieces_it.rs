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

//! The played pieces against a real Postgres (changes: add-music-played-pieces,
//! add-music-practice-places), as `music_svc`: which runs give a best, which pieces are
//! left out, the bound, the scores of each part, and the places.
//! Requires the dev infra with the roles bootstrapped.
//!
//! Run: `cargo test -p cymbra-music --test played_pieces_it -- --ignored`

use cymbra_music::piece_runs::{PartBest, PieceRun, PlaceChange, PlaceState, PlayedWay};
use cymbra_music::{
    MusicDataRepo, PgMusicDataRepo, PgPlayRepo, PlayRepo, PlaySession, PlayedPieceRef,
    PracticeSession,
};
use sqlx::PgPool;
use uuid::Uuid;

const BOTH: Option<&str> = Some(r#"{"hands":"both"}"#);
const RIGHT: Option<&str> = Some(r#"{"hands":"right"}"#);

struct Db {
    pool: PgPool,
    repo: PgPlayRepo,
}

impl Db {
    async fn new() -> Self {
        let pool = |var: &'static str| async move {
            let url = std::env::var(var).unwrap_or_else(|_| panic!("{var} must be set"));
            PgPool::connect(&url).await.expect("connect")
        };
        let worker = pool("CYMBRA_WORKER_DATABASE_URL").await;
        cymbra_jobs::MIGRATOR.run(&worker).await.expect("jobs");
        let music = pool("CYMBRA_MUSIC_DATABASE_URL").await;
        cymbra_music::MIGRATOR.run(&music).await.expect("music");
        Self {
            repo: PgPlayRepo::new(music.clone()),
            pool: music,
        }
    }

    async fn catalogue(&self, status: &str, instrument: &str) -> Uuid {
        let id = Uuid::now_v7();
        sqlx::query(
            "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
                confidence, sha256, origin_format, conversion_status, object_key, work_key, \
                moderation_status, title, instrument) \
             VALUES ($1, 'played-it', 'https://example.test', $1::text, 'CC0-1.0', 'verified', \
                $1::text, 'mxl', 'converted', $1::text, '::', $2, 'T', $3)",
        )
        .bind(id)
        .bind(status)
        .bind(instrument)
        .execute(&self.pool)
        .await
        .expect("catalogue score");
        id
    }

    async fn upload(&self, owner: Uuid, proposed: Option<Uuid>) -> Uuid {
        let id = Uuid::now_v7();
        sqlx::query(
            "INSERT INTO music.user_scores (id, owner_id, level, rights_basis, rights_ack, \
                sha256, object_key, proposed_catalog_id) \
             VALUES ($1, $2, 'beginner', 'own_work', true, $1::text, $1::text, $3)",
        )
        .bind(id)
        .bind(owner)
        .bind(proposed)
        .execute(&self.pool)
        .await
        .expect("upload");
        id
    }

    /// A scored run at `at` seconds, with its detail when it is still kept.
    async fn run(&self, user: Uuid, piece: &str, at: i64, pct: f32, detail: Option<&str>) {
        let detail = detail.unwrap_or_default();
        let run = PieceRun::from_detail(pct, detail);
        self.scored(Uuid::now_v7(), user, piece, at, &run, detail)
            .await;
    }

    async fn scored(&self, id: Uuid, user: Uuid, piece: &str, at: i64, run: &PieceRun, json: &str) {
        let session = PlaySession {
            session_id: id.to_string(),
            user_id: user.to_string(),
            score_id: Some(piece.into()),
            played_at_ms: at * 1000,
            tz_offset_minutes: 0,
            overall_sync_pct: run.score,
            session_result_json: json.into(),
        };
        self.repo.record(&session, run).await.expect("run");
    }

    async fn practice(&self, user: Uuid, piece: &str, at: i64) {
        self.practised(user, piece, at, None).await;
    }

    async fn practised(&self, user: Uuid, piece: &str, at: i64, run: Option<PieceRun>) {
        let session = PracticeSession {
            session_id: Uuid::now_v7().to_string(),
            user_id: user.to_string(),
            score_id: Some(piece.into()),
            practiced_at_ms: at * 1000,
            tz_offset_minutes: 0,
            run,
        };
        self.repo.record_practice(&session).await.expect("practice");
    }

    async fn place(&self, user: Uuid, piece: &str, held: bool, at: i64, started: Option<i64>) {
        let change = PlaceChange {
            score_id: piece.into(),
            state: PlaceState {
                held,
                changed_at_ms: at * 1000,
                started_at_ms: started.map(|at| at * 1000),
            },
        };
        let user = user.to_string();
        self.repo.set_places(&user, &[change]).await.expect("place");
    }

    /// The pieces without what their runs tell: only which, when and the best.
    async fn listed(&self, user: Uuid) -> Vec<PlayedPieceRef> {
        let mut pieces = self.played(user).await;
        for p in &mut pieces {
            p.progress = Default::default();
        }
        pieces
    }

    async fn played(&self, user: Uuid) -> Vec<PlayedPieceRef> {
        self.played_as(user, true).await
    }

    async fn played_as(&self, user: Uuid, drums: bool) -> Vec<PlayedPieceRef> {
        let user = user.to_string();
        self.repo.played_pieces(&user, drums, 200).await.unwrap()
    }
}

fn catalogue_ref(id: Uuid, at: i64, best: Option<f32>) -> PlayedPieceRef {
    PlayedPieceRef {
        catalog_id: Some(id.to_string()),
        last_played_at_ms: at * 1000,
        best_sync_pct: best,
        ..Default::default()
    }
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_best_comes_from_whole_runs_and_the_date_from_all() {
    let db = Db::new().await;
    let (me, other) = (Uuid::now_v7(), Uuid::now_v7());
    let whole = db.catalogue("accepted", "keyboard").await;
    let id = whole.to_string();
    db.run(me, &id, 100, 45.0, BOTH).await;
    db.run(me, &id, 200, 72.0, BOTH).await;
    db.run(me, &id, 300, 95.0, RIGHT).await;
    db.practice(me, &id, 400).await;
    db.run(other, &id, 900, 99.0, BOTH).await;
    // Pruned, and written before the hands were: both count as whole.
    let old = db.catalogue("accepted", "keyboard").await;
    db.run(me, &old.to_string(), 50, 64.0, None).await;
    db.run(me, &old.to_string(), 40, 60.0, Some("{}")).await;
    let one_hand = db.catalogue("accepted", "keyboard").await;
    db.run(me, &one_hand.to_string(), 30, 85.0, RIGHT).await;
    let part_of_kit = db.catalogue("accepted", "percussion").await;
    db.practice(me, &part_of_kit.to_string(), 20).await;

    assert_eq!(
        db.listed(me).await,
        vec![
            catalogue_ref(whole, 400, Some(72.0)),
            catalogue_ref(old, 50, Some(64.0)),
            catalogue_ref(one_hand, 30, None),
            catalogue_ref(part_of_kit, 20, None),
        ]
    );
    assert_eq!(
        db.listed(other).await,
        vec![catalogue_ref(whole, 900, Some(99.0))]
    );
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn what_the_player_cannot_open_is_left_out() {
    let db = Db::new().await;
    let (me, other) = (Uuid::now_v7(), Uuid::now_v7());
    let mine = db.upload(me, None).await;
    let theirs = db.upload(other, None).await;
    let withdrawn = db.catalogue("rejected", "keyboard").await;
    let pending = db.catalogue("pending", "keyboard").await;
    let drums = db.catalogue("accepted", "percussion").await;
    let removed = Uuid::now_v7();
    for id in [mine, theirs, withdrawn, pending, drums, removed] {
        db.run(me, &id.to_string(), 100, 80.0, BOTH).await;
    }
    db.run(me, "ode-to-joy", 50, 70.0, BOTH).await;
    db.run(me, "Ode to Joy (theme)", 60, 70.0, BOTH).await;

    let ids = |played: Vec<PlayedPieceRef>| {
        let mut ids: Vec<String> = played
            .into_iter()
            .filter_map(|p| p.catalog_id.or(p.own_score_id).or(p.included_id))
            .collect();
        ids.sort();
        ids
    };
    let mut expected = vec![mine.to_string(), "ode-to-joy".into()];
    expected.sort();
    assert_eq!(ids(db.played_as(me, false).await), expected);
    expected.push(drums.to_string());
    expected.sort();
    assert_eq!(ids(db.played_as(me, true).await), expected);
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn an_accepted_upload_and_its_catalogue_piece_are_one() {
    let db = Db::new().await;
    let me = Uuid::now_v7();
    let accepted = db.catalogue("accepted", "keyboard").await;
    let pending = db.catalogue("pending", "keyboard").await;
    let published = db.upload(me, Some(accepted)).await;
    let waiting = db.upload(me, Some(pending)).await;
    db.run(me, &published.to_string(), 100, 80.0, BOTH).await;
    db.run(me, &accepted.to_string(), 200, 60.0, BOTH).await;
    db.run(me, &waiting.to_string(), 50, 30.0, BOTH).await;

    assert_eq!(
        db.listed(me).await,
        vec![
            PlayedPieceRef {
                own_score_id: Some(published.to_string()),
                ..catalogue_ref(accepted, 200, Some(80.0))
            },
            PlayedPieceRef {
                own_score_id: Some(waiting.to_string()),
                last_played_at_ms: 50_000,
                best_sync_pct: Some(30.0),
                ..Default::default()
            },
        ]
    );
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_bound_counts_only_pieces_that_open_and_an_erasure_leaves_none() {
    let db = Db::new().await;
    let me = Uuid::now_v7();
    for i in 0..205 {
        db.run(me, &format!("piece-{i}"), i, 50.0, BOTH).await;
        // More recent, and gone: they take the place of none.
        db.run(me, &Uuid::now_v7().to_string(), 1_000 + i, 50.0, BOTH)
            .await;
    }
    let played = db.played(me).await;
    assert_eq!(played.len(), 200);
    assert_eq!(played[0].included_id.as_deref(), Some("piece-204"));
    assert_eq!(played[199].included_id.as_deref(), Some("piece-5"));

    let data = PgMusicDataRepo::new(db.pool.clone());
    data.erase(&me.to_string(), 5_000_000).await.unwrap();
    assert_eq!(db.played(me).await, vec![]);
}

fn part(way: PlayedWay, score: f32, muted: &[&str]) -> PieceRun {
    PieceRun {
        score,
        way,
        muted: muted.iter().map(|m| m.to_string()).collect(),
        ..Default::default()
    }
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn each_part_keeps_its_best_and_a_resent_run_counts_once() {
    let db = Db::new().await;
    let me = Uuid::now_v7();
    let id = db.catalogue("accepted", "keyboard").await.to_string();
    let twice = Uuid::now_v7();
    for _ in 0..2 {
        let run = part(PlayedWay::RightHand, 70.0, &[]);
        db.scored(twice, me, &id, 100, &run, "").await;
    }
    for (at, run) in [
        (200, part(PlayedWay::RightHand, 85.0, &[])),
        (300, part(PlayedWay::LeftHand, 40.0, &[])),
        (400, part(PlayedWay::Whole, 95.0, &[])),
        (
            500,
            PieceRun {
                at_speed: true,
                without_wait: true,
                ..part(PlayedWay::Whole, 91.0, &[])
            },
        ),
    ] {
        db.scored(Uuid::now_v7(), me, &id, at, &run, "").await;
    }
    let played = db.played(me).await;
    assert_eq!(played[0].best_sync_pct, Some(95.0));
    let progress = &played[0].progress;
    assert_eq!(progress.best_mastering_pct, Some(91.0));
    assert_eq!(progress.run_count, 5);
    assert_eq!(progress.tries[0].session_id, twice.to_string());
    let tries: Vec<_> = progress
        .tries
        .iter()
        .map(|t| (t.played_at_ms, t.score, t.way))
        .collect();
    assert_eq!(tries[0], (100_000, 70.0, PlayedWay::RightHand));
    assert_eq!(tries[4], (500_000, 91.0, PlayedWay::Whole));
    let mut bests = progress.part_bests.clone();
    bests.sort_by(|a, b| a.score.total_cmp(&b.score));
    let best = |way, score| PartBest {
        way,
        score,
        muted: vec![],
    };
    assert_eq!(
        bests,
        vec![
            best(PlayedWay::LeftHand, 40.0),
            best(PlayedWay::RightHand, 85.0)
        ]
    );
    assert_eq!(progress.place, None);
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn part_of_the_kit_keeps_its_score_and_only_the_last_tries_are_returned() {
    let db = Db::new().await;
    let me = Uuid::now_v7();
    let id = db.catalogue("accepted", "percussion").await.to_string();
    let best = part(PlayedWay::PartOfKit, 88.0, &["kick"]);
    db.practised(me, &id, 10, Some(best)).await;
    for at in 0..24 {
        let run = part(PlayedWay::PartOfKit, 30.0, &["snare"]);
        db.practised(me, &id, 100 + at, Some(run)).await;
    }
    db.practice(me, &id, 900).await;

    let played = db.played(me).await;
    assert_eq!(played[0].best_sync_pct, None);
    assert_eq!(played[0].last_played_at_ms, 900_000);
    let progress = &played[0].progress;
    assert_eq!(progress.run_count, 25, "a passage is not a run");
    assert_eq!(progress.tries.len(), 20);
    assert_eq!(progress.tries[0].played_at_ms, 104_000);
    assert_eq!(progress.tries[19].played_at_ms, 123_000);
    assert_eq!(progress.part_bests.len(), 1);
    assert_eq!(progress.part_bests[0].score, 88.0);
    assert_eq!(progress.part_bests[0].muted, vec!["kick"]);
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_latest_change_of_a_place_wins_whatever_the_order() {
    let db = Db::new().await;
    let (me, other) = (Uuid::now_v7(), Uuid::now_v7());
    let id = db.catalogue("accepted", "keyboard").await.to_string();
    db.place(me, &id, true, 300, None).await;
    let state = |held, at: i64, started: Option<i64>| {
        Some(PlaceState {
            held,
            changed_at_ms: at * 1000,
            started_at_ms: started.map(|at| at * 1000),
        })
    };
    // Chosen on the home and never played: listed all the same.
    let played = db.played(me).await;
    assert_eq!(played[0].last_played_at_ms, 300_000);
    assert_eq!(played[0].progress.run_count, 0);
    assert_eq!(played[0].progress.place, state(true, 300, None));

    db.place(me, &id, false, 200, Some(200)).await;
    assert_eq!(
        db.played(me).await[0].progress.place,
        state(true, 300, None)
    );
    db.place(me, &id, true, 400, Some(400)).await;
    db.place(me, &id, false, 500, None).await;
    let set_aside = db.played(me).await;
    assert_eq!(set_aside[0].progress.place, state(false, 500, Some(400)));
    assert_eq!(set_aside[0].last_played_at_ms, 400_000);
    assert_eq!(db.played(other).await, vec![]);

    let data = PgMusicDataRepo::new(db.pool.clone());
    data.erase(&me.to_string(), 5_000_000).await.unwrap();
    assert_eq!(db.played(me).await, vec![]);
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_piece_under_two_ids_has_one_record() {
    let db = Db::new().await;
    let me = Uuid::now_v7();
    let accepted = db.catalogue("accepted", "keyboard").await;
    let published = db.upload(me, Some(accepted)).await;
    let (first, second) = (published.to_string(), accepted.to_string());
    db.run(me, &first, 100, 80.0, RIGHT).await;
    db.run(me, &second, 200, 60.0, BOTH).await;
    db.place(me, &first, true, 100, Some(100)).await;
    db.place(me, &second, false, 200, Some(100)).await;

    let played = db.played(me).await;
    assert_eq!(played.len(), 1);
    let progress = &played[0].progress;
    assert_eq!(progress.run_count, 2);
    assert_eq!(progress.part_bests[0].score, 80.0);
    assert!(!progress.place.as_ref().unwrap().held);
}

/// The statement of the migration, run again over sessions it has not seen.
#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_runs_of_before_are_taken_over_once() {
    let db = Db::new().await;
    let me = Uuid::now_v7();
    let id = db.catalogue("accepted", "keyboard").await.to_string();
    for (at, pct, detail) in [
        (100, 64.0, None),
        (200, 85.0, RIGHT),
        (
            300,
            92.0,
            Some(r#"{"hands":"both","speed":1.0,"waitOnsetCount":0}"#),
        ),
        (
            400,
            97.0,
            Some(r#"{"hands":"both","speed":0.75,"waitOnsetCount":3}"#),
        ),
    ] {
        sqlx::query(
            "INSERT INTO music.play_sessions (id, user_id, score_id, played_at, \
                overall_sync_pct, session_result) \
             VALUES ($1, $2, $3, to_timestamp($4), $5, $6::jsonb)",
        )
        .bind(Uuid::now_v7())
        .bind(me)
        .bind(&id)
        .bind(at as f64)
        .bind(pct)
        .bind(detail)
        .execute(&db.pool)
        .await
        .expect("former run");
    }
    let migration = include_str!("../migrations/0041_piece_runs_and_places.sql");
    for _ in 0..2 {
        sqlx::raw_sql(migration)
            .execute(&db.pool)
            .await
            .expect("again");
    }
    let played = db.played(me).await;
    assert_eq!(played[0].best_sync_pct, Some(97.0));
    let progress = &played[0].progress;
    assert_eq!(progress.best_mastering_pct, Some(92.0));
    assert_eq!(progress.run_count, 4);
    assert_eq!(progress.part_bests[0].way, PlayedWay::RightHand);
}
