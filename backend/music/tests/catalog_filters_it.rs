//! The kit filters, the composer suggestions and the completion pass against a real
//! Postgres (change: extend-music-catalogue-filters): the migration, the three insert
//! paths and the queries the in-memory fake only mirrors.

use cymbra_music::backfill::{AddedFacets, FacetBackfillRepo, ScoreTable};
use cymbra_music::catalog_search::{CatalogSearchParams, CatalogSearchRepo, FacetFilters};
use cymbra_music::composer_suggestions::{suggest, typed_words};
use cymbra_music::pg_user_scores::PgUserScoreRepo;
use cymbra_music::repo::{CatalogEntry, CatalogRepo, Instrument, ScoreFacets, ScoreMeta};
use cymbra_music::user_scores::{UserScore, UserScoreRepo};
use cymbra_music::{PgAddedFacetsRepo, PgCatalogRepo, PgCatalogSearchRepo};
use cymbra_musicxml_core::SearchQuery;
use sqlx::PgPool;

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

fn meta(composer: &str, instrument: Instrument, kit: Option<(u8, bool)>) -> ScoreMeta {
    ScoreMeta {
        title: Some("Piece".into()),
        composer: Some(composer.into()),
        title_norm: Some("piece".into()),
        work_key: "::piece".into(),
        key_fifths: 0,
        time_sig: "4/4".into(),
        measure_count: 1,
        instrument,
        facets: ScoreFacets {
            opening_notes: Some("1 P 0 4/4 C5/4".into()),
            kit_pieces: kit.map(|(pieces, _)| pieces),
            has_open_hi_hat: kit.map(|(_, open)| open),
            ..Default::default()
        },
    }
}

fn entry(source: &str, meta: ScoreMeta) -> CatalogEntry {
    let id = uuid::Uuid::now_v7().to_string();
    CatalogEntry {
        id: id.clone(),
        arranger: None,
        source: source.into(),
        source_url: "https://example.test".into(),
        source_item_id: id.clone(),
        license: "CC0-1.0".into(),
        license_url: None,
        confidence: "verified".into(),
        sha256: id.clone(),
        content_fingerprint: id.clone(),
        origin_format: "mxl".into(),
        conversion_status: "converted".into(),
        object_key: id,
        size_bytes: 1,
        composer_norm: None,
        language: None,
        voicing: None,
        level: None,
        level_source: None,
        proposed_by: Some(uuid::Uuid::new_v4().to_string()),
        meta,
    }
}

async fn clean(pool: &PgPool, source: &str) {
    sqlx::query("DELETE FROM music.catalog_scores WHERE source = $1")
        .bind(source)
        .execute(pool)
        .await
        .expect("clean up");
}

/// The published scores of `source` matching `facets` and `author`, by id.
async fn found(pool: &PgPool, source: &str, facets: FacetFilters, author: &str) -> Vec<String> {
    let params = CatalogSearchParams {
        author: SearchQuery::parse(author),
        facets,
        eligible_for_percussion: true,
        source: Some(source.into()),
        limit: 50,
        ..Default::default()
    };
    let repo = PgCatalogSearchRepo::new(pool.clone());
    let (hits, _) = repo.search(&params).await.expect("search");
    let mut ids: Vec<String> = hits.into_iter().map(|h| h.id).collect();
    ids.sort();
    ids
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn kit_filters_read_what_every_insert_path_wrote() {
    let pool = connect().await;
    let source = &format!("it-{}", uuid::Uuid::new_v4());
    let repo = PgCatalogSearchRepo::new(pool.clone());
    let mut ids = Vec::new();
    for (instrument, kit) in [
        (Instrument::Percussion, Some((3, false))),
        (Instrument::Percussion, Some((6, true))),
        (Instrument::Percussion, None),
        (Instrument::Keyboard, None),
    ] {
        let entry = entry(source, meta("Someone", instrument, kit));
        assert!(repo.insert_proposed(&entry, true).await.expect("propose"));
        ids.push(entry.id);
    }
    // The crawler's insert is never published by itself.
    let crawled = entry(
        source,
        meta("Someone", Instrument::Percussion, Some((5, true))),
    );
    assert!(
        PgCatalogRepo::new(pool.clone())
            .insert(&crawled)
            .await
            .expect("crawl")
    );
    sqlx::query(
        "UPDATE music.catalog_scores SET moderation_status = 'accepted' WHERE id = $1::uuid",
    )
    .bind(&crawled.id)
    .execute(&pool)
    .await
    .expect("accept");

    let filter = |min_kit_pieces, max_kit_pieces, has_open_hi_hat| FacetFilters {
        min_kit_pieces,
        max_kit_pieces,
        has_open_hi_hat,
        ..Default::default()
    };
    let small = found(&pool, source, filter(None, Some(3), None), "").await;
    assert_eq!(small, [ids[0].clone()]);
    let full = found(&pool, source, filter(Some(6), None, None), "").await;
    assert_eq!(full, [ids[1].clone()]);
    let mut open = vec![ids[1].clone(), crawled.id.clone()];
    open.sort();
    assert_eq!(
        found(&pool, source, filter(None, None, Some(true)), "").await,
        open
    );
    let both = found(&pool, source, filter(None, Some(5), Some(true)), "").await;
    assert_eq!(both, [crawled.id]);
    assert_eq!(
        found(&pool, source, filter(None, None, None), "")
            .await
            .len(),
        5
    );
    clean(&pool, source).await;
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn an_upload_keeps_its_kit() {
    let pool = connect().await;
    let repo = PgUserScoreRepo::new(pool);
    let (id, owner_id) = (
        uuid::Uuid::now_v7().to_string(),
        uuid::Uuid::new_v4().to_string(),
    );
    let score = UserScore {
        id: id.clone(),
        owner_id: owner_id.clone(),
        level: "beginner".into(),
        rights_basis: "own_work".into(),
        rights_ack: true,
        sha256: id.clone(),
        size_bytes: 1,
        object_key: id.clone(),
        created_at: 1_700_000_000,
        favorite: true,
        proposed_catalog_id: None,
        meta: meta("Me", Instrument::Percussion, Some((4, true))),
    };
    repo.insert(&score).await.expect("insert");
    let read = repo.get_owned(&id, &owner_id).await.expect("read");
    assert_eq!(read, Some(score));
    repo.delete_owned(&id, &owner_id).await.expect("clean up");
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn a_suggestion_finds_every_spelling_of_the_name() {
    let pool = connect().await;
    let source = &format!("it-{}", uuid::Uuid::new_v4());
    let repo = PgCatalogSearchRepo::new(pool.clone());
    // A name of its own, since suggestions are not limited to one source.
    let tag: String = uuid::Uuid::new_v4()
        .simple()
        .to_string()
        .chars()
        .map(|c| char::from(b'a' + c.to_digit(16).unwrap() as u8))
        .collect();
    let mut ids = Vec::new();
    for spelling in [
        format!("Zoé {tag} (1685-1750)"),
        format!("Zoé {tag} (1685-1750)"),
        format!("ZOE {tag}"),
    ] {
        let entry = entry(source, meta(&spelling, Instrument::Keyboard, None));
        repo.insert_proposed(&entry, true).await.expect("seed");
        ids.push(entry.id);
    }
    let hidden = entry(
        source,
        meta(&format!("Hidden {tag}"), Instrument::Keyboard, None),
    );
    repo.insert_proposed(&hidden, false).await.expect("seed");
    let drums = entry(
        source,
        meta(&format!("Drummer {tag}"), Instrument::Percussion, None),
    );
    repo.insert_proposed(&drums, true).await.expect("seed");
    ids.sort();

    let words = typed_words(&format!("zo {}", &tag[..20]));
    let spellings = repo
        .composer_counts(&words, Some(Instrument::Keyboard), true)
        .await
        .expect("counts");
    let suggestions = suggest(&words, spellings);
    assert_eq!(suggestions.len(), 1);
    assert_eq!(suggestions[0].name, format!("Zoé {tag} (1685-1750)"));
    let chosen = found(
        &pool,
        source,
        FacetFilters::default(),
        &suggestions[0].author,
    )
    .await;
    assert_eq!(chosen, ids);

    let by_tag = typed_words(&tag);
    for (instrument, eligible, names) in [
        (Some(Instrument::Keyboard), true, 2),
        (Some(Instrument::Percussion), true, 1),
        (Some(Instrument::Percussion), false, 0),
        (None, true, 3),
        (None, false, 2),
    ] {
        let counts = repo
            .composer_counts(&by_tag, instrument, eligible)
            .await
            .expect("counts");
        assert_eq!(counts.len(), names, "{instrument:?} {eligible}");
    }
    clean(&pool, source).await;
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn the_completion_pass_writes_the_three_columns() {
    let pool = connect().await;
    let source = &format!("it-{}", uuid::Uuid::new_v4());
    let mut bare = meta("Someone", Instrument::Percussion, None);
    bare.facets.opening_notes = None;
    let entry = entry(source, bare);
    PgCatalogRepo::new(pool.clone())
        .insert(&entry)
        .await
        .expect("seed");
    let repo = PgAddedFacetsRepo::new(pool.clone());
    let id = uuid::Uuid::parse_str(&entry.id).unwrap();
    let before = uuid::Uuid::from_u128(id.as_u128() - 1).to_string();
    let stored = || async {
        let rows = repo.page(ScoreTable::Catalog, &before, 1).await.unwrap();
        assert_eq!(rows[0].id, entry.id);
        rows[0].stored.clone()
    };
    assert_eq!(stored().await, None);
    let facets = AddedFacets {
        opening_notes: Some("1 P 0 4/4 C5/4".into()),
        kit_pieces: Some(4),
        has_open_hi_hat: Some(false),
    };
    for value in [Some(facets), None] {
        repo.update(ScoreTable::Catalog, &entry.id, value.clone())
            .await
            .expect("update");
        assert_eq!(stored().await, value);
    }
    clean(&pool, source).await;
}
