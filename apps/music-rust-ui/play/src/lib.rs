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

//! Playing a score at the piano, with no GUI framework and no MIDI library in sight.
//!
//! ```text
//! score bytes ─▶ Score        the steps to play: one per onset, with its pitches
//!                  │
//!                  ├─▶ Engraving   the paint list at a width + where each step is
//!                  │
//!                  └─▶ WaitMode    the game: a struck key is right, wrong or enough
//! ```
//!
//! The rule of the game is the app's Wait Mode, reduced to its core: the score
//! waits. A step is passed once every one of its pitches has been struck since it
//! became current — in any order, with no time limit. A wrong key is counted and
//! changes nothing else.
//!
//! As in `paint`, a shell gets numbers and operations, never musical decisions: the
//! cursor's place and the heads to light up are computed here.

pub mod keys;
pub mod midi;
pub mod session;
mod wait;

use cymbra_musicxml_core::{ScoreDocument, decode_and_parse, layout_systems, schedule};
use music_ui_paint::{PaintError, PaintOp, Painted, STAFF_SPACE, build};

pub use keys::{KeySpan, KeyboardSize, Piano, is_black};
pub use midi::{KeyEvent, note_name};
pub use session::{Hand, Passed, Session, Struck, Tally, TimedKey, Timeline};
pub use wait::{Outcome, WaitMode};

/// One thing to play: every note that starts at the same instant.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Step {
    /// When it starts if the score is played at its own tempo.
    pub onset_ms: u32,
    /// The MIDI note numbers to strike, ascending, each once.
    pub pitches: Vec<u8>,
    /// The written notes it is made of.
    notes: Vec<StepNote>,
}

/// One written note of a step.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
struct StepNote {
    /// Its address in the document: `measures[measure].notes[note]`.
    measure: u32,
    note: u32,
    pitch: u8,
}

/// Which hand's notes the score waits for. The other hand's notes stay on the
/// page, in black, and are never asked for.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Hands {
    #[default]
    Both,
    /// The upper staff of a grand staff — and everything on a single-staff score.
    Right,
    /// The lower staff.
    Left,
}

impl Hands {
    /// Whether a note written on `staff` (1 is the upper one) is this hand's.
    fn plays(self, staff: u32) -> bool {
        match self {
            Self::Both => true,
            Self::Right => staff <= 1,
            Self::Left => staff >= 2,
        }
    }

    /// Whether `hand`'s notes are this choice's.
    pub fn takes(self, hand: Hand) -> bool {
        match self {
            Self::Both => true,
            Self::Right => hand == Hand::Right,
            Self::Left => hand == Hand::Left,
        }
    }

    /// The next choice, for a button that cycles through them.
    pub fn next(self) -> Self {
        match self {
            Self::Right => Self::Left,
            Self::Left => Self::Both,
            Self::Both => Self::Right,
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::Both => "Both hands",
            Self::Right => "Right hand",
            Self::Left => "Left hand",
        }
    }
}

/// A parsed score and the steps to play it.
#[derive(Debug, Clone)]
pub struct Score {
    document: ScoreDocument,
    hands: Hands,
    steps: Vec<Step>,
    timeline: Timeline,
    bpm: u16,
}

impl Score {
    /// Parse `bytes` and derive the steps for both hands. Timing comes from the
    /// shared engine's playback schedule, so repeats are unrolled and grace notes
    /// come just before their principal, exactly as the app plays them.
    pub fn parse(bytes: &[u8]) -> Result<Self, PaintError> {
        let document = decode_and_parse(bytes).map_err(PaintError::Rejected)?;
        if music_ui_paint::is_percussion(&document) {
            return Err(PaintError::Percussion);
        }
        Ok(Self::of(document, Hands::Both))
    }

    /// The same score, waiting for `hands` only: a step is then what that hand
    /// strikes at one instant, and an instant where it strikes nothing is no step.
    pub fn for_hands(&self, hands: Hands) -> Self {
        Self::of(self.document.clone(), hands)
    }

    pub fn hands(&self) -> Hands {
        self.hands
    }

    fn of(document: ScoreDocument, hands: Hands) -> Self {
        let schedule = schedule(&document);
        let mut steps: Vec<Step> = Vec::new();
        let mut timeline = Timeline {
            notes: Vec::new(),
            measure_start_ms: schedule
                .measure_start_ms
                .iter()
                .map(|&ms| f64::from(ms))
                .collect(),
            end_ms: f64::from(schedule.song_end_ms),
        };
        for timed in &schedule.notes {
            let Ok(pitch) = u8::try_from(timed.midi) else {
                continue;
            };
            let hand = if timed.staff <= 1 {
                Hand::Right
            } else {
                Hand::Left
            };
            let (onset, duration) = (f64::from(timed.onset_ms), f64::from(timed.duration_ms));
            let tied = document
                .measures
                .get(timed.measure_index as usize)
                .and_then(|measure| measure.notes.get(timed.note_index as usize))
                .is_some_and(|note| note.tie_stop);
            // In time, a tie's continuation lengthens the note it continues.
            let continued = tied
                .then(|| {
                    timeline.notes.iter_mut().rev().find(|note| {
                        note.pitch == pitch
                            && note.hand == hand
                            && (note.onset_ms + note.duration_ms - onset).abs() <= 2.0
                    })
                })
                .flatten();
            match continued {
                Some(note) => note.duration_ms = onset + duration - note.onset_ms,
                None => timeline.notes.push(TimedKey {
                    pitch,
                    onset_ms: onset,
                    duration_ms: duration,
                    hand,
                }),
            }
            if !hands.plays(timed.staff) {
                continue;
            }
            // The continuation of a tie is the same key still held down: asking for
            // it again would demand a re-attack the score does not write.
            let continues_a_tie = document
                .measures
                .get(timed.measure_index as usize)
                .and_then(|measure| measure.notes.get(timed.note_index as usize))
                .is_some_and(|note| note.tie_stop);
            if continues_a_tie {
                continue;
            }
            let address = StepNote {
                measure: timed.measure_index,
                note: timed.note_index,
                pitch,
            };
            match steps.last_mut() {
                Some(step) if step.onset_ms == timed.onset_ms => {
                    if !step.pitches.contains(&pitch) {
                        step.pitches.push(pitch);
                    }
                    step.notes.push(address);
                }
                _ => steps.push(Step {
                    onset_ms: timed.onset_ms,
                    pitches: vec![pitch],
                    notes: vec![address],
                }),
            }
        }
        for step in &mut steps {
            step.pitches.sort_unstable();
        }
        Self {
            document,
            hands,
            steps,
            timeline,
            bpm: schedule.bpm,
        }
    }

    /// The whole score in time, both hands, whatever hands this one waits for.
    pub fn timeline(&self) -> &Timeline {
        &self.timeline
    }

    /// Whether the score has a lower staff: a left hand to choose.
    pub fn has_two_hands(&self) -> bool {
        self.timeline
            .notes
            .iter()
            .any(|note| note.hand == Hand::Left)
    }

    /// The key signature, in fifths (negative: flats), and the time signature.
    pub fn signature(&self) -> (i32, (u32, u32)) {
        let attributes = &self.document.attributes;
        (
            attributes.key_fifths,
            (attributes.time.beats, attributes.time.beat_type),
        )
    }

    pub fn steps(&self) -> &[Step] {
        &self.steps
    }

    /// The tempo the onsets were computed at, in quarter notes per minute.
    pub fn bpm(&self) -> u16 {
        self.bpm
    }

    /// Engrave the score for `width` and locate every step on the page.
    pub fn engrave(&self, width: f64) -> Result<Engraving, PaintError> {
        let systems = layout_systems(&self.document, width);
        let painted = build(&self.document, &systems, width).ok_or(PaintError::Percussion)?;
        let marks = self
            .steps
            .iter()
            .map(|step| StepMark::locate(step, &painted))
            .collect();
        Ok(Engraving { painted, marks })
    }
}

/// A cursor is a little wider than a note head (1.18 staff spaces in Bravura).
const CURSOR_WIDTH: f64 = 2.2 * STAFF_SPACE;
/// How far a cursor reaches past the outer staff lines.
const CURSOR_OVERHANG: f64 = 2.0 * STAFF_SPACE;

/// Where a step is on the page.
#[derive(Debug, Clone, PartialEq)]
pub struct StepMark {
    /// The column of its notes: the centre of their heads.
    pub x: f64,
    /// The band a cursor fills: as wide as a note column, and as tall as the system
    /// the step is on plus room for notes on ledger lines — which is also what must
    /// be in view while the step is current.
    pub width: f64,
    pub top: f64,
    pub bottom: f64,
    /// Its note heads.
    pub heads: Vec<StepHead>,
}

/// A note head of a step.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct StepHead {
    /// Its index in [`Painted::ops`].
    pub op: usize,
    /// The key it asks for.
    pub pitch: u8,
}

impl StepMark {
    fn locate(step: &Step, painted: &Painted) -> Self {
        let heads: Vec<_> = painted
            .heads
            .iter()
            .filter_map(|head| {
                let note = step
                    .notes
                    .iter()
                    .find(|note| (note.measure, note.note) == (head.measure, head.note))?;
                Some((head, note.pitch))
            })
            .collect();
        let measure = step.notes.first().map(|note| note.measure);
        let rect = painted
            .measures
            .iter()
            .find(|rect| Some(rect.index) == measure);
        let x = if heads.is_empty() {
            // Never reached for a pitched score (every scheduled note has a head);
            // a cursor at the start of the measure beats a cursor at the origin.
            rect.map_or(0.0, |rect| rect.x)
        } else {
            heads.iter().map(|(head, _)| head.x).sum::<f64>() / heads.len() as f64
        };
        Self {
            x,
            width: CURSOR_WIDTH,
            top: rect.map_or(0.0, |rect| (rect.top - CURSOR_OVERHANG).max(0.0)),
            bottom: rect.map_or(painted.height, |rect| {
                (rect.bottom + CURSOR_OVERHANG).min(painted.height)
            }),
            heads: heads
                .iter()
                .map(|&(head, pitch)| StepHead { op: head.op, pitch })
                .collect(),
        }
    }
}

/// A score engraved at one width, with every step located on it.
#[derive(Debug, Clone, PartialEq)]
pub struct Engraving {
    pub painted: Painted,
    /// One mark per step of the score, in the same order.
    pub marks: Vec<StepMark>,
}

impl Engraving {
    /// The note heads of `step` that ask for one of the `missing` keys, as
    /// operations to draw again over the score in the accent ink: a head goes back
    /// to black as soon as its key is struck. Empty for a step that does not exist
    /// (the piece is finished).
    pub fn highlight(&self, step: usize, missing: &[u8]) -> Vec<PaintOp> {
        self.marks
            .get(step)
            .map(|mark| {
                mark.heads
                    .iter()
                    .filter(|head| missing.contains(&head.pitch))
                    .filter_map(|head| self.painted.ops.get(head.op).cloned())
                    .collect()
            })
            .unwrap_or_default()
    }

    /// The same engraving with glyphs as outlines (for a framework whose text
    /// system will not draw a music font). Marks are unchanged: outline mode
    /// replaces operations in place.
    pub fn with_outlined_glyphs(self) -> Self {
        Self {
            painted: self.painted.with_outlined_glyphs(),
            marks: self.marks,
        }
    }
}

#[cfg(test)]
mod tests {
    use music_ui_paint::{GlyphRole, samples};

    use super::*;

    fn ode() -> Score {
        Score::parse(samples::ODE_TO_JOY).expect("parses")
    }

    /// E4 E4 F4 G4 | G4 F4 E4 D4 — over a whole-note C3+G3 then B2+G3 in the left hand.
    #[test]
    fn ode_to_joy_starts_with_its_tune_and_its_first_chord() {
        let score = ode();
        let steps = score.steps();
        assert_eq!(steps[0].pitches, [48, 55, 64], "C3 + G3 under E4");
        let tune: Vec<u8> = steps[..8]
            .iter()
            .map(|step| *step.pitches.last().expect("a pitch"))
            .collect();
        assert_eq!(tune, [64, 64, 65, 67, 67, 65, 64, 62]);
        assert_eq!(steps[1].pitches, [64], "the left hand holds its whole note");
    }

    /// Right hand alone: the tune, one note at a time, and no step where only the
    /// left hand moves. Left hand alone: its chords. Together they are the piece.
    #[test]
    fn one_hand_is_asked_for_its_own_notes_only() {
        let both = ode();
        let right = both.for_hands(Hands::Right);
        let left = both.for_hands(Hands::Left);
        assert_eq!(right.hands(), Hands::Right);

        let tune: Vec<&[u8]> = right.steps()[..8]
            .iter()
            .map(|step| step.pitches.as_slice())
            .collect();
        assert_eq!(
            tune,
            [[64], [64], [65], [67], [67], [65], [64], [62]].map(|p: [u8; 1]| p.to_vec())
        );
        assert_eq!(left.steps()[0].pitches, [48, 55], "C3 + G3, a whole note");
        assert_eq!(
            left.steps()[1].pitches,
            [47, 55],
            "B2 + G3, a measure later"
        );
        assert!(left.steps()[1].onset_ms > right.steps()[3].onset_ms);

        // Every key of the piece belongs to exactly one hand.
        let keys = |score: &Score| -> usize { score.steps().iter().map(|s| s.notes.len()).sum() };
        assert_eq!(keys(&right) + keys(&left), keys(&both));
        assert!(right.steps().len() <= both.steps().len());
        assert!(left.steps().len() < right.steps().len());

        // The marks follow: a right-hand step lights one head, on the upper staff.
        let engraving = right.engrave(900.0).expect("engraves");
        assert_eq!(engraving.marks.len(), right.steps().len());
        assert_eq!(engraving.highlight(0, &[64]).len(), 1);
    }

    #[test]
    fn the_hands_button_cycles_through_the_three_choices() {
        assert_eq!(Hands::default(), Hands::Both);
        assert_eq!(Hands::Right.next(), Hands::Left);
        assert_eq!(Hands::Left.next(), Hands::Both);
        assert_eq!(Hands::Both.next(), Hands::Right);
        assert_eq!(Hands::Right.label(), "Right hand");
    }

    #[test]
    fn steps_are_in_time_order_with_ascending_unique_pitches() {
        for bytes in [
            samples::ODE_TO_JOY,
            samples::MINUET_IN_G,
            samples::ARABESQUE,
        ] {
            let score = Score::parse(bytes).expect("parses");
            assert!(!score.steps().is_empty());
            assert!(score.bpm() > 0);
            for pair in score.steps().windows(2) {
                assert!(pair[0].onset_ms < pair[1].onset_ms);
            }
            for step in score.steps() {
                assert!(!step.pitches.is_empty());
                assert!(step.pitches.windows(2).all(|p| p[0] < p[1]));
            }
        }
    }

    /// A tie's continuation is not a new attack: no step asks for it.
    #[test]
    fn a_tied_note_is_asked_for_once() {
        for bytes in [samples::MINUET_IN_G, samples::ARABESQUE] {
            let score = Score::parse(bytes).expect("parses");
            for step in score.steps() {
                for at in &step.notes {
                    let note =
                        &score.document.measures[at.measure as usize].notes[at.note as usize];
                    assert!(!note.tie_stop);
                }
            }
        }
    }

    #[test]
    fn a_percussion_score_and_a_non_score_are_refused() {
        assert_eq!(
            Score::parse(samples::ROCK_BASIQUE).err(),
            Some(PaintError::Percussion)
        );
        assert!(matches!(
            Score::parse(b"not a score"),
            Err(PaintError::Rejected(_))
        ));
    }

    #[test]
    fn every_step_is_located_on_its_heads_inside_its_system() {
        let score = ode();
        let engraving = score.engrave(900.0).expect("engraves");
        assert_eq!(engraving.marks.len(), score.steps().len());
        for (step, mark) in score.steps().iter().zip(&engraving.marks) {
            assert_eq!(mark.heads.len(), step.notes.len());
            assert!(mark.x > 0.0 && mark.x < engraving.painted.width);
            assert!(mark.top < mark.bottom);
            assert!(mark.bottom <= engraving.painted.height);
        }
        // The cursor moves right along a system and never jumps back up the page.
        for pair in engraving.marks.windows(2) {
            if pair[0].top == pair[1].top {
                assert!(pair[0].x < pair[1].x);
            } else {
                assert!(pair[0].top < pair[1].top);
            }
        }
    }

    #[test]
    fn the_highlight_is_the_step_s_own_note_heads() {
        let score = ode();
        let engraving = score.engrave(900.0).expect("engraves");
        let all = score.steps()[0].pitches.clone();
        let first = engraving.highlight(0, &all);
        assert_eq!(first.len(), 3);
        // Once E4 is struck, only the left hand's two heads stay lit.
        assert_eq!(engraving.highlight(0, &[48, 55]).len(), 2);
        assert!(engraving.highlight(0, &[]).is_empty());
        assert!(first.iter().all(|op| matches!(
            op,
            PaintOp::Glyph {
                role: GlyphRole::NoteHead,
                ..
            }
        )));
        assert!(engraving.highlight(score.steps().len(), &all).is_empty());

        let outlined = engraving.clone().with_outlined_glyphs();
        assert_eq!(outlined.marks, engraving.marks);
        assert!(outlined.highlight(0, &all).iter().all(|op| matches!(
            op,
            PaintOp::Outline {
                role: GlyphRole::NoteHead,
                ..
            }
        )));
    }

    /// A narrower page moves the marks but not the steps.
    #[test]
    fn the_steps_do_not_depend_on_the_width() {
        let score = ode();
        let wide = score.engrave(900.0).expect("engraves");
        let narrow = score.engrave(260.0).expect("engraves");
        assert_eq!(wide.marks.len(), narrow.marks.len());
        assert!(narrow.painted.height > wide.painted.height);
    }
}
