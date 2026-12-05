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

//! The on-screen piano: which keys it shows and where each one is, as the app
//! lays it out (`apps/music/lib/painters/keyboard_range.dart`, `piano_layout.dart`).
//! The falling notes of the cascade use the same lanes.

use crate::TimedKey;

/// How many keys the keyboard shows.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum KeyboardSize {
    /// What the piece needs.
    #[default]
    Auto,
    Keys25,
    Keys49,
    Keys61,
    Keys88,
}

impl KeyboardSize {
    pub const ALL: [Self; 5] = [
        Self::Auto,
        Self::Keys25,
        Self::Keys49,
        Self::Keys61,
        Self::Keys88,
    ];

    pub fn label(self) -> &'static str {
        match self {
            Self::Auto => "Auto",
            Self::Keys25 => "25",
            Self::Keys49 => "49",
            Self::Keys61 => "61",
            Self::Keys88 => "88",
        }
    }

    /// The lowest and highest key of a keyboard of that size.
    fn preset(self) -> Option<(u8, u8)> {
        match self {
            Self::Auto => None,
            Self::Keys25 => Some((48, 72)),
            Self::Keys49 => Some((36, 84)),
            Self::Keys61 => Some((36, 96)),
            Self::Keys88 => Some((21, 108)),
        }
    }

    /// The keys to show for `notes`: the piece's own range, out to the next C on
    /// each side and two octaves at least — widened to the size chosen, never
    /// narrowed, so that no note of the piece falls off the keyboard.
    pub fn range(self, notes: &[TimedKey]) -> (u8, u8) {
        let fitted = fitted(notes);
        match self.preset() {
            None => fitted,
            Some((low, high)) => (low.min(fitted.0), high.max(fitted.1)),
        }
    }
}

/// Middle C to the C two octaves above: what a keyboard shows with nothing to fit.
const DEFAULT_RANGE: (u8, u8) = (60, 84);
const TWO_OCTAVES: u8 = 24;
/// The highest C a MIDI keyboard has.
const TOP_C: u8 = 120;

fn fitted(notes: &[TimedKey]) -> (u8, u8) {
    let Some(lowest) = notes.iter().map(|note| note.pitch).min() else {
        return DEFAULT_RANGE;
    };
    let highest = notes.iter().map(|note| note.pitch).max().unwrap_or(lowest);
    let mut low = lowest - lowest % 12;
    let mut high = (highest.div_ceil(12) * 12).min(TOP_C);
    while high - low < TWO_OCTAVES {
        if high < TOP_C {
            high += 12;
        } else {
            low -= 12;
        }
    }
    (low, high)
}

/// Whether a key is one of the five black ones of its octave.
pub fn is_black(pitch: u8) -> bool {
    matches!(pitch % 12, 1 | 3 | 6 | 8 | 10)
}

/// A black key is this much of a white one, in width and in height.
pub const BLACK_KEY: f64 = 0.62;

/// Where a key is across the keyboard.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct KeySpan {
    pub x: f64,
    pub width: f64,
    pub black: bool,
}

impl KeySpan {
    pub fn center(self) -> f64 {
        self.x + self.width / 2.0
    }
}

/// A keyboard laid out over a width.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Piano {
    low: u8,
    high: u8,
    white_width: f64,
}

impl Piano {
    /// The keys from `low` to `high`, both included, across `width`. A black key
    /// at either end is given the white key beside it.
    pub fn new((low, high): (u8, u8), width: f64) -> Self {
        let low = if is_black(low) { low - 1 } else { low };
        let high = if is_black(high) { high + 1 } else { high };
        let whites = (low..=high).filter(|&pitch| !is_black(pitch)).count();
        Self {
            low,
            high,
            white_width: width / whites.max(1) as f64,
        }
    }

    pub fn range(&self) -> (u8, u8) {
        (self.low, self.high)
    }

    pub fn white_width(&self) -> f64 {
        self.white_width
    }

    /// Where `pitch` is, if the keyboard has it.
    pub fn key(&self, pitch: u8) -> Option<KeySpan> {
        if pitch < self.low || pitch > self.high {
            return None;
        }
        let whites_below = (self.low..pitch).filter(|&below| !is_black(below)).count() as f64;
        Some(if is_black(pitch) {
            let width = self.white_width * BLACK_KEY;
            KeySpan {
                // Astride the line between its two white neighbours.
                x: whites_below * self.white_width - width / 2.0,
                width,
                black: true,
            }
        } else {
            KeySpan {
                x: whites_below * self.white_width,
                width: self.white_width,
                black: false,
            }
        })
    }

    /// Every key, the white ones first: the order to paint them in.
    pub fn keys(&self) -> impl Iterator<Item = (u8, KeySpan)> + '_ {
        let of = move |black: bool| {
            (self.low..=self.high)
                .filter(move |&pitch| is_black(pitch) == black)
                .filter_map(move |pitch| Some((pitch, self.key(pitch)?)))
        };
        of(false).chain(of(true))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Hand;

    fn notes(pitches: &[u8]) -> Vec<TimedKey> {
        pitches
            .iter()
            .map(|&pitch| TimedKey {
                pitch,
                onset_ms: 0.0,
                duration_ms: 500.0,
                hand: Hand::Right,
            })
            .collect()
    }

    #[test]
    fn the_fitted_range_runs_from_c_to_c_over_two_octaves_at_least() {
        assert_eq!(KeyboardSize::Auto.range(&[]), (60, 84));
        // E4 to G4: one octave would do, two are shown.
        assert_eq!(KeyboardSize::Auto.range(&notes(&[64, 67])), (60, 84));
        // C3 to G5: out to the C above.
        assert_eq!(KeyboardSize::Auto.range(&notes(&[48, 79])), (48, 84));
        // A top note that is a C is the last key.
        assert_eq!(KeyboardSize::Auto.range(&notes(&[36, 84])), (36, 84));
        // At the very top the range grows downwards.
        assert_eq!(KeyboardSize::Auto.range(&notes(&[119])), (96, 120));
    }

    #[test]
    fn a_chosen_size_widens_and_never_clips() {
        let piece = notes(&[40, 67]);
        assert_eq!(KeyboardSize::Keys88.range(&piece), (21, 108));
        // 25 keys start at C3; the piece goes below: its notes stay on.
        assert_eq!(KeyboardSize::Keys25.range(&piece), (36, 72));
        assert_eq!(KeyboardSize::Keys49.range(&piece), (36, 84));
    }

    #[test]
    fn white_keys_share_the_width_and_black_keys_sit_astride_them() {
        // Two octaves and the C on top: 15 white keys.
        let piano = Piano::new((60, 84), 1500.0);
        assert_eq!(piano.white_width(), 100.0);
        let c = piano.key(60).expect("middle C");
        assert_eq!((c.x, c.width, c.black), (0.0, 100.0, false));
        let d = piano.key(62).expect("D");
        assert_eq!(d.x, 100.0);
        let c_sharp = piano.key(61).expect("C sharp");
        assert!(c_sharp.black);
        assert_eq!(c_sharp.width, 62.0);
        assert_eq!(c_sharp.center(), 100.0);
        let top = piano.key(84).expect("the top C");
        assert_eq!(top.x + top.width, 1500.0);
        assert_eq!(piano.key(59), None);
        assert_eq!(piano.key(85), None);

        let keys: Vec<u8> = piano.keys().map(|(pitch, _)| pitch).collect();
        assert_eq!(keys.len(), 25);
        assert_eq!(&keys[..3], &[60, 62, 64], "white keys first");
        assert_eq!(keys[15], 61, "then the black ones");
    }

    #[test]
    fn an_88_key_piano_starts_on_a_and_has_52_white_keys() {
        let piano = Piano::new((21, 108), 520.0);
        assert_eq!(piano.white_width(), 10.0);
        assert_eq!(piano.key(21).map(|key| key.x), Some(0.0));
    }
}
