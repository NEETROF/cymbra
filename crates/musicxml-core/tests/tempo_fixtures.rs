//! The shared timeline fixtures (`testdata/tempo`, see its README), asserted here
//! for the engine and in `apps/music/test/state/tempo_fixtures_test.dart` for the app.

use std::path::PathBuf;

use cymbra_musicxml_core::{ScoreDocument, parse, schedule};
use serde_json::Value;

const FIXTURES: [&str; 8] = [
    "change-inside-bar",
    "competing-marks",
    "compound-metre",
    "no-tempo",
    "offset-mark",
    "repeat-held-note-ritardando",
    "single-tempo",
    "tied-percussion",
];

fn path(file: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("testdata/tempo")
        .join(file)
}

fn document(name: &str) -> ScoreDocument {
    parse(&std::fs::read(path(&format!("{name}.musicxml"))).unwrap()).unwrap()
}

#[test]
fn every_fixture_plays_at_its_expected_times() {
    for name in FIXTURES {
        let expected: Value =
            serde_json::from_slice(&std::fs::read(path(&format!("{name}.expected.json"))).unwrap())
                .unwrap();
        let document = document(name);
        let s = schedule(&document);
        let notes: Vec<_> = s
            .notes
            .iter()
            .map(|n| serde_json::json!([n.midi, n.onset_ms, n.duration_ms]))
            .collect();
        assert_eq!(Value::from(notes), expected["notes"], "{name}: notes");
        assert_eq!(
            Value::from(s.measure_start_ms),
            expected["measureStartMs"],
            "{name}: measure starts"
        );
        assert_eq!(
            Value::from(s.song_end_ms),
            expected["songEndMs"],
            "{name}: end"
        );
        assert_eq!(
            Value::from(document.main_tempo),
            expected["mainTempo"],
            "{name}: main tempo"
        );
    }
}

/// The app's tests read the parsed document, so it must be the one the engine
/// produces today.
#[cfg(feature = "serde")]
#[test]
fn the_parsed_documents_are_up_to_date() {
    for name in FIXTURES {
        let file = path(&format!("{name}.document.json"));
        let parsed = serde_json::to_value(document(name)).unwrap();
        if std::env::var_os("UPDATE_TEMPO_FIXTURES").is_some() {
            std::fs::write(&file, format!("{parsed:#}\n")).unwrap();
        }
        let stored: Value = serde_json::from_slice(&std::fs::read(&file).unwrap()).unwrap();
        assert_eq!(stored, parsed, "{name}: see testdata/tempo/README.md");
    }
}
