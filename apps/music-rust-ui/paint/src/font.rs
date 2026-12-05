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

//! The Bravura font, embedded once for the whole spike, and the one metric the
//! engraving needs from it: a glyph's advance width.
//!
//! The back office centres some glyphs with SVG's `text-anchor="middle"`, which
//! makes the *browser* measure the text. Here that measurement is done once, from
//! the font's own tables, so every operation a shell receives has a plain
//! left-origin position and no shell ever measures text — which would otherwise be
//! the first place two frameworks disagree.

/// The font's family name, as its `name` table declares it.
pub const FONT_FAMILY: &str = "Bravura";

/// `Bravura.otf` (Steinberg, SIL OFL 1.1) — the very file the Flutter app bundles,
/// embedded from its place in the repository rather than copied a third time.
pub const BRAVURA_OTF: &[u8] = include_bytes!(concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../../music/assets/fonts/Bravura.otf"
));

/// Read-only access to Bravura's horizontal metrics.
pub struct Metrics {
    face: ttf_parser::Face<'static>,
}

impl Metrics {
    /// Parse the embedded font. The bytes are a compile-time constant checked by
    /// this crate's tests, so a parse failure is a build defect, not a runtime case.
    pub fn bravura() -> Self {
        let face = ttf_parser::Face::parse(BRAVURA_OTF, 0)
            .expect("the embedded Bravura.otf is a valid OpenType font");
        Self { face }
    }

    pub(crate) fn face(&self) -> &ttf_parser::Face<'static> {
        &self.face
    }

    /// Whether the font has a glyph for `ch`.
    pub fn has_glyph(&self, ch: char) -> bool {
        self.face.glyph_index(ch).is_some()
    }

    /// A glyph only a music font has, with its advance in ems: what a shell compares
    /// with its text system's answer to tell Bravura from a silent fallback font.
    pub fn probe(&self) -> (char, f64) {
        let ch = crate::smufl::NOTEHEAD_BLACK;
        (ch, self.advance_em(ch))
    }

    /// Advance width of `ch` in ems (multiply by the font size for points). Zero for
    /// a character the font does not have.
    pub fn advance_em(&self, ch: char) -> f64 {
        let units_per_em = f64::from(self.face.units_per_em());
        self.face
            .glyph_index(ch)
            .and_then(|id| self.face.glyph_hor_advance(id))
            .map_or(0.0, |advance| f64::from(advance) / units_per_em)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::smufl;

    #[test]
    fn the_embedded_font_has_every_glyph_the_engraving_uses() {
        let metrics = Metrics::bravura();
        for ch in [
            smufl::G_CLEF,
            smufl::F_CLEF,
            smufl::C_CLEF,
            smufl::NOTEHEAD_WHOLE,
            smufl::NOTEHEAD_HALF,
            smufl::NOTEHEAD_BLACK,
            smufl::FLAG_8TH_UP,
            smufl::FLAG_8TH_DOWN,
            smufl::FLAG_16TH_UP,
            smufl::FLAG_16TH_DOWN,
            smufl::FLAG_32ND_UP,
            smufl::FLAG_32ND_DOWN,
            smufl::ACCIDENTAL_FLAT,
            smufl::ACCIDENTAL_NATURAL,
            smufl::ACCIDENTAL_SHARP,
            smufl::ACCIDENTAL_DOUBLE_SHARP,
            smufl::ACCIDENTAL_DOUBLE_FLAT,
            smufl::REST_WHOLE,
            smufl::REST_HALF,
            smufl::REST_QUARTER,
            smufl::REST_8TH,
            smufl::REST_16TH,
            smufl::AUGMENTATION_DOT,
            smufl::SEGNO,
            smufl::CODA,
            smufl::REPEAT_1_BAR,
            smufl::REPEAT_2_BARS,
        ] {
            assert!(metrics.has_glyph(ch), "missing U+{:04X}", ch as u32);
        }
        for digit in 0..=9 {
            for ch in smufl::time_sig_number(digit) {
                assert!(metrics.has_glyph(ch), "missing U+{:04X}", ch as u32);
            }
        }
    }

    /// The hand-copied `NOTEHEAD_WIDTH` and the font must agree, or stems would
    /// attach beside the head. Bravura's em is four staff spaces.
    #[test]
    fn the_black_notehead_advance_matches_the_engraving_constant() {
        let staff_spaces = Metrics::bravura().advance_em(smufl::NOTEHEAD_BLACK) * 4.0;
        assert!(
            (staff_spaces - smufl::NOTEHEAD_WIDTH).abs() < 0.01,
            "advance is {staff_spaces} staff spaces"
        );
    }

    #[test]
    fn the_probe_is_a_glyph_the_font_has() {
        let metrics = Metrics::bravura();
        let (ch, advance) = metrics.probe();
        assert!(metrics.has_glyph(ch));
        assert!(advance > 0.0);
    }

    #[test]
    fn a_character_the_font_lacks_has_no_advance() {
        let metrics = Metrics::bravura();
        // U+10FFFF is a permanent noncharacter: no font maps it.
        assert!(!metrics.has_glyph('\u{10FFFF}'));
        assert_eq!(metrics.advance_em('\u{10FFFF}'), 0.0);
    }
}
