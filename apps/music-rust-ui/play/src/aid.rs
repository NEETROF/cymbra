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

//! The reading aid: what a note is called and how long it is held, said while the
//! score waits for it. The app's `note_label.dart` and `reading_aid.dart`, in
//! English only.

/// How much the score says about the note it is waiting for.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Aid {
    Off,
    /// Its name, on its key: the app's default.
    #[default]
    Name,
    /// Its name, and the figure it is written as.
    NameAndRhythm,
}

impl Aid {
    pub const ALL: [Self; 3] = [Self::Off, Self::Name, Self::NameAndRhythm];

    pub fn label(self) -> &'static str {
        match self {
            Self::Off => "Off",
            Self::Name => "Note name",
            Self::NameAndRhythm => "Name + rhythm",
        }
    }
}

const LETTERS: [&str; 7] = ["C", "D", "E", "F", "G", "A", "B"];
const DEGREE_SEMITONES: [i32; 7] = [0, 2, 4, 5, 7, 9, 11];
/// How each of the twelve keys is spelled when nothing was written: with sharps,
/// or with flats in a key that has flats. A degree and an alteration.
const SHARP_SPELLING: [(usize, i32); 12] = [
    (0, 0),
    (0, 1),
    (1, 0),
    (1, 1),
    (2, 0),
    (3, 0),
    (3, 1),
    (4, 0),
    (4, 1),
    (5, 0),
    (5, 1),
    (6, 0),
];
const FLAT_SPELLING: [(usize, i32); 12] = [
    (0, 0),
    (1, -1),
    (1, 0),
    (2, -1),
    (2, 0),
    (3, 0),
    (4, -1),
    (4, 0),
    (5, -1),
    (5, 0),
    (6, -1),
    (6, 0),
];

/// The key a written staff step stands for when nothing alters it.
/// `diatonic` is `octave * 7 + degree`, C being degree 0: C4 is 28, and key 60.
pub fn natural_pitch(diatonic: i32) -> i32 {
    let (octave, degree) = (diatonic.div_euclid(7), diatonic.rem_euclid(7));
    (octave + 1) * 12 + DEGREE_SEMITONES[degree as usize]
}

/// The name of a note, as written when it was (`diatonic`) — an A♭ is not a G♯ —
/// and otherwise as the key signature spells its key.
pub fn name(pitch: u8, diatonic: Option<i32>, fifths: i32) -> String {
    let (degree, alter) = match diatonic {
        Some(diatonic) => (
            diatonic.rem_euclid(7) as usize,
            (i32::from(pitch) - natural_pitch(diatonic)).clamp(-2, 2),
        ),
        None if fifths < 0 => FLAT_SPELLING[usize::from(pitch % 12)],
        None => SHARP_SPELLING[usize::from(pitch % 12)],
    };
    let sign = match alter {
        -2 => "♭♭",
        -1 => "♭",
        1 => "♯",
        2 => "♯♯",
        _ => "",
    };
    format!("{}{sign}", LETTERS[degree])
}

/// A note value.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Figure {
    DoubleWhole,
    Whole,
    Half,
    Quarter,
    Eighth,
    Sixteenth,
    ThirtySecond,
}

impl Figure {
    /// From MusicXML's `<type>`.
    pub fn of(note_type: &str) -> Option<Self> {
        Some(match note_type {
            "breve" => Self::DoubleWhole,
            "whole" => Self::Whole,
            "half" => Self::Half,
            "quarter" => Self::Quarter,
            "eighth" => Self::Eighth,
            "16th" => Self::Sixteenth,
            "32nd" => Self::ThirtySecond,
            _ => return None,
        })
    }

    /// Its length, a whole note being 1.
    pub fn fraction(self) -> f64 {
        match self {
            Self::DoubleWhole => 2.0,
            Self::Whole => 1.0,
            Self::Half => 0.5,
            Self::Quarter => 0.25,
            Self::Eighth => 0.125,
            Self::Sixteenth => 0.0625,
            Self::ThirtySecond => 0.03125,
        }
    }

    /// The whole note as one Bravura glyph, stem and flags included.
    pub fn glyph(self) -> char {
        match self {
            Self::DoubleWhole => '\u{E1D0}',
            Self::Whole => '\u{E1D2}',
            Self::Half => '\u{E1D3}',
            Self::Quarter => '\u{E1D5}',
            Self::Eighth => '\u{E1D7}',
            Self::Sixteenth => '\u{E1D9}',
            Self::ThirtySecond => '\u{E1DB}',
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::DoubleWhole => "double whole note",
            Self::Whole => "whole note",
            Self::Half => "half note",
            Self::Quarter => "quarter note",
            Self::Eighth => "eighth note",
            Self::Sixteenth => "sixteenth note",
            Self::ThirtySecond => "thirty-second note",
        }
    }
}

/// Bravura's augmentation dot.
const DOT: char = '\u{E1E7}';

/// A figure as it is written, and how many beats that is here.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Rhythm {
    pub figure: Figure,
    pub dots: u32,
    /// In beats of the time signature, when that is a number worth saying:
    /// a multiple of a half.
    pub beats: Option<f64>,
}

impl Rhythm {
    /// `beat_type` is the lower number of the time signature.
    pub fn of(note_type: Option<&str>, dots: u32, beat_type: u32) -> Option<Self> {
        if beat_type == 0 {
            return None;
        }
        let figure = Figure::of(note_type?)?;
        let dots = dots.min(4);
        let dotted = figure.fraction() * (2.0 - 0.5_f64.powi(dots as i32));
        let halves = dotted * f64::from(beat_type) * 2.0;
        let beats = ((halves - halves.round()).abs() < 1e-6 && (1.0..=128.0).contains(&halves))
            .then(|| halves.round() / 2.0);
        Some(Self {
            figure,
            dots,
            beats,
        })
    }

    /// The figure and its dots, in Bravura.
    pub fn glyphs(&self) -> String {
        std::iter::once(self.figure.glyph())
            .chain(std::iter::repeat_n(DOT, self.dots as usize))
            .collect()
    }

    /// "dotted quarter note".
    pub fn prose(&self) -> String {
        match self.dots {
            0 => self.figure.name().to_owned(),
            1 => format!("dotted {}", self.figure.name()),
            _ => format!("double-dotted {}", self.figure.name()),
        }
    }

    /// "hold 1.5 beats".
    pub fn hold(&self) -> Option<String> {
        let beats = self.beats?;
        Some(if (beats - 1.0).abs() < 1e-9 {
            "hold 1 beat".to_owned()
        } else {
            format!("hold {beats} beats")
        })
    }
}

/// What the aid says about a step: the name of each note it asks for, by key,
/// and their figure when they all have the same.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Hint {
    pub names: Vec<(u8, String)>,
    pub rhythm: Option<Rhythm>,
}

impl Hint {
    pub fn name_of(&self, pitch: u8) -> Option<&str> {
        self.names
            .iter()
            .find(|(of, _)| *of == pitch)
            .map(|(_, name)| name.as_str())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_note_is_named_as_it_is_written() {
        // Key 68 on the A line is an A♭, on the G line a G♯.
        assert_eq!(name(68, Some(4 * 7 + 5), 0), "A♭");
        assert_eq!(name(68, Some(4 * 7 + 4), 0), "G♯");
        assert_eq!(name(60, Some(28), 0), "C");
        // B♯3 is key 60 too, and F double sharp is key 67.
        assert_eq!(name(60, Some(3 * 7 + 6), 0), "B♯");
        assert_eq!(name(67, Some(4 * 7 + 3), 0), "F♯♯");
    }

    #[test]
    fn an_unwritten_note_is_spelled_by_the_key() {
        assert_eq!(name(61, None, 2), "C♯");
        assert_eq!(name(61, None, -3), "D♭");
        assert_eq!(name(64, None, -3), "E");
    }

    #[test]
    fn a_figure_is_counted_in_the_beats_of_the_bar() {
        let quarter = Rhythm::of(Some("quarter"), 0, 4).expect("a quarter");
        assert_eq!(
            (quarter.prose().as_str(), quarter.hold().as_deref()),
            ("quarter note", Some("hold 1 beat"))
        );
        let dotted = Rhythm::of(Some("quarter"), 1, 4).expect("a dotted quarter");
        assert_eq!(
            (dotted.prose().as_str(), dotted.hold().as_deref()),
            ("dotted quarter note", Some("hold 1.5 beats"))
        );
        assert_eq!(dotted.glyphs().chars().count(), 2);
        // In 6/8 the beat is the eighth: a dotted quarter is three of them.
        let in_six_eight = Rhythm::of(Some("quarter"), 1, 8).expect("a dotted quarter");
        assert_eq!(in_six_eight.hold().as_deref(), Some("hold 3 beats"));
        // A sixteenth in 4/4 is a quarter of a beat: no number worth saying.
        assert_eq!(Rhythm::of(Some("16th"), 0, 4).expect("a 16th").hold(), None);
        assert_eq!(Rhythm::of(None, 0, 4), None);
        assert_eq!(Rhythm::of(Some("quarter"), 0, 0), None);
        assert_eq!(Rhythm::of(Some("1024th"), 0, 4), None);
    }

    #[test]
    fn every_aid_and_figure_has_a_name() {
        for aid in Aid::ALL {
            assert!(!aid.label().is_empty());
        }
        for figure in [
            Figure::DoubleWhole,
            Figure::Whole,
            Figure::Half,
            Figure::Quarter,
            Figure::Eighth,
            Figure::Sixteenth,
            Figure::ThirtySecond,
        ] {
            assert!(!figure.name().is_empty());
            assert!(('\u{E1D0}'..='\u{E1DB}').contains(&figure.glyph()));
        }
        let hint = Hint {
            names: vec![(60, "C".to_owned())],
            rhythm: None,
        };
        assert_eq!((hint.name_of(60), hint.name_of(61)), (Some("C"), None));
    }
}
