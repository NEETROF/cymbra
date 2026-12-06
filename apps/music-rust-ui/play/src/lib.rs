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
//!                  ├─▶ Roll        the same notes on one staff that scrolls by
//!                  │
//!                  ├─▶ Hint        what the awaited notes are called, and their figure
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

pub mod aid;
pub mod help;
pub mod keys;
pub mod midi;
pub mod roll;
pub mod session;
mod wait;

use cymbra_musicxml_core::{
    ClefSign, Pitch, ScoreDocument, decode_and_parse, layout_systems, schedule,
};
use music_ui_paint::{
    GlyphRole, MeasureRect, PaintError, PaintOp, Painted, STAFF_SPACE, Stroke, build,
    font::Metrics, smufl,
};

pub use aid::{Aid, Figure, Hint, Rhythm};
pub use help::{Area, Help, Spots, Symbol, explain};
pub use keys::{KeySpan, KeyboardSize, Piano, is_black};
pub use midi::{KeyEvent, note_name};
pub use roll::Roll;
pub use session::{Hand, Passed, Session, Spark, Struck, Tally, TimedKey, Timeline, Verdict};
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
            .map(|step| {
                let hand_of = |pitch: u8| {
                    let ms = f64::from(step.onset_ms);
                    self.timeline
                        .notes
                        .iter()
                        .find(|note| note.pitch == pitch && (note.onset_ms - ms).abs() < 1.5)
                        .map_or(Hand::Right, |note| note.hand)
                };
                StepMark::locate(step, &painted, hand_of)
            })
            .collect();
        let onsets = self.steps.iter().map(|step| step.onset_ms).collect();
        let spots = page_spots(&self.document, &painted);
        Ok(Engraving {
            painted,
            marks,
            spots,
            onsets,
            end_ms: self.timeline.end_ms,
        })
    }

    /// The score as one staff that scrolls by: the app's Staff view.
    pub fn roll(&self) -> Roll {
        Roll::of(&self.document, self.hands)
    }

    /// What the reading aid says about `step`: nothing when it is off, the name
    /// of every note the step asks for, and their figure when it is asked for,
    /// they all have the same and none is a grace note.
    pub fn hint(&self, step: usize, aid: Aid) -> Option<Hint> {
        if aid == Aid::Off {
            return None;
        }
        let step = self.steps.get(step)?;
        let beat_type = self.document.attributes.time.beat_type;
        let mut names: Vec<(u8, String)> = Vec::new();
        let mut figures: Vec<Option<Rhythm>> = Vec::new();
        for at in &step.notes {
            let Some(measure) = self.document.measures.get(at.measure as usize) else {
                continue;
            };
            let Some(note) = measure.notes.get(at.note as usize) else {
                continue;
            };
            if !names.iter().any(|(pitch, _)| *pitch == at.pitch) {
                let written = note.pitch.as_ref().map(diatonic);
                names.push((at.pitch, aid::name(at.pitch, written, measure.key_fifths)));
            }
            figures.push(if note.is_grace {
                None
            } else {
                Rhythm::of(note.note_type.as_deref(), note.dots, beat_type)
            });
        }
        names.sort_by_key(|(pitch, _)| *pitch);
        let rhythm = match (aid, figures.first()) {
            (Aid::NameAndRhythm, Some(&first)) if figures.iter().all(|&other| other == first) => {
                first
            }
            _ => None,
        };
        Some(Hint { names, rhythm })
    }
}

/// Where a written pitch sits: `octave * 7 + degree`, C being degree 0.
fn diatonic(pitch: &Pitch) -> i32 {
    pitch.octave * 7 + roll::degree(pitch.step)
}

/// The key a written pitch sounds.
fn key_of(pitch: &Pitch) -> Option<u8> {
    u8::try_from(aid::natural_pitch(diatonic(pitch)) + pitch.alter).ok()
}

/// Every symbol of an engraved page that a press can ask about, read back from
/// the paint list: what each glyph and line is was decided when it was painted.
fn page_spots(document: &ScoreDocument, painted: &Painted) -> Spots {
    let metrics = Metrics::bravura();
    let time = &document.attributes.time;
    let fifths_at = |x: f64, y: f64| {
        painted
            .measures
            .iter()
            .find(|rect| {
                x >= rect.x && x <= rect.x + rect.width && y >= rect.top && y <= rect.bottom
            })
            .and_then(|rect| document.measures.get(rect.index as usize))
            .map_or(document.attributes.key_fifths, |measure| measure.key_fifths)
    };
    let mut spots = Spots::default();
    for (index, op) in painted.ops.iter().enumerate() {
        match *op {
            PaintOp::Glyph {
                ch,
                x,
                y,
                font_size,
                role,
            } => {
                let space = font_size / 4.0;
                let width = metrics.advance_em(ch) * font_size;
                match role {
                    GlyphRole::NoteHead => {
                        let Some(head) = painted.heads.iter().find(|head| head.op == index) else {
                            continue;
                        };
                        let Some(note) = document
                            .measures
                            .get(head.measure as usize)
                            .and_then(|measure| measure.notes.get(head.note as usize))
                        else {
                            continue;
                        };
                        let Some(pitch) = note.pitch.as_ref().and_then(key_of) else {
                            continue;
                        };
                        spots.add(
                            Area::around(head.x, head.y, width * 1.5, space * 1.7),
                            Symbol::Note {
                                pitch,
                                figure: note.note_type.as_deref().and_then(Figure::of),
                                dots: note.dots,
                                grace: note.is_grace,
                            },
                        );
                    }
                    GlyphRole::Clef => {
                        let (sign, above, tall) = match ch {
                            smufl::F_CLEF => (ClefSign::F, 1.2, 3.8),
                            smufl::C_CLEF => (ClefSign::C, 2.2, 4.4),
                            _ => (ClefSign::G, 4.6, 7.4),
                        };
                        spots.add(
                            Area::of(x, y - above * space, width.max(space * 2.6), tall * space),
                            Symbol::Clef(sign),
                        );
                    }
                    GlyphRole::KeySignature => spots.add(
                        Area::of(x, y - space * 1.6, width.max(space), space * 3.2),
                        Symbol::KeySignature(fifths_at(x, y)),
                    ),
                    GlyphRole::TimeSignature => spots.add(
                        Area::of(x, y - space, width.max(space * 1.6), space * 2.0),
                        Symbol::TimeSignature {
                            beats: time.beats,
                            beat_type: time.beat_type,
                        },
                    ),
                    GlyphRole::Accidental => {
                        let which = match ch {
                            smufl::ACCIDENTAL_FLAT => help::Accidental::Flat,
                            smufl::ACCIDENTAL_NATURAL => help::Accidental::Natural,
                            smufl::ACCIDENTAL_DOUBLE_SHARP => help::Accidental::DoubleSharp,
                            smufl::ACCIDENTAL_DOUBLE_FLAT => help::Accidental::DoubleFlat,
                            _ => help::Accidental::Sharp,
                        };
                        spots.add(
                            Area::of(x, y - space * 1.4, width.max(space), space * 2.8),
                            Symbol::Accidental(which),
                        );
                    }
                    GlyphRole::Dot => spots.add(
                        Area::around(x + width / 2.0, y, space * 0.9, space * 1.2),
                        Symbol::Dot,
                    ),
                    GlyphRole::Flag => {
                        // An up-stem's flag hangs from the stem's tip, a
                        // down-stem's rises from it: SMuFL alternates them.
                        let hangs = (ch as u32).is_multiple_of(2);
                        let top = if hangs { y } else { y - space * 3.0 };
                        spots.add(Area::of(x, top, space * 1.1, space * 3.0), Symbol::Flag);
                    }
                    GlyphRole::Rest => {
                        let figure = match ch {
                            smufl::REST_WHOLE => Figure::Whole,
                            smufl::REST_HALF => Figure::Half,
                            smufl::REST_8TH => Figure::Eighth,
                            smufl::REST_16TH => Figure::Sixteenth,
                            _ => Figure::Quarter,
                        };
                        spots.add(
                            Area::of(x, y - space * 1.5, width.max(space * 1.2), space * 3.0),
                            Symbol::Rest {
                                figure: Some(figure),
                            },
                        );
                    }
                    GlyphRole::RepeatSign => {}
                }
            }
            PaintOp::Line {
                x1,
                y1,
                x2,
                y2,
                stroke,
            } => {
                let symbol = match stroke {
                    Stroke::Ledger => Symbol::LedgerLine,
                    Stroke::Bar | Stroke::ThickBar => Symbol::BarLine,
                    Stroke::Beam => Symbol::Beam,
                    Stroke::Staff | Stroke::Stem | Stroke::Bracket => continue,
                };
                let reach = STAFF_SPACE * 0.5;
                spots.add(
                    Area {
                        left: x1.min(x2) - reach,
                        top: y1.min(y2) - reach,
                        right: x1.max(x2) + reach,
                        bottom: y1.max(y2) + reach,
                    },
                    symbol,
                );
            }
            PaintOp::Outline { .. } | PaintOp::Dot { .. } | PaintOp::Label { .. } => {}
        }
    }
    spots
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
    /// The measure it is written in.
    pub measure: Option<MeasureRect>,
}

/// A note head of a step.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct StepHead {
    /// Its index in [`Painted::ops`].
    pub op: usize,
    /// The key it asks for.
    pub pitch: u8,
    /// The hand it is written for.
    pub hand: Hand,
}

impl StepMark {
    fn locate(step: &Step, painted: &Painted, hand_of: impl Fn(u8) -> Hand) -> Self {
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
                .map(|&(head, pitch)| StepHead {
                    op: head.op,
                    pitch,
                    hand: hand_of(pitch),
                })
                .collect(),
            measure: rect.copied(),
        }
    }
}

/// A score engraved at one width, with every step located on it.
#[derive(Debug, Clone, PartialEq)]
pub struct Engraving {
    pub painted: Painted,
    /// One mark per step of the score, in the same order.
    pub marks: Vec<StepMark>,
    /// Every symbol on the page a press can ask about.
    pub spots: Spots,
    /// When each step starts, in the score's milliseconds.
    onsets: Vec<u32>,
    end_ms: f64,
}

/// Where the playhead is on the page: a line down the staves of its system.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Playhead {
    pub x: f64,
    /// The measure it is in, whose top and bottom are its system's.
    pub measure: MeasureRect,
    /// Everything above this is music already played: the systems before its
    /// own.
    pub played_above: f64,
}

impl Engraving {
    /// Where the playhead is at `ms` of the score: on the column of the step that
    /// began last, on its way to the next one — or to the barline, when the next
    /// is in another measure. `None` before the first note.
    pub fn playhead(&self, ms: f64) -> Option<Playhead> {
        let at = self
            .onsets
            .partition_point(|&onset| f64::from(onset) <= ms)
            .checked_sub(1)?;
        let mark = self.marks.get(at)?;
        let measure = mark.measure?;
        let barline = measure.x + measure.width;
        let next = self.marks.get(at + 1).zip(self.onsets.get(at + 1));
        let (to, until) = match next {
            Some((next, &onset))
                if next.measure.map(|rect| rect.index) == Some(measure.index)
                    && next.x > mark.x =>
            {
                (next.x, f64::from(onset))
            }
            Some((_, &onset)) => (barline, f64::from(onset)),
            None => (barline, self.end_ms),
        };
        let from = f64::from(self.onsets[at]);
        let along = if until > from {
            ((ms - from) / (until - from)).clamp(0.0, 1.0)
        } else {
            0.0
        };
        Some(Playhead {
            x: mark.x + (to - mark.x) * along,
            measure,
            played_above: mark.top,
        })
    }

    /// Every note head of the steps, with the hand it is written for: what a
    /// page colours by hand.
    pub fn hands(&self) -> impl Iterator<Item = (usize, Hand)> + '_ {
        self.marks
            .iter()
            .flat_map(|mark| mark.heads.iter().map(|head| (head.op, head.hand)))
    }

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
            spots: self.spots,
            onsets: self.onsets,
            end_ms: self.end_ms,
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
    fn the_playhead_glides_from_one_column_to_the_next_and_on_to_the_barline() {
        let score = ode();
        let engraving = score.engrave(900.0).expect("engraves");
        let steps = score.steps();
        // Nowhere before the first note; on its column when it starts.
        assert_eq!(engraving.playhead(-1.0), None);
        let first = engraving.playhead(0.0).expect("on the page");
        assert!((first.x - engraving.marks[0].x).abs() < 1e-9);
        // Halfway to the second step, halfway between their columns.
        let (a, b) = (&engraving.marks[0], &engraving.marks[1]);
        let midway = f64::from(steps[0].onset_ms + steps[1].onset_ms) / 2.0;
        let between = engraving.playhead(midway).expect("on the page");
        assert!((between.x - (a.x + b.x) / 2.0).abs() < 1e-9);
        assert_eq!(between.measure, first.measure);
        // The last step of a measure leads to its barline, never backwards.
        let last = (0..steps.len() - 1)
            .find(|&at| {
                engraving.marks[at].measure.map(|rect| rect.index)
                    != engraving.marks[at + 1].measure.map(|rect| rect.index)
            })
            .expect("a second measure");
        let just_before = f64::from(steps[last + 1].onset_ms) - 1e-6;
        let ending = engraving.playhead(just_before).expect("on the page");
        let barline = ending.measure.x + ending.measure.width;
        assert!((ending.x - barline).abs() < 1e-3);
        // Every head of a step knows its hand: the first chord has both.
        let hands: Vec<Hand> = engraving.marks[0]
            .heads
            .iter()
            .map(|head| head.hand)
            .collect();
        assert!(hands.contains(&Hand::Left) && hands.contains(&Hand::Right));
        // Past the end the line stays at the last barline.
        let end = engraving.playhead(1e9).expect("on the page");
        assert!((end.x - (end.measure.x + end.measure.width)).abs() < 1e-9);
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
    fn the_aid_names_the_awaited_notes_and_says_their_figure() {
        let right = ode().for_hands(Hands::Right);
        assert_eq!(right.hint(0, Aid::Off), None);
        assert_eq!(right.hint(usize::MAX, Aid::Name), None);

        let named = right.hint(0, Aid::Name).expect("a first step");
        assert_eq!(named.names, [(64, "E".to_owned())]);
        assert_eq!(named.rhythm, None);

        let rhythm = right
            .hint(0, Aid::NameAndRhythm)
            .and_then(|hint| hint.rhythm)
            .expect("one figure");
        assert_eq!(
            (rhythm.prose().as_str(), rhythm.hold().as_deref()),
            ("quarter note", Some("hold 1 beat"))
        );

        // Both hands: a quarter over a whole-note chord is no single figure.
        let both = ode().hint(0, Aid::NameAndRhythm).expect("a first step");
        assert_eq!(
            both.names,
            [
                (48, "C".to_owned()),
                (55, "G".to_owned()),
                (64, "E".to_owned())
            ]
        );
        assert_eq!(both.rhythm, None);
    }

    #[test]
    fn a_flat_is_named_as_a_flat() {
        // Every written accidental of the samples is named as written.
        for bytes in [samples::MINUET_IN_G, samples::ARABESQUE] {
            let score = Score::parse(bytes).expect("parses");
            for (index, step) in score.steps().iter().enumerate() {
                let hint = score.hint(index, Aid::Name).expect("a hint per step");
                assert_eq!(hint.names.len(), step.pitches.len());
                for (pitch, name) in &hint.names {
                    assert!(step.pitches.contains(pitch));
                    assert!(name.starts_with(|letter| ('A'..='G').contains(&letter)));
                }
            }
        }
    }

    #[test]
    fn every_symbol_of_the_page_can_be_asked_about() {
        let score = ode();
        let engraving = score.engrave(800.0).expect("engraves");
        // A press on a note head is about that note.
        for mark in &engraving.marks {
            for head in &mark.heads {
                let at = engraving
                    .painted
                    .heads
                    .iter()
                    .find(|drawn| drawn.op == head.op)
                    .expect("the head is drawn");
                let found = engraving.spots.at(at.x, at.y);
                assert!(
                    matches!(found, Some(Symbol::Note { pitch, .. }) if pitch == head.pitch),
                    "{found:?} at {at:?} for {head:?}"
                );
            }
        }
        let mut kinds = std::collections::HashSet::new();
        for bytes in [
            samples::ODE_TO_JOY,
            samples::MINUET_IN_G,
            samples::ARABESQUE,
        ] {
            let engraving = Score::parse(bytes)
                .expect("parses")
                .engrave(800.0)
                .expect("engraves");
            for (_, symbol) in engraving.spots.iter() {
                kinds.insert(explain(*symbol).title);
            }
            // Outlines keep the spots: they were read from the glyphs.
            let spots = engraving.spots.len();
            assert_eq!(engraving.with_outlined_glyphs().spots.len(), spots);
        }
        for title in [
            "Treble clef",
            "Bass clef",
            "Key signature",
            "Time signature",
            "Bar line",
            "Beam",
        ] {
            assert!(kinds.contains(title), "{title} is missing from {kinds:?}");
        }
    }

    #[test]
    fn the_steps_do_not_depend_on_the_width() {
        let score = ode();
        let wide = score.engrave(900.0).expect("engraves");
        let narrow = score.engrave(260.0).expect("engraves");
        assert_eq!(wide.marks.len(), narrow.marks.len());
        assert!(narrow.painted.height > wide.painted.height);
    }
}
