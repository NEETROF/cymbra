//! The season boards per instrument against a real Postgres (change:
//! split-music-season-leaderboards): the live query, the three archives, and the two
//! readers that must stay on the common one — the season list and the season badge.

use std::sync::Arc;

use chrono::{DateTime, Duration, Utc};
use cymbra_music::badges::BadgeRepo;
use cymbra_music::pg_badges::PgBadgeRepo;
use cymbra_music::pg_curation_rewards::PgCurationRewardsRepo;
use cymbra_music::{
    GlobalConfig, GlobalLeaderboardRepo, GlobalSeasonBest, Mode, PgGlobalLeaderboardRepo,
    SeasonInstrument, complete_closed_seasons, snapshot_closed_season,
};
use cymbra_user_port::{MockUserPort, PlayerProfile, Visibility};
use sqlx::PgPool;

const KINDS: [SeasonInstrument; 3] = [
    SeasonInstrument::All,
    SeasonInstrument::Keyboard,
    SeasonInstrument::Percussion,
];

async fn connect() -> PgPool {
    let url =
        std::env::var("CYMBRA_MUSIC_DATABASE_URL").expect("CYMBRA_MUSIC_DATABASE_URL must be set");
    let pool = PgPool::connect(&url).await.expect("connect music");
    cymbra_music::MIGRATOR
        .run(&pool)
        .await
        .expect("migrate music");
    pool
}

async fn seed_piece(pool: &PgPool, instrument: &str) -> String {
    let id = uuid::Uuid::now_v7();
    sqlx::query(
        "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
            confidence, sha256, origin_format, conversion_status, object_key, work_key, \
            moderation_status, title, instrument) \
         VALUES ($1, 'season-it', 'https://example.test', $2, 'CC0-1.0', 'verified', $2, 'mxl', \
            'converted', $2, '::', 'accepted', 'Season', $3)",
    )
    .bind(id)
    .bind(id.to_string())
    .bind(instrument)
    .execute(pool)
    .await
    .expect("seed piece");
    id.to_string()
}

fn user_port(private: String) -> MockUserPort {
    let mut user = MockUserPort::new();
    user.expect_listable_profiles().returning(move |ids, _| {
        Ok(ids
            .iter()
            .filter(|id| **id != private)
            .map(|id| PlayerProfile {
                user_id: id.clone(),
                handle: None,
                display_name: None,
                visibility: Visibility::Public,
            })
            .collect())
    });
    user
}

/// (user, listable) of one archived board, in ranking order.
async fn archive(
    repo: &PgGlobalLeaderboardRepo,
    season: &str,
    instrument: SeasonInstrument,
) -> Vec<(String, bool)> {
    repo.snapshot_standings(season, Mode::Tempo, instrument)
        .await
        .unwrap()
        .into_iter()
        .map(|s| (s.user_id, s.was_listable))
        .collect()
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_season_has_three_archives_and_its_other_readers_see_one() {
    let pool = connect().await;
    let repo = PgGlobalLeaderboardRepo::new(pool.clone());
    let cfg = GlobalConfig::default();
    // A season of its own, far in the future, so reruns never share one.
    let id = uuid::Uuid::new_v4();
    let played: DateTime<Utc> = DateTime::from_timestamp(4_000_000_000, 0).unwrap()
        + Duration::days(i64::from(id.as_fields().0 % 300_000));
    let season = cfg.season_at(played.timestamp_millis());
    let after = DateTime::from_timestamp_millis(season.end_ms + 1).unwrap();

    let piano = seed_piece(&pool, "keyboard").await;
    let piano2 = seed_piece(&pool, "keyboard").await;
    let drums = seed_piece(&pool, "percussion").await;
    let mixed = seed_piece(&pool, "unknown").await;
    let users: Vec<String> = (0..4).map(|_| uuid::Uuid::now_v7().to_string()).collect();
    // users[0] plays everything. users[3] is alone on the drums besides them and
    // finishes first there, but fourth in the common ranking.
    for (user, piece, subscore) in [
        (0, &piano, 90.0),
        (0, &piano2, 80.0),
        (0, &drums, 30.0),
        (0, &mixed, 50.0),
        (1, &piano, 85.0),
        (2, &piano, 70.0),
        (3, &drums, 40.0),
    ] {
        repo.upsert_season_best(&GlobalSeasonBest {
            user_id: users[user].clone(),
            season_id: season.id.clone(),
            catalog_score_id: piece.clone(),
            mode: Mode::Tempo,
            subscore,
            achieved_at_ms: played.timestamp_millis(),
        })
        .await
        .unwrap();
    }

    // Live: an unknown instrument counts on the common board only.
    let mut live = Vec::new();
    for kind in KINDS {
        let rows = repo.season_bests(&season.id, Mode::Tempo, kind).await;
        live.push(rows.unwrap().len());
    }
    assert_eq!(live, vec![7, 4, 2]);

    // The end-of-season job: 4 common, 3 piano, 2 drum standings; then nothing more.
    let port = user_port(users[1].clone());
    let written = snapshot_closed_season(&repo, &port, &cfg, after).await;
    assert_eq!(written.unwrap(), 9);
    let again = snapshot_closed_season(&repo, &port, &cfg, after).await;
    assert_eq!(again.unwrap(), 0);
    let row = |u: usize, listed: bool| (users[u].clone(), listed);
    let piano_board = vec![row(0, true), row(1, false), row(2, true)];
    let drum_board = vec![row(3, true), row(0, true)];
    let common = archive(&repo, &season.id, SeasonInstrument::All).await;
    assert_eq!(
        common,
        vec![row(0, true), row(1, false), row(2, true), row(3, true)]
    );
    assert_eq!(
        archive(&repo, &season.id, SeasonInstrument::Keyboard).await,
        piano_board
    );
    assert_eq!(
        archive(&repo, &season.id, SeasonInstrument::Percussion).await,
        drum_board
    );

    // The season list offers it once, and only for its common archive.
    let listed = |all: Vec<String>| all.iter().filter(|s| **s == season.id).count();
    assert_eq!(listed(repo.snapshotted_seasons().await.unwrap()), 1);

    // The badge counts one podium for the common winner, not three, and none for the
    // drum winner who finished fourth in the common ranking.
    let badges = PgBadgeRepo::new(
        pool.clone(),
        Arc::new(PgCurationRewardsRepo::new(pool.clone())),
    );
    let mut podiums = Vec::new();
    for user in &users {
        podiums.push(badges.counters(user).await.unwrap().season_podiums);
    }
    assert_eq!(podiums, vec![1, 1, 1, 0]);

    // The one-off pass, on the same season as if it had closed before the split.
    sqlx::query(
        "DELETE FROM music.global_season_snapshots \
         WHERE season_id = $1 AND instrument <> 'all'",
    )
    .bind(&season.id)
    .execute(&pool)
    .await
    .unwrap();
    for apply in [false, true] {
        let reports = complete_closed_seasons(&repo, &cfg, apply).await.unwrap();
        let written: Vec<u64> = reports
            .iter()
            .filter(|r| r.season_id == season.id)
            .map(|r| r.written)
            .collect();
        assert_eq!(written, vec![3, 2]);
        let piano_now = archive(&repo, &season.id, SeasonInstrument::Keyboard).await;
        assert_eq!(piano_now, if apply { piano_board.clone() } else { vec![] });
    }
    assert_eq!(
        archive(&repo, &season.id, SeasonInstrument::Percussion).await,
        drum_board
    );
    assert_eq!(
        archive(&repo, &season.id, SeasonInstrument::All).await,
        common
    );

    // Without its common archive the season is not offered, whatever else is there.
    sqlx::query(
        "DELETE FROM music.global_season_snapshots WHERE season_id = $1 AND instrument = 'all'",
    )
    .bind(&season.id)
    .execute(&pool)
    .await
    .unwrap();
    assert_eq!(listed(repo.snapshotted_seasons().await.unwrap()), 0);

    sqlx::query("DELETE FROM music.global_season_snapshots WHERE season_id = $1")
        .bind(&season.id)
        .execute(&pool)
        .await
        .unwrap();
    // The season results go with their pieces.
    sqlx::query("DELETE FROM music.catalog_scores WHERE id = ANY($1::text[]::uuid[])")
        .bind(vec![piano, piano2, drums, mixed])
        .execute(&pool)
        .await
        .unwrap();
}
