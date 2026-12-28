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

//! The played pieces against a real Postgres (change: add-music-played-pieces), as
//! `music_svc`: which runs give a best, which pieces are left out, and the bound.
//! Requires the dev infra with the roles bootstrapped.
//!
//! Run: `cargo test -p cymbra-music --test played_pieces_it -- --ignored`

use cymbra_music::{MusicDataRepo, PgMusicDataRepo, PgPlayRepo, PlayRepo, PlayedPieceRef};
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
        sqlx::query(
            "INSERT INTO music.play_sessions (id, user_id, score_id, played_at, \
                overall_sync_pct, session_result) \
             VALUES ($1, $2, $3, to_timestamp($4), $5, $6::jsonb)",
        )
        .bind(Uuid::now_v7())
        .bind(user)
        .bind(piece)
        .bind(at as f64)
        .bind(pct)
        .bind(detail)
        .execute(&self.pool)
        .await
        .expect("run");
    }

    async fn practice(&self, user: Uuid, piece: &str, at: i64) {
        sqlx::query(
            "INSERT INTO music.practice_sessions (id, user_id, score_id, practiced_at) \
             VALUES ($1, $2, $3, to_timestamp($4))",
        )
        .bind(Uuid::now_v7())
        .bind(user)
        .bind(piece)
        .bind(at as f64)
        .execute(&self.pool)
        .await
        .expect("practice");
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
        db.played(me).await,
        vec![
            catalogue_ref(whole, 400, Some(72.0)),
            catalogue_ref(old, 50, Some(64.0)),
            catalogue_ref(one_hand, 30, None),
            catalogue_ref(part_of_kit, 20, None),
        ]
    );
    assert_eq!(
        db.played(other).await,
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
        db.played(me).await,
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
