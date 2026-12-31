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

//! What a catalogue sound is (change: add-music-sound-models).
//!
//! The app owns the pictures and the translated names; the server only says which one a
//! sound takes. The keys are those of `SoundModel` in the app
//! (`apps/music/lib/painters/sound_picture_painter.dart`): a key it does not know shows
//! the default picture, so a new one may be added here before the app is updated.

use cymbra_platform::error::{AppError, Result};

const KEYBOARD: [&str; 13] = [
    "upright",
    "felt",
    "grand",
    "honky_tonk",
    "harpsichord",
    "clavinet",
    "electric",
    "soft_electric",
    "eighties_electric",
    "organ",
    "drawbar_organ",
    "percussive_organ",
    "rock_organ",
];

const PERCUSSION: [&str; 9] = [
    "standard",
    "studio",
    "jazz",
    "brushes",
    "rock",
    "power",
    "electronic",
    "synthesizer",
    "drum_machine",
];

/// The model to store for a sound of `instrument` when `key` was asked for: `None` when
/// it is blank, which removes the model. A key that is unknown, or that belongs to the
/// other instrument, is an `InvalidArgument`.
pub fn decide<'a>(instrument: &str, key: &'a str) -> Result<Option<&'a str>> {
    let key = key.trim();
    if key.is_empty() {
        return Ok(None);
    }
    let known: &[&str] = if instrument == "percussion" {
        &PERCUSSION
    } else {
        &KEYBOARD
    };
    if !known.contains(&key) {
        return Err(AppError::InvalidArgument(format!(
            "unknown model for a {instrument} sound"
        )));
    }
    Ok(Some(key))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_model_belongs_to_its_instrument() {
        assert_eq!(
            decide("keyboard", "harpsichord").unwrap(),
            Some("harpsichord")
        );
        assert_eq!(decide("percussion", " jazz ").unwrap(), Some("jazz"));
        for (instrument, key) in [("keyboard", "jazz"), ("percussion", "grand")] {
            assert!(matches!(
                decide(instrument, key),
                Err(AppError::InvalidArgument(_))
            ));
        }
    }

    #[test]
    fn an_unknown_model_is_refused_and_a_blank_one_removes_it() {
        // The pictures of the sounds a player adds are the app's own business.
        for key in ["theremin", "home", "own_kit"] {
            assert!(decide("keyboard", key).is_err());
        }
        assert_eq!(decide("keyboard", "  ").unwrap(), None);
    }

    /// The migration names the sounds already online: each value must be a known one.
    #[test]
    fn the_migration_only_uses_known_models() {
        let sql = include_str!("../migrations/0045_soundfont_model.sql");
        let keys: Vec<&str> = sql
            .lines()
            .filter_map(|l| l.trim().strip_prefix("('")?.split('\'').nth(2))
            .collect();
        assert_eq!(keys.len(), 20);
        for key in keys {
            assert!(
                KEYBOARD.contains(&key) || PERCUSSION.contains(&key),
                "{key}"
            );
        }
    }
}
