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

//! Help on a symbol of the notation: press one and hold, and a card says what it
//! is. Which symbol is where ([`Spots`]) and what the card says ([`explain`]) —
//! the app's `staff_hit_index.dart` and `notation_help_content.dart`, in English.

use cymbra_musicxml_core::ClefSign;

use crate::aid::Figure;
use crate::midi::note_name;

/// An accidental written on a note.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Accidental {
    Sharp,
    Flat,
    Natural,
    DoubleSharp,
    DoubleFlat,
}

impl Accidental {
    /// From MusicXML's `<accidental>`.
    pub fn of(token: &str) -> Option<Self> {
        Some(match token {
            "sharp" => Self::Sharp,
            "flat" => Self::Flat,
            "natural" => Self::Natural,
            "double-sharp" | "sharp-sharp" => Self::DoubleSharp,
            "flat-flat" => Self::DoubleFlat,
            _ => return None,
        })
    }
}

/// Something drawn that can be explained.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Symbol {
    Note {
        pitch: u8,
        figure: Option<Figure>,
        dots: u32,
        grace: bool,
    },
    Rest {
        figure: Option<Figure>,
    },
    Accidental(Accidental),
    Clef(ClefSign),
    /// In fifths: sharps above zero, flats below.
    KeySignature(i32),
    TimeSignature {
        beats: u32,
        beat_type: u32,
    },
    Dot,
    Flag,
    Beam,
    LedgerLine,
    BarLine,
    Tie,
}

/// A rectangle of the drawing, in its points.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Area {
    pub left: f64,
    pub top: f64,
    pub right: f64,
    pub bottom: f64,
}

impl Area {
    pub fn of(left: f64, top: f64, width: f64, height: f64) -> Self {
        Self {
            left,
            top,
            right: left + width,
            bottom: top + height,
        }
    }

    pub fn around(x: f64, y: f64, width: f64, height: f64) -> Self {
        Self::of(x - width / 2.0, y - height / 2.0, width, height)
    }

    /// The same rectangle, `factor` times as far from the origin and as large.
    pub fn scaled(self, factor: f64) -> Self {
        Self {
            left: self.left * factor,
            top: self.top * factor,
            right: self.right * factor,
            bottom: self.bottom * factor,
        }
    }

    fn is_empty(&self) -> bool {
        self.right <= self.left || self.bottom <= self.top
    }

    fn contains(&self, x: f64, y: f64) -> bool {
        (self.left..self.right).contains(&x) && (self.top..self.bottom).contains(&y)
    }

    fn centre(&self) -> (f64, f64) {
        (
            (self.left + self.right) / 2.0,
            (self.top + self.bottom) / 2.0,
        )
    }

    /// How far a point outside it is from its edge.
    fn distance(&self, x: f64, y: f64) -> f64 {
        let dx = (self.left - x).max(x - self.right).max(0.0);
        let dy = (self.top - y).max(y - self.bottom).max(0.0);
        dx.hypot(dy)
    }
}

/// How far from a symbol a finger may land and still mean it.
pub const TOLERANCE: f64 = 14.0;

/// Where every symbol on screen is.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Spots(Vec<(Area, Symbol)>);

impl Spots {
    pub fn add(&mut self, area: Area, symbol: Symbol) {
        if !area.is_empty() {
            self.0.push((area, symbol));
        }
    }

    pub fn len(&self) -> usize {
        self.0.len()
    }

    pub fn is_empty(&self) -> bool {
        self.0.is_empty()
    }

    pub fn iter(&self) -> impl Iterator<Item = &(Area, Symbol)> {
        self.0.iter()
    }

    /// The same spots on a drawing `factor` times as large.
    pub fn scaled(&self, factor: f64) -> Self {
        Self(
            self.0
                .iter()
                .map(|&(area, symbol)| (area.scaled(factor), symbol))
                .collect(),
        )
    }

    /// The symbol under a finger. Glyphs are small and close together and the
    /// reader is a beginner, so this forgives: among the symbols the point is
    /// in, the one whose centre is nearest; failing that, the nearest symbol
    /// within [`TOLERANCE`]; nothing only where the staff is really empty.
    pub fn at(&self, x: f64, y: f64) -> Option<Symbol> {
        let is_note = |symbol: &Symbol| matches!(symbol, Symbol::Note { .. });
        // To a hundredth of a point: two centres computed differently are the
        // same centre.
        let squared = |area: &Area| {
            let (cx, cy) = area.centre();
            (((cx - x).powi(2) + (cy - y).powi(2)) * 100.0).round()
        };
        let inside = self
            .0
            .iter()
            .filter(|(area, _)| area.contains(x, y))
            // A head on a ledger line shares its centre with the line: the note
            // is what was pressed, and the line is what sticks out beside it.
            .min_by(|(a, this), (b, that)| {
                squared(a)
                    .total_cmp(&squared(b))
                    .then(is_note(that).cmp(&is_note(this)))
            });
        if let Some(&(_, symbol)) = inside {
            return Some(symbol);
        }
        self.0
            .iter()
            .map(|(area, symbol)| (area.distance(x, y), symbol))
            .filter(|(distance, _)| *distance <= TOLERANCE)
            .min_by(|(a, _), (b, _)| a.total_cmp(b))
            .map(|(_, &symbol)| symbol)
    }
}

/// What a help card says.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Help {
    pub title: String,
    pub body: String,
}

fn card(title: &str, body: &str) -> Help {
    Help {
        title: title.to_owned(),
        body: body.to_owned(),
    }
}

/// How long a figure lasts, in quarter-note beats, for the values a beginner
/// meets; nothing for the others.
fn beats(figure: Option<Figure>, dots: u32) -> Option<&'static str> {
    let base = match figure? {
        Figure::Whole => 4.0,
        Figure::Half => 2.0,
        Figure::Quarter => 1.0,
        Figure::Eighth => 0.5,
        Figure::Sixteenth => 0.25,
        _ => return None,
    };
    let beats: f64 = if dots >= 1 { base * 1.5 } else { base };
    Some(match (beats * 4.0).round() as u32 {
        16 => "4 beats",
        12 => "3 beats",
        8 => "2 beats",
        6 => "1½ beats",
        4 => "1 beat",
        2 => "half a beat",
        1 => "a quarter beat",
        _ => return None,
    })
}

/// The major key of a signature in fifths.
pub fn key_tonic(fifths: i32) -> &'static str {
    const KEYS: [&str; 15] = [
        "C♭", "G♭", "D♭", "A♭", "E♭", "B♭", "F", "C", "G", "D", "A", "E", "B", "F♯", "C♯",
    ];
    KEYS[(fifths.clamp(-7, 7) + 7) as usize]
}

/// The card for a symbol.
pub fn explain(symbol: Symbol) -> Help {
    const NOTE: &str = "A note tells you which key to play and how long to hold it. Its place on the staff sets the pitch — higher on the staff sounds higher.";
    const REST: &str = "A silence. Don't play — wait it out, then carry on.";
    match symbol {
        Symbol::Note {
            pitch, grace: true, ..
        } => Help {
            title: format!("Grace note ({})", note_name(pitch)),
            body: "A small ornamental note played very quickly, just before the note it decorates. It takes no time of its own — brush it and land on the next note.".to_owned(),
        },
        Symbol::Note {
            pitch,
            figure,
            dots,
            grace: false,
        } => {
            let name = note_name(pitch);
            Help {
                body: match beats(figure, dots) {
                    Some(beats) => format!("{NOTE} Here {name}: {beats}."),
                    None => NOTE.to_owned(),
                },
                title: format!("Note ({name})"),
            }
        }
        Symbol::Rest { figure } => Help {
            title: match figure {
                Some(Figure::Whole) => "Whole rest",
                Some(Figure::Half) => "Half rest",
                Some(Figure::Quarter) => "Quarter rest",
                Some(Figure::Eighth) => "Eighth rest",
                Some(Figure::Sixteenth) => "Sixteenth rest",
                _ => "Rest",
            }
            .to_owned(),
            body: match beats(figure, 0) {
                Some(beats) => format!("{REST} It lasts {beats}."),
                None => REST.to_owned(),
            },
        },
        Symbol::Accidental(Accidental::Sharp) => card(
            "Sharp (♯)",
            "Raises the note by a semitone: play the very next key to the right, often a black key.",
        ),
        Symbol::Accidental(Accidental::Flat) => card(
            "Flat (♭)",
            "Lowers the note by a semitone: play the very next key to the left, often a black key.",
        ),
        Symbol::Accidental(Accidental::Natural) => card(
            "Natural (♮)",
            "Cancels a sharp or flat for this note: play the plain white key.",
        ),
        Symbol::Accidental(Accidental::DoubleSharp) => card(
            "Double sharp",
            "Raises the note by two semitones (a whole tone up).",
        ),
        Symbol::Accidental(Accidental::DoubleFlat) => card(
            "Double flat",
            "Lowers the note by two semitones (a whole tone down).",
        ),
        Symbol::Clef(ClefSign::F) => card(
            "Bass clef",
            "Sets the note names for lower notes, marking the F line. It usually carries the left hand.",
        ),
        Symbol::Clef(ClefSign::C) => card(
            "C clef",
            "Its centre points at middle C, setting the note names around it.",
        ),
        Symbol::Clef(_) => card(
            "Treble clef",
            "Sets the note names on this staff and curls around the G line. It usually carries the right hand.",
        ),
        Symbol::KeySignature(0) => card(
            "Key signature",
            "No sharps or flats — the key of C major / A minor.",
        ),
        Symbol::KeySignature(fifths) => Help {
            title: "Key signature".to_owned(),
            body: format!(
                "The sharps or flats here apply to every matching note through the piece, so they aren't written again. This one points to {}.",
                key_tonic(fifths)
            ),
        },
        Symbol::TimeSignature { beats, beat_type } => Help {
            title: "Time signature".to_owned(),
            body: format!(
                "The top number is how many beats are in a measure; the bottom number tells which note lasts one beat. Here {beats}/{beat_type}: {beats} beats per measure, and the bottom {beat_type} means the {}.",
                match beat_type {
                    1 => "whole note",
                    2 => "half note",
                    4 => "quarter note (♩)",
                    8 => "eighth note (♪)",
                    16 => "sixteenth note",
                    _ => "that note value",
                }
            ),
        },
        Symbol::Dot => card(
            "Dot",
            "A dot after a note (or rest) makes it half again as long.",
        ),
        Symbol::Flag => card(
            "Flag",
            "A tail on the stem that shortens the note: one flag is an eighth, two is a sixteenth.",
        ),
        Symbol::Beam => card(
            "Beam",
            "The bar joining short notes together in one beat group, instead of drawing a flag on each.",
        ),
        Symbol::LedgerLine => card(
            "Ledger line",
            "A short extra line for a note too high or too low to sit on the five staff lines.",
        ),
        Symbol::BarLine => card(
            "Bar line",
            "Divides the music into measures, each holding the same number of beats.",
        ),
        Symbol::Tie => card(
            "Tie",
            "Joins two notes of the same pitch into one: play once and hold through both.",
        ),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOTE: Symbol = Symbol::Note {
        pitch: 60,
        figure: Some(Figure::Quarter),
        dots: 0,
        grace: false,
    };

    #[test]
    fn a_press_finds_the_symbol_it_is_on_or_nearest_to() {
        let mut spots = Spots::default();
        spots.add(Area::of(0.0, 0.0, 100.0, 100.0), Symbol::BarLine);
        spots.add(Area::around(70.0, 70.0, 10.0, 10.0), NOTE);
        spots.add(Area::of(200.0, 0.0, 10.0, 10.0), Symbol::Dot);
        // Nothing to press: never kept.
        spots.add(Area::of(300.0, 0.0, 0.0, 10.0), Symbol::Tie);
        assert_eq!((spots.len(), spots.is_empty()), (3, false));

        // In two symbols at once: the one whose centre is nearer.
        assert_eq!(spots.at(68.0, 68.0), Some(NOTE));
        assert_eq!(spots.at(5.0, 5.0), Some(Symbol::BarLine));
        // Beside a symbol, within reach of a finger.
        assert_eq!(spots.at(220.0, 5.0), Some(Symbol::Dot));
        assert_eq!(spots.at(210.0, 20.0), Some(Symbol::Dot));
        // Too far from everything.
        assert_eq!(spots.at(250.0, 60.0), None);
        // On a drawing twice as large, everything is twice as far.
        assert_eq!(spots.scaled(2.0).at(405.0, 10.0), Some(Symbol::Dot));
        assert_eq!(spots.scaled(2.0).iter().count(), 3);
    }

    #[test]
    fn a_note_s_card_names_it_and_says_how_long_it_lasts() {
        let help = explain(NOTE);
        assert_eq!(help.title, "Note (C4)");
        assert!(help.body.ends_with("Here C4: 1 beat."), "{}", help.body);

        let dotted = explain(Symbol::Note {
            pitch: 61,
            figure: Some(Figure::Quarter),
            dots: 1,
            grace: false,
        });
        assert!(dotted.body.ends_with("Here C♯4: 1½ beats."));

        // No figure, or one too rare to count: the card stops at what a note is.
        for figure in [None, Some(Figure::ThirtySecond)] {
            let plain = explain(Symbol::Note {
                pitch: 60,
                figure,
                dots: 0,
                grace: false,
            });
            assert!(plain.body.ends_with("sounds higher."));
        }
        let grace = explain(Symbol::Note {
            pitch: 60,
            figure: Some(Figure::Eighth),
            dots: 0,
            grace: true,
        });
        assert_eq!(grace.title, "Grace note (C4)");
        assert!(!grace.body.contains("Here"));
    }

    #[test]
    fn every_symbol_has_a_card() {
        let accidentals = ["sharp", "flat", "natural", "double-sharp", "flat-flat"]
            .map(|token| Accidental::of(token).expect("a known accidental"));
        assert_eq!(Accidental::of("sharp-sharp"), Some(Accidental::DoubleSharp));
        assert_eq!(Accidental::of("quarter-flat"), None);
        let mut symbols = vec![
            Symbol::Rest { figure: None },
            Symbol::Clef(ClefSign::G),
            Symbol::Clef(ClefSign::F),
            Symbol::Clef(ClefSign::C),
            Symbol::KeySignature(0),
            Symbol::KeySignature(-3),
            Symbol::Dot,
            Symbol::Flag,
            Symbol::Beam,
            Symbol::LedgerLine,
            Symbol::BarLine,
            Symbol::Tie,
        ];
        symbols.extend(accidentals.map(Symbol::Accidental));
        symbols.extend([1, 2, 4, 8, 16, 32].map(|beat_type| Symbol::TimeSignature {
            beats: 3,
            beat_type,
        }));
        let mut titles = std::collections::HashSet::new();
        for symbol in symbols {
            let help = explain(symbol);
            assert!(!help.title.is_empty() && help.body.len() > 20, "{symbol:?}");
            titles.insert(help.title);
        }
        // Two key signatures and six time signatures share a title.
        assert_eq!(titles.len(), 17);

        assert!(explain(Symbol::KeySignature(-3)).body.ends_with("E♭."));
        assert!(explain(Symbol::KeySignature(0)).body.contains("C major"));
        assert!(
            explain(Symbol::TimeSignature {
                beats: 6,
                beat_type: 8
            })
            .body
            .contains("Here 6/8: 6 beats per measure, and the bottom 8 means the eighth note")
        );
    }

    #[test]
    fn rests_are_named_by_their_length() {
        let titles = [
            Figure::Whole,
            Figure::Half,
            Figure::Quarter,
            Figure::Eighth,
            Figure::Sixteenth,
        ]
        .map(|figure| {
            explain(Symbol::Rest {
                figure: Some(figure),
            })
        });
        assert_eq!(titles[0].title, "Whole rest");
        assert!(titles[0].body.ends_with("It lasts 4 beats."));
        assert!(titles[1].body.ends_with("It lasts 2 beats."));
        assert!(titles[3].body.ends_with("It lasts half a beat."));
        assert_eq!(titles[4].title, "Sixteenth rest");
        assert!(titles[4].body.ends_with("It lasts a quarter beat."));
        assert_eq!(key_tonic(2), "D");
        assert_eq!(key_tonic(-9), "C♭");
    }
}
