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

//! SMuFL (Bravura) glyph code points and engraving metrics — a translation of the
//! back office's `smufl.ts` (itself mirroring the app's `smufl.dart`).
//!
//! Glyphs are positioned in *staff spaces*. Bravura's em is 4 staff spaces, so a
//! glyph drawn at font size `4 * staff_space` with its baseline on the SMuFL origin
//! renders at the right size.

use cymbra_musicxml_core::{ClefSign, NoteEvent};

// --- Glyph code points (SMuFL standard) ---------------------------------------
pub const NOTEHEAD_WHOLE: char = '\u{E0A2}';
pub const NOTEHEAD_HALF: char = '\u{E0A3}';
pub const NOTEHEAD_BLACK: char = '\u{E0A4}';

pub const G_CLEF: char = '\u{E050}';
pub const C_CLEF: char = '\u{E05C}';
pub const F_CLEF: char = '\u{E062}';

pub const FLAG_8TH_UP: char = '\u{E240}';
pub const FLAG_8TH_DOWN: char = '\u{E241}';
pub const FLAG_16TH_UP: char = '\u{E242}';
pub const FLAG_16TH_DOWN: char = '\u{E243}';
pub const FLAG_32ND_UP: char = '\u{E244}';
pub const FLAG_32ND_DOWN: char = '\u{E245}';

pub const ACCIDENTAL_FLAT: char = '\u{E260}';
pub const ACCIDENTAL_NATURAL: char = '\u{E261}';
pub const ACCIDENTAL_SHARP: char = '\u{E262}';
pub const ACCIDENTAL_DOUBLE_SHARP: char = '\u{E263}';
pub const ACCIDENTAL_DOUBLE_FLAT: char = '\u{E264}';

pub const REST_WHOLE: char = '\u{E4E3}';
pub const REST_HALF: char = '\u{E4E4}';
pub const REST_QUARTER: char = '\u{E4E5}';
pub const REST_8TH: char = '\u{E4E6}';
pub const REST_16TH: char = '\u{E4E7}';

pub const AUGMENTATION_DOT: char = '\u{E1E7}';

pub const SEGNO: char = '\u{E047}';
pub const CODA: char = '\u{E048}';
pub const REPEAT_1_BAR: char = '\u{E500}';
pub const REPEAT_2_BARS: char = '\u{E501}';

/// `timeSig0`; digits follow contiguously.
const TIME_SIG_0: u32 = 0xE080;

// --- Engraving defaults (staff spaces), from bravura_metadata.json -------------
pub const STAFF_LINE_THICKNESS: f64 = 0.13;
pub const STEM_THICKNESS: f64 = 0.12;
pub const BEAM_THICKNESS: f64 = 0.5;
pub const LEGER_LINE_THICKNESS: f64 = 0.16;
pub const LEGER_LINE_EXTENSION: f64 = 0.4;
pub const THIN_BARLINE_THICKNESS: f64 = 0.16;
pub const THICK_BARLINE_THICKNESS: f64 = 0.5;

// noteheadBlack bbox width + stem-attachment anchors (staff spaces).
pub const NOTEHEAD_WIDTH: f64 = 1.18;
pub const STEM_UP_ANCHOR_X: f64 = 1.18;
pub const STEM_UP_ANCHOR_Y: f64 = 0.168;
pub const STEM_DOWN_ANCHOR_X: f64 = 0.0;
pub const STEM_DOWN_ANCHOR_Y: f64 = -0.168;

/// Key-signature accidental positions (diatonic staff steps from the treble bottom
/// line E4, each step half a staff space), in fifths order. Bass = −2.
pub const SHARP_STEPS: [i32; 7] = [8, 5, 9, 6, 3, 7, 4]; // F C G D A E B
pub const FLAT_STEPS: [i32; 7] = [4, 7, 3, 6, 2, 5, 1]; // B E A D G C F

/// A time-signature number as its glyphs, one per decimal digit.
pub fn time_sig_number(n: u32) -> Vec<char> {
    n.to_string()
        .chars()
        .filter_map(|c| c.to_digit(10))
        .filter_map(|d| char::from_u32(TIME_SIG_0 + d))
        .collect()
}

/// Clef glyph for a pitched clef sign. The percussion sign never reaches this
/// crate's engraving path (percussion documents are refused up front), so it falls
/// back to the treble clef here rather than carrying an unused glyph.
pub fn clef_glyph(sign: ClefSign) -> char {
    match sign {
        ClefSign::F => F_CLEF,
        ClefSign::C => C_CLEF,
        ClefSign::G | ClefSign::Percussion => G_CLEF,
    }
}

/// Accidental glyph for a MusicXML accidental token, or `None` if unsupported.
pub fn accidental_glyph(token: &str) -> Option<char> {
    match token {
        "flat" => Some(ACCIDENTAL_FLAT),
        "natural" => Some(ACCIDENTAL_NATURAL),
        "sharp" => Some(ACCIDENTAL_SHARP),
        "double-sharp" | "sharp-sharp" => Some(ACCIDENTAL_DOUBLE_SHARP),
        "flat-flat" => Some(ACCIDENTAL_DOUBLE_FLAT),
        _ => None,
    }
}

/// Note-head glyph for a note, from its type or (absent a type) its duration.
pub fn head_glyph(note: &NoteEvent, divisions: u32) -> char {
    match note.note_type.as_deref() {
        Some("whole") => NOTEHEAD_WHOLE,
        Some("half") => NOTEHEAD_HALF,
        Some(_) => NOTEHEAD_BLACK,
        None if note.duration_divisions >= 4 * divisions => NOTEHEAD_WHOLE,
        None if note.duration_divisions >= 2 * divisions => NOTEHEAD_HALF,
        None => NOTEHEAD_BLACK,
    }
}

/// Flag glyph for an unbeamed eighth-or-shorter note, or `None`.
pub fn flag_glyph(note: &NoteEvent, up: bool) -> Option<char> {
    match (note.note_type.as_deref(), up) {
        (Some("eighth"), true) => Some(FLAG_8TH_UP),
        (Some("eighth"), false) => Some(FLAG_8TH_DOWN),
        (Some("16th"), true) => Some(FLAG_16TH_UP),
        (Some("16th"), false) => Some(FLAG_16TH_DOWN),
        (Some("32nd"), true) => Some(FLAG_32ND_UP),
        (Some("32nd"), false) => Some(FLAG_32ND_DOWN),
        _ => None,
    }
}

/// Number of flags/beams a note carries (16th = 2, …).
pub fn flag_count(note: &NoteEvent) -> u32 {
    match note.note_type.as_deref() {
        Some("eighth") => 1,
        Some("16th") => 2,
        Some("32nd") => 3,
        Some("64th") => 4,
        _ => 0,
    }
}

/// Rest glyph for a note-type token, defaulting to a quarter rest.
pub fn rest_glyph(note: &NoteEvent) -> char {
    match note.note_type.as_deref() {
        Some("whole") => REST_WHOLE,
        Some("half") => REST_HALF,
        Some("eighth") => REST_8TH,
        Some("16th") => REST_16TH,
        _ => REST_QUARTER,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn note(note_type: Option<&str>, duration: u32) -> NoteEvent {
        NoteEvent {
            staff: 1,
            voice: 1,
            position_divisions: 0,
            pitch: None,
            is_rest: false,
            is_chord: false,
            is_grace: false,
            duration_divisions: duration,
            note_type: note_type.map(str::to_owned),
            dots: 0,
            accidental: None,
            tie_start: false,
            tie_stop: false,
            slur_start: false,
            slur_stop: false,
            tuplet: None,
            stem: None,
            beams: Vec::new(),
            lyric: None,
            unpitched: None,
            instrument_id: None,
        }
    }

    /// The code points are the SMuFL standard's; a typo here draws the wrong symbol
    /// and nothing else would notice.
    #[test]
    fn code_points_match_the_smufl_standard() {
        assert_eq!(G_CLEF as u32, 0xE050);
        assert_eq!(F_CLEF as u32, 0xE062);
        assert_eq!(C_CLEF as u32, 0xE05C);
        assert_eq!(NOTEHEAD_WHOLE as u32, 0xE0A2);
        assert_eq!(NOTEHEAD_HALF as u32, 0xE0A3);
        assert_eq!(NOTEHEAD_BLACK as u32, 0xE0A4);
        assert_eq!(FLAG_8TH_UP as u32, 0xE240);
        assert_eq!(FLAG_8TH_DOWN as u32, 0xE241);
        assert_eq!(FLAG_16TH_UP as u32, 0xE242);
        assert_eq!(FLAG_32ND_DOWN as u32, 0xE245);
        assert_eq!(ACCIDENTAL_FLAT as u32, 0xE260);
        assert_eq!(ACCIDENTAL_NATURAL as u32, 0xE261);
        assert_eq!(ACCIDENTAL_SHARP as u32, 0xE262);
        assert_eq!(REST_WHOLE as u32, 0xE4E3);
        assert_eq!(REST_HALF as u32, 0xE4E4);
        assert_eq!(REST_QUARTER as u32, 0xE4E5);
        assert_eq!(REST_8TH as u32, 0xE4E6);
        assert_eq!(REST_16TH as u32, 0xE4E7);
        assert_eq!(AUGMENTATION_DOT as u32, 0xE1E7);
    }

    #[test]
    fn time_signature_numbers_are_one_glyph_per_digit() {
        assert_eq!(time_sig_number(4), vec!['\u{E084}']);
        assert_eq!(time_sig_number(12), vec!['\u{E081}', '\u{E082}']);
    }

    #[test]
    fn clefs_map_by_sign() {
        assert_eq!(clef_glyph(ClefSign::G), G_CLEF);
        assert_eq!(clef_glyph(ClefSign::F), F_CLEF);
        assert_eq!(clef_glyph(ClefSign::C), C_CLEF);
    }

    #[test]
    fn accidentals_map_by_token() {
        assert_eq!(accidental_glyph("sharp"), Some(ACCIDENTAL_SHARP));
        assert_eq!(accidental_glyph("flat"), Some(ACCIDENTAL_FLAT));
        assert_eq!(accidental_glyph("natural"), Some(ACCIDENTAL_NATURAL));
        assert_eq!(
            accidental_glyph("double-sharp"),
            Some(ACCIDENTAL_DOUBLE_SHARP)
        );
        assert_eq!(
            accidental_glyph("sharp-sharp"),
            Some(ACCIDENTAL_DOUBLE_SHARP)
        );
        assert_eq!(accidental_glyph("flat-flat"), Some(ACCIDENTAL_DOUBLE_FLAT));
        assert_eq!(accidental_glyph("quarter-sharp"), None);
    }

    #[test]
    fn heads_follow_the_type_then_the_duration() {
        assert_eq!(head_glyph(&note(Some("whole"), 0), 4), NOTEHEAD_WHOLE);
        assert_eq!(head_glyph(&note(Some("half"), 0), 4), NOTEHEAD_HALF);
        assert_eq!(head_glyph(&note(Some("quarter"), 0), 4), NOTEHEAD_BLACK);
        assert_eq!(head_glyph(&note(None, 16), 4), NOTEHEAD_WHOLE);
        assert_eq!(head_glyph(&note(None, 8), 4), NOTEHEAD_HALF);
        assert_eq!(head_glyph(&note(None, 4), 4), NOTEHEAD_BLACK);
    }

    #[test]
    fn flags_and_rests_follow_the_type() {
        assert_eq!(
            flag_glyph(&note(Some("eighth"), 0), true),
            Some(FLAG_8TH_UP)
        );
        assert_eq!(
            flag_glyph(&note(Some("eighth"), 0), false),
            Some(FLAG_8TH_DOWN)
        );
        assert_eq!(flag_glyph(&note(Some("16th"), 0), true), Some(FLAG_16TH_UP));
        assert_eq!(
            flag_glyph(&note(Some("16th"), 0), false),
            Some(FLAG_16TH_DOWN)
        );
        assert_eq!(flag_glyph(&note(Some("32nd"), 0), true), Some(FLAG_32ND_UP));
        assert_eq!(
            flag_glyph(&note(Some("32nd"), 0), false),
            Some(FLAG_32ND_DOWN)
        );
        assert_eq!(flag_glyph(&note(Some("quarter"), 0), true), None);

        assert_eq!(flag_count(&note(Some("eighth"), 0)), 1);
        assert_eq!(flag_count(&note(Some("16th"), 0)), 2);
        assert_eq!(flag_count(&note(Some("32nd"), 0)), 3);
        assert_eq!(flag_count(&note(Some("64th"), 0)), 4);
        assert_eq!(flag_count(&note(Some("quarter"), 0)), 0);

        assert_eq!(rest_glyph(&note(Some("whole"), 0)), REST_WHOLE);
        assert_eq!(rest_glyph(&note(Some("half"), 0)), REST_HALF);
        assert_eq!(rest_glyph(&note(Some("eighth"), 0)), REST_8TH);
        assert_eq!(rest_glyph(&note(Some("16th"), 0)), REST_16TH);
        assert_eq!(rest_glyph(&note(None, 0)), REST_QUARTER);
    }
}
