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

//! The game itself: which step is current, and what a struck key does to it.

use crate::Step;

/// What a struck key did.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Outcome {
    /// One of the expected notes, and others of the step are still missing.
    Partial,
    /// The last missing note of the step: the next step is now current.
    Advanced,
    /// The last missing note of the last step: the piece is finished.
    Finished,
    /// Not a note of the current step. Counted, nothing else changes.
    Wrong,
    /// A note of the step that was already struck, or any key once the piece is
    /// finished.
    Ignored,
}

/// A piece being played in wait mode.
///
/// It knows pitches only — not time, not the page — so it survives a window resize
/// untouched: the engraving is rebuilt, the game goes on.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WaitMode {
    expected: Vec<Vec<u8>>,
    current: usize,
    /// The notes of the current step struck since it became current.
    struck: Vec<u8>,
    wrong: u32,
}

impl WaitMode {
    pub fn new(steps: &[Step]) -> Self {
        Self {
            expected: steps.iter().map(|step| step.pitches.clone()).collect(),
            current: 0,
            struck: Vec::new(),
            wrong: 0,
        }
    }

    /// The step waited on, or `None` once the piece is finished.
    pub fn current(&self) -> Option<usize> {
        (self.current < self.expected.len()).then_some(self.current)
    }

    pub fn is_finished(&self) -> bool {
        self.current().is_none()
    }

    /// How many steps have been passed, and how many there are.
    pub fn progress(&self) -> (usize, usize) {
        (self.current, self.expected.len())
    }

    /// The notes of the current step not struck yet, ascending.
    pub fn missing(&self) -> Vec<u8> {
        self.expected
            .get(self.current)
            .map(|pitches| {
                pitches
                    .iter()
                    .copied()
                    .filter(|pitch| !self.struck.contains(pitch))
                    .collect()
            })
            .unwrap_or_default()
    }

    /// How many keys were struck that the current step did not ask for.
    pub fn wrong_notes(&self) -> u32 {
        self.wrong
    }

    /// A key went down.
    pub fn note_on(&mut self, pitch: u8) -> Outcome {
        let Some(expected) = self.expected.get(self.current) else {
            return Outcome::Ignored;
        };
        if !expected.contains(&pitch) {
            self.wrong += 1;
            return Outcome::Wrong;
        }
        if self.struck.contains(&pitch) {
            return Outcome::Ignored;
        }
        self.struck.push(pitch);
        if self.struck.len() < expected.len() {
            return Outcome::Partial;
        }
        self.struck.clear();
        self.current += 1;
        if self.is_finished() {
            Outcome::Finished
        } else {
            Outcome::Advanced
        }
    }

    /// Back to the first step, with a clean count.
    pub fn restart(&mut self) {
        self.current = 0;
        self.struck.clear();
        self.wrong = 0;
    }
}

#[cfg(test)]
mod tests {
    use music_ui_paint::samples;

    use super::*;
    use crate::Score;

    fn game() -> WaitMode {
        WaitMode::new(Score::parse(samples::ODE_TO_JOY).expect("parses").steps())
    }

    #[test]
    fn a_chord_is_passed_once_all_its_notes_are_struck_in_any_order() {
        let mut game = game();
        assert_eq!(game.current(), Some(0));
        assert_eq!(game.missing(), [48, 55, 64]);
        assert_eq!(game.note_on(64), Outcome::Partial);
        assert_eq!(game.note_on(48), Outcome::Partial);
        assert_eq!(game.missing(), [55]);
        assert_eq!(game.note_on(55), Outcome::Advanced);
        assert_eq!(game.current(), Some(1));
        assert_eq!(game.missing(), [64]);
    }

    #[test]
    fn a_wrong_key_is_counted_and_changes_nothing_else() {
        let mut game = game();
        assert_eq!(game.note_on(64), Outcome::Partial);
        assert_eq!(game.note_on(61), Outcome::Wrong);
        assert_eq!(game.note_on(61), Outcome::Wrong);
        assert_eq!(game.wrong_notes(), 2);
        assert_eq!(game.current(), Some(0));
        assert_eq!(game.missing(), [48, 55]);
    }

    #[test]
    fn striking_an_expected_key_twice_does_not_count_twice() {
        let mut game = game();
        assert_eq!(game.note_on(64), Outcome::Partial);
        assert_eq!(game.note_on(64), Outcome::Ignored);
        assert_eq!(game.wrong_notes(), 0);
        assert_eq!(game.missing(), [48, 55]);
    }

    /// The same pitch in two consecutive steps must be struck again: the second E
    /// of the tune is not given away by the first.
    #[test]
    fn a_repeated_note_must_be_struck_again() {
        let mut game = game();
        for pitch in [48, 55, 64] {
            game.note_on(pitch);
        }
        assert_eq!(game.current(), Some(1));
        assert_eq!(game.missing(), [64]);
        assert_eq!(game.note_on(64), Outcome::Advanced);
        assert_eq!(game.current(), Some(2));
    }

    #[test]
    fn playing_every_step_finishes_the_piece_and_restart_begins_again() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("parses");
        let mut game = WaitMode::new(score.steps());
        let total = score.steps().len();
        let mut last = Outcome::Ignored;
        for step in score.steps() {
            for &pitch in &step.pitches {
                last = game.note_on(pitch);
            }
        }
        assert_eq!(last, Outcome::Finished);
        assert!(game.is_finished());
        assert_eq!(game.current(), None);
        assert_eq!(game.progress(), (total, total));
        assert!(game.missing().is_empty());
        assert_eq!(game.note_on(60), Outcome::Ignored);
        assert_eq!(game.wrong_notes(), 0);

        game.restart();
        assert_eq!(game.progress(), (0, total));
        assert_eq!(game.current(), Some(0));
    }

    #[test]
    fn a_score_with_no_step_is_finished_from_the_start() {
        let mut game = WaitMode::new(&[]);
        assert!(game.is_finished());
        assert_eq!(game.note_on(60), Outcome::Ignored);
    }
}
