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

//! What the player is set to: the app's play settings
//! (`apps/music/lib/state/player_preferences.dart`), less the choice of a piano
//! sound and of an audio output. They are the app's for as long as it runs — nothing is saved.

use music_ui_play::{Aid, Hands, KeyboardSize};

use crate::Inks;
use crate::theme;

/// What the player's main area shows.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Mode {
    /// Notes falling onto an on-screen keyboard: the app's default.
    #[default]
    Cascade,
    /// One staff the music scrolls along, from right to left.
    Staff,
    /// The engraved page, scrolling down. Not on a phone: a page needs room.
    Partition,
}

/// Under this the shortest side of the window is a phone's: the app's rule.
pub const PHONE_BELOW: f32 = 600.0;

impl Mode {
    pub const ALL: [Self; 3] = [Self::Cascade, Self::Staff, Self::Partition];

    pub fn label(self) -> &'static str {
        match self {
            Self::Cascade => "Cascade",
            Self::Staff => "Staff",
            Self::Partition => "Partition",
        }
    }

    /// Whether the view can be chosen on a window of that kind.
    pub fn offered(self, phone: bool) -> bool {
        self != Self::Partition || !phone
    }

    /// The view actually shown: the page falls back to the staff on a phone, as
    /// in the app, and comes back when the window is large again.
    pub fn shown(self, phone: bool) -> Self {
        if self.offered(phone) {
            self
        } else {
            Self::Staff
        }
    }

    /// Whether the view is written music: what a long press explains, and what
    /// the score's size and theme apply to.
    pub fn is_notation(self) -> bool {
        self != Self::Cascade
    }
}

/// How large the notation is drawn.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum ScoreSize {
    Small,
    #[default]
    Medium,
    Large,
}

impl ScoreSize {
    pub const ALL: [Self; 3] = [Self::Small, Self::Medium, Self::Large];

    pub fn label(self) -> &'static str {
        match self {
            Self::Small => "Small",
            Self::Medium => "Medium",
            Self::Large => "Large",
        }
    }

    pub fn factor(self) -> f32 {
        match self {
            Self::Small => 0.85,
            Self::Medium => 1.0,
            Self::Large => 1.2,
        }
    }
}

/// The colours the notation is drawn in.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum NotationTheme {
    #[default]
    Dark,
    Paper,
}

impl NotationTheme {
    pub const ALL: [Self; 2] = [Self::Dark, Self::Paper];

    pub fn label(self) -> &'static str {
        match self {
            Self::Dark => "Dark",
            Self::Paper => "Paper",
        }
    }

    /// The page's colour.
    pub(crate) fn page(self) -> u32 {
        match self {
            Self::Dark => theme::SURFACE_LOW,
            Self::Paper => 0xF7F4EC,
        }
    }

    /// The inks of the page: the notes, the staff lines, the cursor.
    pub(crate) fn inks(self) -> Inks {
        match self {
            Self::Dark => Inks {
                ink: theme::ON_SURFACE,
                muted: theme::ON_SURFACE_VARIANT,
                accent: theme::SECONDARY,
            },
            Self::Paper => Inks {
                ink: 0x1A1A1A,
                muted: 0x3A3A3A,
                accent: 0x0B8577,
            },
        }
    }

    /// The colours of the right hand's and the left hand's notes to play.
    pub(crate) fn hands(self) -> (u32, u32) {
        match self {
            Self::Dark => (theme::HAND_RIGHT, theme::HAND_LEFT),
            Self::Paper => (0x1D5FD6, 0xA85E00),
        }
    }

    /// The colour of a note whose key is down when it should be.
    pub(crate) fn correct(self) -> u32 {
        match self {
            Self::Dark => theme::TERTIARY,
            Self::Paper => 0x0E7D52,
        }
    }

    /// What a colour is mixed with to stand out: lighter on a dark page,
    /// darker on paper.
    pub(crate) fn emphasis(self) -> u32 {
        match self {
            Self::Dark => theme::WHITE,
            Self::Paper => 0x000000,
        }
    }
}

/// Every setting of the player.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Settings {
    pub hands: Hands,
    /// The playhead's rate: 1 is the score's tempo.
    pub speed: f64,
    /// A click on every beat.
    pub metronome: bool,
    /// The app does not play the notes it asks for (the top bar's speaker).
    pub score_muted: bool,
    /// The keyboard is a piano with its own sound: the app does not double the
    /// notes played on it.
    pub instrument_sounds_itself: bool,
    /// What the score says about the notes it is waiting for.
    pub aid: Aid,
    pub keyboard: KeyboardSize,
    /// Whether the Staff view has the keyboard under it (the cascade always
    /// has, the page never).
    pub keyboard_visible: bool,
    pub score_size: ScoreSize,
    pub theme: NotationTheme,
    pub mode: Mode,
    /// Stop at each note until it is played.
    pub wait: bool,
    /// The tip about pressing and holding a symbol was read: it is shown once.
    pub help_tip_read: bool,
}

impl Default for Settings {
    /// The app's defaults, but for the hand: the right one, as asked for this
    /// prototype (the app remembers the last choice, and starts on both).
    fn default() -> Self {
        Self {
            hands: Hands::Right,
            speed: 1.0,
            metronome: false,
            score_muted: false,
            instrument_sounds_itself: false,
            aid: Aid::Name,
            keyboard: KeyboardSize::Auto,
            keyboard_visible: true,
            score_size: ScoreSize::Medium,
            theme: NotationTheme::Dark,
            mode: Mode::Cascade,
            wait: true,
            help_tip_read: false,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_page_is_not_offered_on_a_phone_and_falls_back_to_the_staff() {
        assert_eq!(Mode::ALL.map(|mode| mode.offered(false)), [true; 3]);
        assert_eq!(
            Mode::ALL.map(|mode| mode.offered(true)),
            [true, true, false]
        );
        assert_eq!(Mode::Partition.shown(true), Mode::Staff);
        assert_eq!(Mode::Partition.shown(false), Mode::Partition);
        assert_eq!(Mode::Cascade.shown(true), Mode::Cascade);
        assert_eq!(Mode::ALL.map(Mode::is_notation), [false, true, true]);
        let labels: std::collections::HashSet<_> = Mode::ALL.map(Mode::label).into();
        assert_eq!(labels.len(), 3);
    }

    #[test]
    fn each_theme_has_its_own_colours() {
        for theme in NotationTheme::ALL {
            let (right, left) = theme.hands();
            assert_ne!(right, left);
            assert_ne!(theme.correct(), theme.inks().ink);
            assert_ne!(theme.emphasis(), theme.page());
        }
        assert_eq!(Settings::default().aid, Aid::Name);
        assert!(Settings::default().keyboard_visible);
    }
}
