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

//! The scores bundled with the app, as its library lists them
//! (`apps/music/lib/state/score_catalog.dart`), and what each card's cover is
//! drawn from.

use music_ui_paint::samples;

use crate::theme;

/// Practice difficulty of a bundled score.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Level {
    Beginner,
    Intermediate,
    Advanced,
}

impl Level {
    pub const ALL: [Self; 3] = [Self::Beginner, Self::Intermediate, Self::Advanced];

    pub fn label(self) -> &'static str {
        match self {
            Self::Beginner => "Beginner",
            Self::Intermediate => "Intermediate",
            Self::Advanced => "Advanced",
        }
    }

    /// The badge's colour.
    pub(crate) fn color(self) -> u32 {
        match self {
            Self::Beginner => theme::TERTIARY,
            Self::Intermediate => theme::SECONDARY,
            Self::Advanced => theme::ERROR,
        }
    }

    /// How busy the cover is: 0, 1 or 2.
    pub(crate) fn intensity(self) -> u8 {
        match self {
            Self::Beginner => 0,
            Self::Intermediate => 1,
            Self::Advanced => 2,
        }
    }
}

/// The instrument family the library is browsed by.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Instrument {
    #[default]
    Keyboard,
    Percussion,
}

impl Instrument {
    pub fn label(self) -> &'static str {
        match self {
            Self::Keyboard => "Piano",
            Self::Percussion => "Drums",
        }
    }
}

/// What a cover is drawn from. The app seeds a random generator with the hash of
/// "title|composer" — a hash of the Dart VM's, so the draws are recorded here
/// rather than recomputed: each card looks as it does in the app.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Cover {
    /// The gradient, top-left to bottom-right.
    pub dark: u32,
    pub accent: u32,
    /// Four soft discs: x, y, radius and opacity draws.
    pub blobs: [[f32; 4]; 4],
    /// The wave's height and phase draws.
    pub wave: [f32; 2],
    /// One small note per entry: x jitter, y, size and opacity draws.
    pub notes: &'static [[f32; 4]],
}

/// One bundled score.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Entry {
    pub id: &'static str,
    pub title: &'static str,
    pub composer: &'static str,
    pub level: Level,
    pub instrument: Instrument,
    pub musicxml: &'static [u8],
    pub cover: Cover,
}

/// The entry of that id.
pub fn entry(id: &str) -> Option<&'static Entry> {
    BUNDLED.iter().find(|entry| entry.id == id)
}

use Instrument::{Keyboard, Percussion};
use Level::{Advanced, Beginner, Intermediate};

/// The library, in the app's order.
#[rustfmt::skip]
pub static BUNDLED: [Entry; 9] = [
    Entry {
        id: "ode-to-joy", title: "Ode to Joy (theme)", composer: "Ludwig van Beethoven",
        level: Beginner, instrument: Keyboard, musicxml: samples::ODE_TO_JOY,
        cover: Cover {
            dark: 0x123A2C, accent: 0x4EDEA3,
            blobs: [[0.5797, 0.1085, 0.6671, 0.1687], [0.6569, 0.3625, 0.1667, 0.1812],
                    [0.6175, 0.8166, 0.6334, 0.7390], [0.6828, 0.2782, 0.8472, 0.6700]],
            wave: [0.4262, 0.9786],
            notes: &[[0.4700, 0.2677, 0.9475, 0.2981]],
        },
    },
    Entry {
        id: "twinkle", title: "Twinkle, Twinkle, Little Star", composer: "Traditional",
        level: Beginner, instrument: Keyboard, musicxml: samples::TWINKLE,
        cover: Cover {
            dark: 0x241645, accent: 0x48E1BE,
            blobs: [[0.1880, 0.3856, 0.6085, 0.5849], [0.2919, 0.8472, 0.7306, 0.8719],
                    [0.8700, 0.3622, 0.7383, 0.0176], [0.3551, 0.7905, 0.8294, 0.8366]],
            wave: [0.7308, 0.1391],
            notes: &[[0.6160, 0.5578, 0.6702, 0.8340]],
        },
    },
    Entry {
        id: "minuet-in-g", title: "Minuet in G (BWV Anh. 114)", composer: "Christian Petzold",
        level: Intermediate, instrument: Keyboard, musicxml: samples::MINUET_IN_G,
        cover: Cover {
            dark: 0x3B1E6E, accent: 0x6875E2,
            blobs: [[0.9577, 0.4024, 0.8256, 0.7391], [0.9158, 0.9810, 0.8298, 0.0382],
                    [0.4136, 0.5699, 0.4572, 0.1403], [0.9217, 0.5273, 0.3907, 0.8357]],
            wave: [0.1563, 0.6393],
            notes: &[[0.9395, 0.7778, 0.0314, 0.8005], [0.2856, 0.4882, 0.0916, 0.3959]],
        },
    },
    Entry {
        id: "arabesque-l-66-no-1-in-e-major", title: "Arabesque, L. 66 No. 1 in E Major",
        composer: "Claude Debussy",
        level: Intermediate, instrument: Keyboard, musicxml: samples::ARABESQUE,
        cover: Cover {
            dark: 0x3A1220, accent: 0xBE958D,
            blobs: [[0.5111, 0.2026, 0.0166, 0.3428], [0.0722, 0.8726, 0.3764, 0.2934],
                    [0.9443, 0.8664, 0.8000, 0.5980], [0.6489, 0.3589, 0.9636, 0.5544]],
            wave: [0.5055, 0.0527],
            notes: &[[0.2023, 0.3477, 0.8296, 0.1730], [0.9998, 0.9530, 0.0954, 0.3237]],
        },
    },
    Entry {
        id: "prelude-e-minor", title: "Prelude in E minor, Op. 28 No. 4",
        composer: "Frédéric Chopin",
        level: Advanced, instrument: Keyboard, musicxml: samples::PRELUDE_E_MINOR,
        cover: Cover {
            dark: 0x123A2C, accent: 0x8CCFA6,
            blobs: [[0.8981, 0.1881, 0.8822, 0.1826], [0.7479, 0.9154, 0.4959, 0.6662],
                    [0.6988, 0.2351, 0.1621, 0.9451], [0.1447, 0.3481, 0.2476, 0.4953]],
            wave: [0.3219, 0.2589],
            notes: &[[0.8808, 0.3106, 0.7665, 0.4268], [0.9025, 0.7193, 0.8203, 0.9145],
                     [0.4812, 0.4607, 0.9003, 0.5914]],
        },
    },
    Entry {
        id: "premiers-pas-batterie", title: "Premiers pas", composer: "Cymbra",
        level: Beginner, instrument: Percussion, musicxml: samples::PREMIERS_PAS,
        cover: Cover {
            dark: 0x123A2C, accent: 0x4EDEA3,
            blobs: [[0.3181, 0.8318, 0.7779, 0.8019], [0.2020, 0.9184, 0.1474, 0.5365],
                    [0.8585, 0.0538, 0.6451, 0.5865], [0.6063, 0.2416, 0.2964, 0.6609]],
            wave: [0.7241, 0.9576],
            notes: &[[0.0150, 0.5093, 0.0591, 0.5393]],
        },
    },
    Entry {
        id: "rock-basique", title: "Rock basique", composer: "Cymbra",
        level: Beginner, instrument: Percussion, musicxml: samples::ROCK_BASIQUE,
        cover: Cover {
            dark: 0x123A2C, accent: 0x4EDEA3,
            blobs: [[0.2654, 0.5009, 0.7252, 0.7787], [0.4504, 0.8931, 0.4357, 0.6939],
                    [0.2812, 0.5192, 0.4980, 0.6580], [0.3543, 0.3709, 0.0893, 0.5768]],
            wave: [0.3685, 0.1600],
            notes: &[[0.4867, 0.8737, 0.4451, 0.4071]],
        },
    },
    Entry {
        id: "groove-ouvert", title: "Groove ouvert", composer: "Cymbra",
        level: Intermediate, instrument: Percussion, musicxml: samples::GROOVE_OUVERT,
        cover: Cover {
            dark: 0x4A1D3F, accent: 0xA984AB,
            blobs: [[0.3409, 0.6652, 0.7790, 0.0417], [0.5141, 0.4011, 0.5323, 0.0476],
                    [0.7359, 0.5336, 0.5149, 0.8352], [0.5279, 0.1378, 0.3705, 0.6247]],
            wave: [0.4655, 0.4906],
            notes: &[[0.4322, 0.1825, 0.4595, 0.7142], [0.3153, 0.8951, 0.9375, 0.7019]],
        },
    },
    Entry {
        id: "autour-des-futs", title: "Autour des fûts", composer: "Cymbra",
        level: Advanced, instrument: Percussion, musicxml: samples::AUTOUR_DES_FUTS,
        cover: Cover {
            dark: 0x0B3D4A, accent: 0x5BC0B0,
            blobs: [[0.4516, 0.4071, 0.3478, 0.9669], [0.8628, 0.5526, 0.3896, 0.1582],
                    [0.7062, 0.7167, 0.2893, 0.3376], [0.7986, 0.4116, 0.8304, 0.3963]],
            wave: [0.7339, 0.0799],
            notes: &[[0.9875, 0.5883, 0.2481, 0.0814], [0.0527, 0.9253, 0.6043, 0.8803],
                     [0.1993, 0.9901, 0.7050, 0.4767]],
        },
    },
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_library_lists_five_piano_and_four_drum_scores_under_unique_ids() {
        let count = |instrument| {
            BUNDLED
                .iter()
                .filter(|entry| entry.instrument == instrument)
                .count()
        };
        assert_eq!(count(Keyboard), 5);
        assert_eq!(count(Percussion), 4);
        for entry in &BUNDLED {
            assert_eq!(super::entry(entry.id), Some(entry));
            assert!(!entry.musicxml.is_empty(), "{} has its score", entry.id);
            // One small note on a beginner's cover, two and three above.
            assert_eq!(
                entry.cover.notes.len(),
                usize::from(entry.level.intensity()) + 1
            );
        }
    }
}
