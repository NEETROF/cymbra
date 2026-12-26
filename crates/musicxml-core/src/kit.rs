//! The opening notes of a score, reduced to one short line of text that a list
//! can carry and an app can draw without the file (change:
//! add-music-opening-notes).
//!
//! The text is a contract with installed apps. Its first token is the version:
//! an app shows its plain card for a version it does not know, so any change to
//! the grammar below needs a new number.
//!
//! ```text
//! 1 <clef> <key> <beats>/<beat type> <event> <event> …
//!
//! clef    G2 | F4 | C3 | …  sign and line; P for a percussion staff
//! key     fifths on the circle, negative for flats
//! What a drummer must own to play a score (change: extend-music-catalogue-filters).

use std::collections::BTreeSet;

use crate::model::OPEN_HI_HAT_GM;
use crate::{InstrumentKind, ScoreDocument, instrument_of};

/// The kit facets of a drum score.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct KitFacets {
    /// Distinct pieces of the kit, each counted once however it is struck.
    pub pieces: u8,
    /// At least one stroke on the open hi-hat.
    pub open_hi_hat: bool,
}

/// The kit facets of `doc`, or `None` when it is not a drum score or when the sound
/// of one of its notes is unknown: the count would then be a guess.
pub fn kit_facets(doc: &ScoreDocument) -> Option<KitFacets> {
    if instrument_of(doc) != InstrumentKind::Percussion {
        return None;
    }
    let sounds = doc
        .measures
        .iter()
        .flat_map(|m| &m.notes)
        .filter(|n| !n.is_rest)
        .filter_map(|n| n.unpitched.as_ref())
        .map(|u| u.gm_number)
        .collect::<Option<BTreeSet<u32>>>()?;
    let pieces: BTreeSet<u32> = sounds.iter().copied().map(piece_of).collect();
    Some(KitFacets {
        pieces: u8::try_from(pieces.len()).unwrap_or(u8::MAX),
        open_hi_hat: sounds.contains(&OPEN_HI_HAT_GM),
    })
}

/// The piece that makes a General MIDI percussion sound (0-based), named by one of
/// its sounds. A sound that shares no piece stands for itself: each tom, each
/// cymbal, any other instrument.
fn piece_of(gm: u32) -> u32 {
    match gm {
        35 | 36 => 36,      // kick
        37 | 38 | 40 => 38, // snare, with its side stick
        42 | 44 | 46 => 42, // hi-hat: closed, by foot, open
        51 | 53 => 51,      // ride, on its bow or its bell
        other => other,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A one-bar drum score striking each General MIDI sound in turn; `None` is a
    /// note whose instrument is not declared.
    fn drums(sounds: &[Option<u32>]) -> ScoreDocument {
        let declared: String = sounds
            .iter()
            .flatten()
            .collect::<BTreeSet<_>>()
            .into_iter()
            .map(|gm| {
                format!(
                    "<score-instrument id=\"I{gm}\"/><midi-instrument id=\"I{gm}\">\
                     <midi-unpitched>{}</midi-unpitched></midi-instrument>",
                    gm + 1
                )
            })
            .collect();
        let notes: String = sounds
            .iter()
            .map(|gm| {
                let id = gm.map_or("MISSING".to_string(), |gm| format!("I{gm}"));
                format!("<note><unpitched/><duration>1</duration><instrument id=\"{id}\"/></note>")
            })
            .collect();
        parse(&format!(
            "<score-partwise><part-list><score-part id=\"P1\">{declared}</score-part></part-list>\
             <part id=\"P1\"><measure number=\"1\"><attributes><divisions>1</divisions></attributes>\
             {notes}<note><rest/><duration>1</duration></note></measure></part></score-partwise>"
        ))
    }

    fn parse(xml: &str) -> ScoreDocument {
        crate::parse(xml.as_bytes()).unwrap()
    }

    fn facets(sounds: &[u32]) -> (u8, bool) {
        let sounds: Vec<Option<u32>> = sounds.iter().copied().map(Some).collect();
        let kit = kit_facets(&drums(&sounds)).expect("known facets");
        (kit.pieces, kit.open_hi_hat)
    }

    #[test]
    fn the_foot_hi_hat_is_not_a_second_piece() {
        assert_eq!(facets(&[36, 38, 42, 44]), (3, false));
    }

    #[test]
    fn cymbals_count_one_each_and_the_open_hi_hat_is_told() {
        assert_eq!(facets(&[36, 38, 46, 49, 51]), (5, true));
        assert_eq!(facets(&[49, 57]), (2, false), "two crashes");
    }

    #[test]
    fn strokes_on_one_piece_count_once() {
        assert_eq!(facets(&[37, 38, 40]), (1, false), "snare and side stick");
        assert_eq!(facets(&[35, 36]), (1, false), "kick");
        assert_eq!(facets(&[42, 46, 42, 46]), (1, true), "hi-hat");
        assert_eq!(facets(&[51, 53]), (1, false), "ride and its bell");
    }

    #[test]
    fn each_tom_and_any_other_instrument_count_one() {
        assert_eq!(facets(&[41, 43, 45, 47, 48, 50]), (6, false));
        assert_eq!(facets(&[38, 54, 56]), (3, false), "tambourine and cowbell");
    }

    #[test]
    fn an_unresolved_sound_makes_both_unknown() {
        assert_eq!(kit_facets(&drums(&[Some(46), None, Some(38)])), None);
        assert_eq!(kit_facets(&parse(crate::fixtures::DEGRADED)), None);
    }

    #[test]
    fn a_score_for_another_instrument_has_none() {
        assert_eq!(kit_facets(&parse(crate::fixtures::MIXED)), None);
        let keyboard = parse(
            "<score-partwise><part-list><score-part id=\"P1\"/></part-list><part id=\"P1\">\
             <measure number=\"1\"><note><pitch><step>C</step><octave>4</octave></pitch>\
             <duration>1</duration></note></measure></part></score-partwise>",
        );
        assert_eq!(kit_facets(&keyboard), None);
    }

    #[test]
    fn the_score_facets_carry_both() {
        let f = crate::ScoreFacets::from_document(&parse(crate::fixtures::ROCK_GROOVE));
        assert_eq!((f.kit_pieces, f.has_open_hi_hat), (Some(3), Some(false)));
        let f = crate::ScoreFacets::from_document(&parse(crate::fixtures::MIXED));
        assert_eq!((f.kit_pieces, f.has_open_hi_hat), (None, None));
    }
}
