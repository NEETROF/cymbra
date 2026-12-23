//! The catalogue's names and search against a real Postgres (change:
//! localize-music-catalog-names): the migration, every write path, the ranking, the
//! import and the rebuild. The in-memory fake mirrors these rules; this is where the
//! mirror is checked against the original.

use cymbra_music::catalog_edit::MetadataChanges;
use cymbra_music::catalog_search::{CatalogHit, CatalogSearchParams, CatalogSearchRepo};
use cymbra_music::{
    LocalizedName, NameListRow, PgCatalogSearchRepo, PgNameImportRepo, PgSearchRebuildRepo,
    run_name_import, run_search_rebuild,
};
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

/// Insert an accepted row as an older crawler did: no search text, no title key. The
/// source is unique to the test, so parallel tests never see each other's rows.
async fn seed(pool: &PgPool, source: &str, title: &str, composer: &str) -> String {
    let id = uuid::Uuid::now_v7();
    sqlx::query(
        "INSERT INTO music.catalog_scores (id, source, source_url, source_item_id, license, \
            confidence, sha256, origin_format, conversion_status, object_key, work_key, \
            moderation_status, title, composer) \
         VALUES ($1, $2, 'https://example.test', $3, 'CC0-1.0', 'verified', $3, 'mxl', \
            'converted', $3, '::', 'accepted', $4, $5)",
    )
    .bind(id)
    .bind(source)
    .bind(id.to_string())
    .bind(title)
    .bind(composer)
    .execute(pool)
    .await
    .expect("seed");
    id.to_string()
}

async fn clean(pool: &PgPool, source: &str) {
    sqlx::query("DELETE FROM music.catalog_scores WHERE source = $1")
        .bind(source)
        .execute(pool)
        .await
        .expect("clean up");
}

async fn search(pool: &PgPool, source: &str, text: &str, author: &str) -> Vec<CatalogHit> {
    let params = CatalogSearchParams {
        text: SearchQuery::parse(text),
        author: SearchQuery::parse(author),
        source: Some(source.into()),
        limit: 50,
        ..Default::default()
    };
    let repo = PgCatalogSearchRepo::new(pool.clone());
    let (hits, total) = repo.search(&params).await.expect("search");
    assert_eq!(total as usize, hits.len());
    hits
}

async fn ids(pool: &PgPool, source: &str, text: &str) -> Vec<String> {
    let hits = search(pool, source, text, "").await;
    hits.into_iter().map(|h| h.id).collect()
}

fn name(lang: &str, title: Option<&str>, composer: Option<&str>) -> LocalizedName {
    LocalizedName {
        lang: lang.into(),
        title: title.map(Into::into),
        composer: composer.map(Into::into),
    }
}

fn listed(source: &str, item: &str, names: Vec<LocalizedName>) -> NameListRow {
    NameListRow {
        source: source.into(),
        source_item_id: item.into(),
        names,
    }
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn searches_every_language_and_tolerates_typos() {
    let pool = connect().await;
    let source = &format!("it-{}", uuid::Uuid::new_v4());
    let elise = seed(&pool, source, "Für Elise", "Ludwig van Beethoven").await;
    let op9 = seed(&pool, source, "Nocturne Op. 9 No. 2", "Frédéric Chopin").await;
    let op29 = seed(&pool, source, "Impromptu Op. 29", "Frédéric Chopin").await;
    let swan = seed(&pool, source, "Swan Lake", "Tchaikovsky").await;

    // Displayed but unsearchable, until the rebuild; a second run has nothing to do.
    assert!(ids(&pool, source, "elise").await.is_empty());
    let rebuild = PgSearchRebuildRepo::new(pool.clone());
    let report = run_search_rebuild(&rebuild, true, 2).await.unwrap();
    assert!(report.repaired_titles >= 4, "{report:?}");
    assert_eq!(report.errors, 0);
    assert_eq!(ids(&pool, source, "elise").await, [elise.as_str()]);

    // Import: a dry run stores nothing, a second pass changes nothing.
    let list = [
        listed(
            source,
            &elise,
            vec![
                name("fr", Some("La Lettre à Élise"), None),
                name("es", Some("Para Elisa"), None),
            ],
        ),
        listed(
            source,
            &swan,
            vec![name("fr", None, Some("Piotr Ilitch Tchaïkovski"))],
        ),
        listed(source, "gone", vec![name("fr", Some("Rien"), None)]),
    ];
    let import = PgNameImportRepo::new(pool.clone());
    run_name_import(&import, &list, false).await.unwrap();
    assert!(ids(&pool, source, "lettre").await.is_empty());
    let report = run_name_import(&import, &list, true).await.unwrap();
    assert_eq!((report.filled, report.names, report.errors), (2, 3, 0));
    assert_eq!(report.unmatched, [format!("{source}/gone")]);
    let again = [listed(
        source,
        &elise,
        vec![name("fr", Some("Autre"), None)],
    )];
    let report = run_name_import(&import, &again, true).await.unwrap();
    assert_eq!((report.filled, report.skipped), (0, 1));

    for q in [
        "lettre a elise",
        "beethoven elise",
        "elise beethoven",
        "elisa",
    ] {
        assert_eq!(ids(&pool, source, q).await, [elise.as_str()], "{q}");
    }
    assert!(ids(&pool, source, "chopin elise").await.is_empty());
    assert!(ids(&pool, source, "%").await.is_empty());
    assert_eq!(ids(&pool, source, "chopin op 9").await, [op9.as_str()]);
    assert_eq!(ids(&pool, source, "nocturn chopn").await, [op9.as_str()]);
    assert_eq!(ids(&pool, source, "beetoven").await, [elise.as_str()]);
    assert_eq!(ids(&pool, source, "elize").await, [elise.as_str()]);
    // Browsing stays on the original title.
    assert_eq!(
        ids(&pool, source, "").await,
        [elise, op29, op9, swan.clone()]
    );

    let hits = search(&pool, source, "", "Tchaïkovski").await;
    assert_eq!(hits.len(), 1);
    assert_eq!(hits[0].id, swan);
    assert_eq!(hits[0].composer.as_deref(), Some("Tchaikovsky"));
    assert_eq!(hits[0].names.len(), 1);
    clean(&pool, source).await;
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn ranks_exact_matches_then_the_closest_title() {
    let pool = connect().await;
    let source = &format!("it-{}", uuid::Uuid::new_v4());
    let typo = seed(&pool, source, "A Nocturn", "Anon").await;
    let long = seed(&pool, source, "Grand Nocturne for Two Pianos", "Anon").await;
    let close = seed(&pool, source, "Notturno", "Anon").await;
    let rebuild = PgSearchRebuildRepo::new(pool.clone());
    run_search_rebuild(&rebuild, true, 100).await.unwrap();
    let list = [listed(
        source,
        &close,
        vec![name("fr", Some("Nocturne"), None)],
    )];
    run_name_import(&PgNameImportRepo::new(pool.clone()), &list, true)
        .await
        .unwrap();
    assert_eq!(ids(&pool, source, "nocturne").await, [close, long, typo]);
    clean(&pool, source).await;
}

#[tokio::test]
#[ignore = "needs docker compose (Postgres) with per-module roles"]
async fn an_edit_moves_the_search_text_and_is_audited() {
    let pool = connect().await;
    let source = &format!("it-{}", uuid::Uuid::new_v4());
    let id = seed(&pool, source, "Mondscheinsonate", "Beethoven").await;
    let repo = PgCatalogSearchRepo::new(pool.clone());
    let editor = uuid::Uuid::new_v4().to_string();
    let edit = async |changes: MetadataChanges| {
        let hit = repo.hit_by_id(&id, true).await.unwrap().unwrap();
        let current = cymbra_music::catalog_edit::CurrentMeta {
            title: hit.title,
            composer: hit.composer,
            arranger: hit.arranger,
            level: hit.level,
            names: hit.names,
        };
        let plan = cymbra_music::catalog_edit::plan_edit(&current, &changes).unwrap();
        assert!(repo.apply_metadata_edit(&id, &editor, &plan).await.unwrap());
    };
    let names = |title: &str| MetadataChanges {
        names: vec![name("it", Some(title), None)],
        ..Default::default()
    };

    edit(names("Chiaro di luna")).await;
    assert_eq!(ids(&pool, source, "chiaro luna").await, [id.as_str()]);
    edit(names("Al lume")).await;
    assert!(ids(&pool, source, "chiaro").await.is_empty());
    edit(names("")).await;
    assert!(ids(&pool, source, "lume").await.is_empty());
    assert!(
        repo.hit_by_id(&id, true)
            .await
            .unwrap()
            .unwrap()
            .names
            .is_empty()
    );
    edit(MetadataChanges {
        title: Some("Moonlight Sonata".into()),
        ..Default::default()
    })
    .await;
    assert_eq!(ids(&pool, source, "moonlight").await, [id.as_str()]);
    assert!(ids(&pool, source, "mondschein").await.is_empty());

    let fields: Vec<String> = sqlx::query_scalar(
        "SELECT field FROM music.catalog_edits WHERE catalog_score_id = $1::uuid ORDER BY id",
    )
    .bind(&id)
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(fields, ["title.it", "title.it", "title.it", "title"]);
    clean(&pool, source).await;
}
