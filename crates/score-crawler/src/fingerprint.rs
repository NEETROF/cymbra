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

//! A musical content fingerprint — dedup that survives re-encoding.
//!
//! The SHA-256 of the canonical MusicXML catches only byte-identical files. This
//! fingerprint hashes the *music itself* — each note's onset, staff, pitch (MIDI;
//! for percussion, the drum played) and duration, normalised to a divisions-independent grid and canonically
//! ordered — so the same piece exported by different editors (MuseScore vs
//! LilyPond, different `divisions`) yields the same fingerprint. It ignores
//! lyrics, dynamics, and articulations, so two scores that differ only in words
//! (e.g. hymn verses over one tune) collapse to one — desirable for a
//! playable-notes corpus, but see the trade-off in the crawler README.
//!
//! Transposition is NOT normalised away: a piece and its transposition are
//! different playable scores and keep distinct fingerprints.

use cymbra_musicxml_core::{ScoreDocument, Unpitched};

use crate::crawl::sha256_hex;
use crate::difficulty::pitch_midi;

/// A 1/24-of-a-quarter grid: fine enough for triplets and 32nd notes while
/// absorbing `divisions` differences between encodings.
const GRID: f64 = 24.0;

/// The musical content fingerprint (hex SHA-256) of a parsed score.
pub fn content_fingerprint(doc: &ScoreDocument) -> String {
    let div = doc.attributes.divisions.max(1) as f64;
    let mut canon = String::new();
    for m in &doc.measures {
        let mut tokens: Vec<String> = m
            .notes
            .iter()
            .map(|n| {
                let onset = grid(n.position_divisions, div);
                let dur = grid(n.duration_divisions, div);
                let pitch = match (&n.pitch, &n.unpitched) {
                    _ if n.is_rest => "r".to_string(),
                    (Some(p), _) => pitch_midi(p).to_string(),
                    (None, Some(u)) => drum_token(u),
                    (None, None) => "r".to_string(),
                };
                // onset@staff:pitch:duration — sorted so voice/note ordering
                // differences between encodings don't change the fingerprint.
                format!("{onset}@{}:{pitch}:{dur}", n.staff)
            })
            .collect();
        tokens.sort();
        canon.push_str(&tokens.join(","));
        canon.push('|');
    }
    sha256_hex(canon.as_bytes())
}

/// The drum a percussion note plays: `x` + its General MIDI number, so it never
/// reads as the pitch of the same number. A note whose sound is unresolved falls
/// back to its written staff position (`x?C5`), the only thing left that tells
/// two such drums apart.
fn drum_token(u: &Unpitched) -> String {
    match u.gm_number {
        Some(gm) => format!("x{gm}"),
        None => format!("x?{}{}", u.display_step, u.display_octave),
    }
}

/// Snaps a division count onto the shared [`GRID`], independent of `divisions`.
fn grid(divisions_ticks: u32, divisions: f64) -> i64 {
    ((divisions_ticks as f64) * GRID / divisions).round() as i64
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parse(xml: &str) -> ScoreDocument {
        cymbra_musicxml_core::parse(xml.as_bytes()).unwrap()
    }

    // The same two notes (C4, D4 quarters) but encoded with different
    // `divisions` (1 vs 4) — different bytes, identical music.
    const DIV1: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>
<part id="P1"><measure number="1"><attributes><divisions>1</divisions>
<time><beats>4</beats><beat-type>4</beat-type></time></attributes>
<note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type></note>
<note><pitch><step>D</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type></note>
</measure></part></score-partwise>"#;

    const DIV4: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Klavier</part-name></score-part></part-list>
<part id="P1"><measure number="1"><attributes><divisions>4</divisions>
<time><beats>4</beats><beat-type>4</beat-type></time></attributes>
<note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration><type>quarter</type></note>
<note><pitch><step>D</step><octave>4</octave></pitch><duration>4</duration><type>quarter</type></note>
</measure></part></score-partwise>"#;

    // Different notes (E4, F4).
    const OTHER: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>
<part id="P1"><measure number="1"><attributes><divisions>1</divisions>
<time><beats>4</beats><beat-type>4</beat-type></time></attributes>
<note><pitch><step>E</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type></note>
<note><pitch><step>F</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type></note>
</measure></part></score-partwise>"#;

    #[test]
    fn same_music_different_encoding_same_fingerprint() {
        assert_eq!(
            content_fingerprint(&parse(DIV1)),
            content_fingerprint(&parse(DIV4))
        );
    }

    #[test]
    fn different_music_different_fingerprint() {
        assert_ne!(
            content_fingerprint(&parse(DIV1)),
            content_fingerprint(&parse(OTHER))
        );
    }

    #[test]
    fn fingerprint_is_hex_sha256() {
        let fp = content_fingerprint(&parse(DIV1));
        assert_eq!(fp.len(), 64);
        assert!(fp.chars().all(|c| c.is_ascii_hexdigit()));
    }

    // Pitched music using everything the fingerprint reads: an altered note, a
    // chord, a rest, and a second staff.
    const PITCHED: &str = r#"<?xml version="1.0"?>
<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>
<part id="P1"><measure number="1"><attributes><divisions>2</divisions><staves>2</staves>
<time><beats>2</beats><beat-type>4</beat-type></time></attributes>
<note><pitch><step>F</step><alter>1</alter><octave>4</octave></pitch><duration>1</duration><staff>1</staff></note>
<note><chord/><pitch><step>A</step><octave>4</octave></pitch><duration>1</duration><staff>1</staff></note>
<note><rest/><duration>3</duration><staff>1</staff></note>
<backup><duration>4</duration></backup>
<note><pitch><step>D</step><octave>3</octave></pitch><duration>4</duration><staff>2</staff></note>
</measure></part></score-partwise>"#;

    /// Two quarter notes for a kit of bass drum (GM 36), snare (GM 38) and an
    /// instrument with no General MIDI number. Each note is
    /// (instrument id, display step, display octave).
    fn drums(notes: [(&str, char, i32); 2]) -> ScoreDocument {
        let notes: String = notes
            .iter()
            .map(|(id, step, octave)| {
                format!(
                    "<note><unpitched><display-step>{step}</display-step>\
                     <display-octave>{octave}</display-octave></unpitched>\
                     <duration>1</duration><instrument id=\"{id}\"/></note>"
                )
            })
            .collect();
        parse(&format!(
            r#"<?xml version="1.0"?>
<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Drums</part-name>
<score-instrument id="KICK"><instrument-name>Bass Drum</instrument-name></score-instrument>
<score-instrument id="SNARE"><instrument-name>Snare</instrument-name></score-instrument>
<score-instrument id="UNKNOWN"><instrument-name>Unknown</instrument-name></score-instrument>
<midi-instrument id="KICK"><midi-unpitched>37</midi-unpitched></midi-instrument>
<midi-instrument id="SNARE"><midi-unpitched>39</midi-unpitched></midi-instrument>
</score-part></part-list>
<part id="P1"><measure number="1"><attributes><divisions>1</divisions>
<time><beats>2</beats><beat-type>4</beat-type></time></attributes>
{notes}</measure></part></score-partwise>"#
        ))
    }

    #[test]
    fn same_rhythm_different_drums_different_fingerprint() {
        assert_ne!(
            content_fingerprint(&drums([("KICK", 'F', 4), ("SNARE", 'C', 5)])),
            content_fingerprint(&drums([("SNARE", 'C', 5), ("KICK", 'F', 4)]))
        );
    }

    #[test]
    fn same_drums_written_elsewhere_on_the_staff_same_fingerprint() {
        // Editors place the same drum on different lines; the sound decides.
        assert_eq!(
            content_fingerprint(&drums([("KICK", 'F', 4), ("SNARE", 'C', 5)])),
            content_fingerprint(&drums([("KICK", 'E', 4), ("SNARE", 'D', 5)]))
        );
    }

    #[test]
    fn unresolved_drums_are_told_apart_by_written_position() {
        assert_ne!(
            content_fingerprint(&drums([("UNKNOWN", 'F', 4), ("UNKNOWN", 'C', 5)])),
            content_fingerprint(&drums([("UNKNOWN", 'C', 5), ("UNKNOWN", 'F', 4)]))
        );
    }

    #[test]
    fn pitched_fingerprint_is_stable() {
        // Stored in `catalog_scores.content_fingerprint`: a change here silently
        // stops ingest from recognising every score already in the catalogue.
        assert_eq!(
            content_fingerprint(&parse(PITCHED)),
            "2bee225e6dc4a7a683483b2eee8f6c75e916535734c82dc55f4d5f628498dcb7"
        );
    }
}
