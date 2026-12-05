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

//! The Staff view: one staff that stays put, and the music going by on it.
//!
//! The clefs, the key and the time signature are fixed at the left; a line a
//! quarter of the way across is "now"; every note is as far to its right as it is
//! in the future. It is the app's `staff_painter.dart`: same sizes, same rules,
//! less the repeat signs and the percussion staff this prototype does not play.
//!
//! As everywhere in this crate, a shell gets operations and never a musical
//! decision: [`Roll::draw`] says what to stroke and which glyph goes where.

use cymbra_musicxml_core::{BeamState, Clef, ClefSign, ScoreDocument, StemDir, schedule};
use music_ui_paint::font::Metrics;
use music_ui_paint::smufl as S;

use crate::Hands;
use crate::aid::Figure;
use crate::help::{Accidental, Area, Spots, Symbol};
use crate::session::Hand;

/// The colour of something drawn. A shell maps them to its theme's.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Ink {
    /// Staff and ledger lines, clefs, signatures, rests, beams, ties.
    Line,
    /// Bar lines.
    Bar,
    /// The line of "now".
    Accent,
    /// A note to come or gone by, in its hand's colour.
    Hand(Hand),
    /// The note under the line: its hand's colour, brighter.
    Now(Hand),
    /// The note under the line, and its key is down.
    Correct,
}

/// One drawing instruction, in points, origin top-left.
#[derive(Debug, Clone, PartialEq)]
pub enum Op {
    Line {
        from: (f64, f64),
        to: (f64, f64),
        width: f64,
        ink: Ink,
        opacity: f64,
        round: bool,
    },
    /// A Bravura glyph: its left edge at `x`, its baseline at `y`.
    Glyph {
        ch: char,
        x: f64,
        y: f64,
        font_size: f64,
        ink: Ink,
    },
    /// A soft disc behind the note under the line.
    Glow {
        x: f64,
        y: f64,
        radius: f64,
        ink: Ink,
    },
    /// A tie: a quadratic curve through `control`.
    Arc {
        from: (f64, f64),
        control: (f64, f64),
        to: (f64, f64),
        width: f64,
        ink: Ink,
        opacity: f64,
    },
}

/// A frame of the Staff view.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Picture {
    /// What does not move: the staff, its head, the bar lines, the line of now.
    pub fixed: Vec<Op>,
    /// The music. Nothing of it is to be seen left of [`Self::clip_left`]: it
    /// slides under the clef, not over it.
    pub moving: Vec<Op>,
    pub clip_left: f64,
    /// Where each symbol is, for the help.
    pub spots: Spots,
}

/// What to draw a frame for.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Frame<'a> {
    pub width: f64,
    pub height: f64,
    pub elapsed_ms: f64,
    /// The keys that are down.
    pub held: &'a [u8],
    /// The score-size setting: 1 is the app's medium.
    pub scale: f64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Beamed {
    No,
    Member,
    /// The last note of its group.
    End,
}

#[derive(Debug, Clone, PartialEq)]
struct RollNote {
    pitch: u8,
    onset_ms: f64,
    duration_ms: f64,
    staff: u32,
    hand: Hand,
    /// Written staff step: `octave * 7 + degree`.
    diatonic: i32,
    clef: (ClefSign, i32),
    figure: Option<Figure>,
    head: char,
    flags: u8,
    dots: u32,
    accidental: Option<(char, Accidental)>,
    stem_up: Option<bool>,
    beamed: Beamed,
    chord: bool,
    grace: bool,
    /// For the continuation of a tie: when the note it prolongs began.
    tie_from_ms: Option<f64>,
}

#[derive(Debug, Clone, PartialEq)]
struct RollRest {
    onset_ms: f64,
    staff: u32,
    figure: Option<Figure>,
    glyph: char,
    dots: u32,
}

/// A score laid out in time, ready to be drawn at any moment of it.
pub struct Roll {
    notes: Vec<RollNote>,
    rests: Vec<RollRest>,
    /// Indices into `notes`, one list per beam.
    beams: Vec<Vec<usize>>,
    measure_start_ms: Vec<f64>,
    /// The key in force in each played measure.
    measure_fifths: Vec<i32>,
    end_ms: f64,
    time: (u32, u32),
    quarter_ms: f64,
    /// The tightest spacing of onsets the piece commonly has, and its usual bar.
    onset_gap_ms: Option<f64>,
    measure_ms: Option<f64>,
    metrics: Metrics,
}

/// The edge left free on both sides.
const MARGIN: f64 = 48.0;
/// How much of the future is shown at most, at the medium size.
pub const LOOK_AHEAD_MS: f64 = 4000.0;
/// …and how little, however dense the piece.
const MIN_LOOK_AHEAD_MS: f64 = 1500.0;
/// No more bars than this ahead of the line.
const MAX_BARS_AHEAD: f64 = 2.0;
/// Where "now" is, as a share of the width.
const NOW_AT: f64 = 0.25;
/// The staff space both notation views settle at.
const STAFF_SPACE: f64 = 12.0;
/// Stem length, in staff spaces: an octave.
const STEM: f64 = 3.2;
/// How far left of its head an accidental starts, in staff spaces.
const ACCIDENTAL_OFFSET: f64 = 1.5;
/// The narrowest two onsets may be drawn apart, in staff spaces.
const MIN_ONSET_SPACES: f64 = S::NOTEHEAD_WIDTH / 2.0 + ACCIDENTAL_OFFSET + S::NOTEHEAD_WIDTH / 2.0;

/// The staff space for a height: within 8 to 12 points, and never so large that
/// the staves and their stems do not fit.
fn staff_space(height: f64, two_staves: bool, scale: f64) -> f64 {
    let proportional = (height * if two_staves { 0.055 } else { 0.10 }).clamp(8.0, STAFF_SPACE);
    let fits = height / if two_staves { 19.2 } else { 12.0 };
    proportional.min(fits).clamp(3.0, STAFF_SPACE) * scale
}

/// The written step of the bottom line of a staff under a clef.
fn bottom_line(clef: (ClefSign, i32)) -> i32 {
    let reference = match clef.0 {
        ClefSign::F => 3 * 7 + 3,
        ClefSign::C => 4 * 7,
        ClefSign::G | ClefSign::Percussion => 4 * 7 + 4,
    };
    reference - (clef.1 - 1) * 2
}

pub(crate) fn degree(step: char) -> i32 {
    match step {
        'D' => 1,
        'E' => 2,
        'F' => 3,
        'G' => 4,
        'A' => 5,
        'B' => 6,
        _ => 0,
    }
}

fn default_clef(staff: u32) -> (ClefSign, i32) {
    if staff >= 2 {
        (ClefSign::F, 4)
    } else {
        (ClefSign::G, 2)
    }
}

/// The clef of each staff in each written measure.
fn clefs_by_measure(document: &ScoreDocument) -> Vec<Vec<Clef>> {
    let mut current: Vec<Clef> = document.attributes.clefs.clone();
    document
        .measures
        .iter()
        .map(|measure| {
            for change in &measure.clefs {
                current.retain(|clef| clef.staff != change.staff);
                current.push(change.clone());
            }
            current.clone()
        })
        .collect()
}

impl Roll {
    /// The notes of `hands` in `document`, in time.
    pub(crate) fn of(document: &ScoreDocument, hands: Hands) -> Self {
        let schedule = schedule(document);
        let quarter_ms = 60_000.0 / f64::from(schedule.bpm.max(1));
        let per_division = quarter_ms / f64::from(document.attributes.divisions.max(1));
        let clefs = clefs_by_measure(document);
        let clef_of = |measure: usize, staff: u32| {
            clefs
                .get(measure)
                .and_then(|clefs| clefs.iter().find(|clef| clef.staff == staff))
                .map_or(default_clef(staff), |clef| (clef.sign, clef.line))
        };

        let mut notes: Vec<RollNote> = Vec::new();
        for timed in &schedule.notes {
            if !hands.plays(timed.staff) {
                continue;
            }
            let measure = timed.measure_index as usize;
            let Some(event) = document
                .measures
                .get(measure)
                .and_then(|measure| measure.notes.get(timed.note_index as usize))
            else {
                continue;
            };
            let (Some(written), Ok(pitch)) = (&event.pitch, u8::try_from(timed.midi)) else {
                continue;
            };
            let (onset_ms, duration_ms) = (f64::from(timed.onset_ms), f64::from(timed.duration_ms));
            let ratio = duration_ms / quarter_ms;
            let kind = event.note_type.as_deref();
            let tie_from_ms = event
                .tie_stop
                .then(|| {
                    notes.iter().rev().find(|before| {
                        before.pitch == pitch
                            && before.staff == timed.staff
                            && (before.onset_ms + before.duration_ms - onset_ms).abs() <= 2.0
                    })
                })
                .flatten()
                .map(|before| before.onset_ms);
            notes.push(RollNote {
                pitch,
                onset_ms,
                duration_ms,
                staff: timed.staff,
                hand: if timed.staff <= 1 {
                    Hand::Right
                } else {
                    Hand::Left
                },
                diatonic: written.octave * 7 + degree(written.step),
                clef: clef_of(measure, timed.staff),
                figure: kind.and_then(Figure::of),
                head: match kind {
                    Some("whole") => S::NOTEHEAD_WHOLE,
                    Some("half") => S::NOTEHEAD_HALF,
                    Some(_) => S::NOTEHEAD_BLACK,
                    None if ratio >= 3.5 => S::NOTEHEAD_WHOLE,
                    None if ratio >= 1.5 => S::NOTEHEAD_HALF,
                    None => S::NOTEHEAD_BLACK,
                },
                // The figure says how many flags; a length would lie for a
                // grace note. Two is the most this view draws.
                flags: match kind {
                    Some("whole" | "half" | "quarter") => 0,
                    Some("eighth") => 1,
                    Some("16th" | "32nd" | "64th") => 2,
                    _ if ratio <= 0.32 => 2,
                    _ if ratio <= 0.62 => 1,
                    _ => 0,
                },
                dots: event.dots,
                accidental: event
                    .accidental
                    .as_deref()
                    .and_then(|token| Some((S::accidental_glyph(token)?, Accidental::of(token)?))),
                stem_up: event.stem.as_ref().map(|stem| matches!(stem, StemDir::Up)),
                beamed: if event.beams.is_empty() {
                    Beamed::No
                } else if event.beams.contains(&BeamState::End) {
                    Beamed::End
                } else {
                    Beamed::Member
                },
                chord: event.is_chord,
                grace: event.is_grace,
                tie_from_ms,
            });
        }
        notes.sort_by(|a, b| a.onset_ms.total_cmp(&b.onset_ms));

        // A beam joins the notes of one staff from its first to its `End`.
        let mut beams: Vec<Vec<usize>> = Vec::new();
        let mut open: Vec<(u32, Vec<usize>)> = Vec::new();
        for (index, note) in notes.iter().enumerate() {
            if note.beamed == Beamed::No {
                continue;
            }
            let at = match open.iter().position(|(staff, _)| *staff == note.staff) {
                Some(at) => at,
                None => {
                    open.push((note.staff, Vec::new()));
                    open.len() - 1
                }
            };
            open[at].1.push(index);
            if note.beamed == Beamed::End {
                beams.push(open.swap_remove(at).1);
            }
        }
        beams.extend(open.into_iter().map(|(_, group)| group));

        let measure_start_ms: Vec<f64> = schedule
            .measure_start_ms
            .iter()
            .map(|&ms| f64::from(ms))
            .collect();
        let written = |slot: usize| {
            let index = schedule
                .written_measure
                .get(slot)
                .map_or(slot, |&index| index as usize);
            document.measures.get(index)
        };
        let mut rests = Vec::new();
        for (slot, &start) in measure_start_ms.iter().enumerate() {
            let Some(measure) = written(slot) else {
                continue;
            };
            for event in &measure.notes {
                if event.is_rest && hands.plays(event.staff) {
                    rests.push(RollRest {
                        onset_ms: start + f64::from(event.position_divisions) * per_division,
                        staff: event.staff,
                        figure: event.note_type.as_deref().and_then(Figure::of),
                        glyph: S::rest_glyph(event),
                        dots: event.dots,
                    });
                }
            }
        }
        let end_ms = f64::from(schedule.song_end_ms);
        Self {
            onset_gap_ms: onset_gap(&notes),
            measure_ms: usual_measure(&measure_start_ms, end_ms),
            measure_fifths: (0..measure_start_ms.len())
                .map(|slot| written(slot).map_or(document.attributes.key_fifths, |m| m.key_fifths))
                .collect(),
            notes,
            rests,
            beams,
            measure_start_ms,
            end_ms,
            time: (
                document.attributes.time.beats,
                document.attributes.time.beat_type,
            ),
            quarter_ms,
            metrics: Metrics::bravura(),
        }
    }

    /// Whether there is anything to draw.
    pub fn is_empty(&self) -> bool {
        self.notes.is_empty() && self.rests.is_empty()
    }

    /// How much of the future a track of `track` points shows: [`LOOK_AHEAD_MS`]
    /// at most, less for a dense piece — its closest notes must stay apart — and
    /// never more than two bars.
    fn window_ms(&self, track: f64, space: f64, scale: f64) -> f64 {
        let asked = LOOK_AHEAD_MS / scale;
        let mut needed = asked;
        if let Some(gap) = self.onset_gap_ms
            && track > 0.0
        {
            needed = needed.min(track * gap / (MIN_ONSET_SPACES * space));
        }
        if let Some(measure) = self.measure_ms {
            needed = needed.min(measure * MAX_BARS_AHEAD);
        }
        if needed >= asked {
            asked
        } else {
            needed.max(asked.min(MIN_LOOK_AHEAD_MS))
        }
    }

    /// The frame at `frame.elapsed_ms`.
    pub fn draw(&self, frame: &Frame<'_>) -> Picture {
        let mut picture = Picture::default();
        if self.is_empty() || frame.width <= 2.0 * MARGIN || frame.height <= 0.0 {
            return picture;
        }
        let (width, height, now) = (frame.width, frame.height, frame.elapsed_ms);
        let upper =
            self.notes.iter().any(|n| n.staff <= 1) || self.rests.iter().any(|r| r.staff <= 1);
        let lower =
            self.notes.iter().any(|n| n.staff >= 2) || self.rests.iter().any(|r| r.staff >= 2);
        let two = upper && lower;
        // One hand: its staff alone, with its own clef.
        let top_staff = if !two && lower { 2 } else { 1 };
        let space = staff_space(height, two, frame.scale);
        let step = space / 2.0;

        let now_x = width * NOW_AT;
        let track = width - now_x - MARGIN;
        let per_ms = track / self.window_ms(track, space, frame.scale);
        let x_at = |ms: f64| now_x + (ms - now) * per_ms;

        // Room for a stem and a beam above and below, wherever the stems point.
        let clearance = space * 4.6;
        let (upper_bottom, lower_bottom) = if two {
            let gap = (height - 2.0 * clearance - 8.0 * space).clamp(2.0 * space, 8.0 * space);
            let block = 8.0 * space + gap;
            let top = ((height - block) / 2.0).max(clearance);
            (top + 4.0 * space, Some(top + block))
        } else {
            let (lowest, highest) = (clearance + 4.0 * space, height - clearance);
            let centred = height / 2.0 + 2.0 * space;
            let bottom = if highest > lowest {
                centred.clamp(lowest, highest)
            } else {
                centred.max(lowest)
            };
            (bottom, None)
        };
        let base_of = |staff: u32| match lower_bottom {
            Some(bottom) if staff >= 2 => bottom,
            _ => upper_bottom,
        };
        let (system_top, system_bottom) = (
            upper_bottom - 4.0 * space,
            lower_bottom.unwrap_or(upper_bottom),
        );
        let line = |from: (f64, f64), to: (f64, f64)| Op::Line {
            from,
            to,
            width: 1.2,
            ink: Ink::Line,
            opacity: 0.45,
            round: false,
        };
        let glyph = |ch: char, x: f64, y: f64, space: f64, ink: Ink| Op::Glyph {
            ch,
            x,
            y,
            font_size: 4.0 * space,
            ink,
        };
        let centred = |chars: &[char], cx: f64, y: f64, ink: Ink| -> Vec<Op> {
            let size = 4.0 * space;
            let total: f64 = chars
                .iter()
                .map(|&ch| self.metrics.advance_em(ch) * size)
                .sum();
            let mut x = cx - total / 2.0;
            chars
                .iter()
                .map(|&ch| {
                    let op = glyph(ch, x, y, space, ink);
                    x += self.metrics.advance_em(ch) * size;
                    op
                })
                .collect()
        };

        // 1) The staves.
        for bottom in std::iter::once(upper_bottom).chain(lower_bottom) {
            for index in 0..5 {
                let y = bottom - f64::from(index) * space;
                picture.fixed.push(line((MARGIN, y), (width - MARGIN, y)));
            }
        }

        // 2) Their head: the clef in force now, the key in force now, the time.
        let clef_now = |staff: u32| {
            let mut chosen = None;
            for note in self.notes.iter().filter(|note| note.staff == staff) {
                if chosen.is_some() && note.onset_ms > now {
                    break;
                }
                chosen = Some(note.clef);
            }
            chosen.unwrap_or_else(|| default_clef(staff))
        };
        for (staff, bottom, top, tall) in std::iter::once((top_staff, upper_bottom, 5.2, 7.0))
            .chain(lower_bottom.map(|bottom| (2, bottom, 4.6, 5.0)))
        {
            let (sign, on_line) = clef_now(staff);
            picture.fixed.push(glyph(
                S::clef_glyph(sign),
                6.0,
                bottom - f64::from(on_line - 1) * space,
                space,
                Ink::Line,
            ));
            picture.spots.add(
                Area::of(2.0, bottom - top * space, space * 3.4, space * tall),
                Symbol::Clef(sign),
            );
        }
        let fifths = self
            .measure_start_ms
            .iter()
            .rposition(|&start| start <= now)
            .or((!self.measure_fifths.is_empty()).then_some(0))
            .and_then(|slot| self.measure_fifths.get(slot))
            .copied()
            .unwrap_or(0);
        let mut head_x = 6.0 + space * 2.8;
        let count = fifths.unsigned_abs().min(7) as usize;
        let (steps, sign) = if fifths > 0 {
            (S::SHARP_STEPS, S::ACCIDENTAL_SHARP)
        } else {
            (S::FLAT_STEPS, S::ACCIDENTAL_FLAT)
        };
        for (bottom, as_bass) in std::iter::once((upper_bottom, top_staff >= 2))
            .chain(lower_bottom.map(|bottom| (bottom, true)))
        {
            for (index, &on_step) in steps.iter().take(count).enumerate() {
                let on_step = on_step - if as_bass { 2 } else { 0 };
                picture.fixed.push(glyph(
                    sign,
                    head_x + index as f64 * 0.95 * space,
                    bottom - f64::from(on_step) * step,
                    space,
                    Ink::Line,
                ));
            }
        }
        let tall = Area {
            left: 0.0,
            top: system_top - space,
            right: 0.0,
            bottom: system_bottom + space,
        };
        if count > 0 {
            let key_width = count as f64 * 0.95 * space + space * 0.4;
            picture.spots.add(
                Area {
                    left: head_x,
                    right: head_x + key_width,
                    ..tall
                },
                Symbol::KeySignature(fifths),
            );
            head_x += key_width;
        }
        let (beats, beat_type) = self.time;
        for bottom in std::iter::once(upper_bottom).chain(lower_bottom) {
            let (cx, middle) = (head_x + space * 0.9, bottom - 2.0 * space);
            for (number, y) in [(beats, middle - space), (beat_type, middle + space)] {
                picture
                    .fixed
                    .extend(centred(&S::time_sig_number(number), cx, y, Ink::Line));
            }
        }
        picture.spots.add(
            Area {
                left: head_x,
                right: head_x + space * 2.2,
                ..tall
            },
            Symbol::TimeSignature { beats, beat_type },
        );
        let head_end = head_x + space * 2.2 + space * 0.4;
        picture.clip_left = head_end;

        // 3) Bar lines, just left of each downbeat; the last one where the piece ends.
        let bar_gap = space * 1.25;
        let bars = self
            .measure_start_ms
            .iter()
            .filter(|&&start| start > 0.0)
            .map(|&start| x_at(start) - bar_gap)
            .chain(std::iter::once(x_at(self.end_ms)));
        for x in bars.filter(|&x| x >= head_end && x <= width - MARGIN) {
            picture.fixed.push(Op::Line {
                from: (x, system_top),
                to: (x, system_bottom),
                width: 1.4,
                ink: Ink::Bar,
                opacity: 0.5,
                round: false,
            });
            picture.spots.add(
                Area {
                    left: x - space * 0.4,
                    top: system_top,
                    right: x + space * 0.4,
                    bottom: system_bottom,
                },
                Symbol::BarLine,
            );
        }

        // 4) Now.
        picture.fixed.push(Op::Line {
            from: (now_x, system_top - space * 1.5),
            to: (now_x, system_bottom + space * 1.5),
            width: 2.0,
            ink: Ink::Accent,
            opacity: 0.9,
            round: false,
        });

        // 5) The notes.
        let visible = |x: f64| x >= MARGIN - space && x <= width - MARGIN + space;
        let y_of = |note: &RollNote| {
            base_of(note.staff) - f64::from(note.diatonic - bottom_line(note.clef)) * step
        };
        // Stems point as the score writes them; failing that, up below the
        // middle line.
        let up = |note: &RollNote| {
            note.stem_up
                .unwrap_or_else(|| y_of(note) >= base_of(note.staff) - 2.0 * space)
        };
        let under_the_line =
            |note: &RollNote| note.onset_ms <= now && now < note.onset_ms + note.duration_ms;
        let ink_of =
            |note: &RollNote| match (under_the_line(note), frame.held.contains(&note.pitch)) {
                (true, true) => Ink::Correct,
                (true, false) => Ink::Now(note.hand),
                (false, _) => Ink::Hand(note.hand),
            };
        let head_width = S::NOTEHEAD_WIDTH * space;
        // Where a stem leaves its head: the right edge going up, the left going down.
        let anchor = |x: f64, y: f64, space: f64, up: bool| {
            let left = x - S::NOTEHEAD_WIDTH * space / 2.0;
            if up {
                (
                    left + S::STEM_UP_ANCHOR_X * space,
                    y - S::STEM_UP_ANCHOR_Y * space,
                )
            } else {
                (
                    left + S::STEM_DOWN_ANCHOR_X * space,
                    y - S::STEM_DOWN_ANCHOR_Y * space,
                )
            }
        };
        let stem_and_flag = |x: f64, y: f64, space: f64, ink: Ink, flags: u8, up: bool| {
            let from = anchor(x, y, space, up);
            let tip = from.1 + if up { -1.0 } else { 1.0 } * space * STEM;
            let mut ops = vec![Op::Line {
                from,
                to: (from.0, tip),
                width: S::STEM_THICKNESS * space,
                ink,
                opacity: 1.0,
                round: true,
            }];
            let flag = match (flags, up) {
                (0, _) => None,
                (1, true) => Some(S::FLAG_8TH_UP),
                (1, false) => Some(S::FLAG_8TH_DOWN),
                (_, true) => Some(S::FLAG_16TH_UP),
                (_, false) => Some(S::FLAG_16TH_DOWN),
            };
            ops.extend(flag.map(|flag| glyph(flag, from.0, tip, space, ink)));
            ops
        };

        for note in &self.notes {
            let x = x_at(note.onset_ms);
            if !visible(x) {
                if x > width {
                    // By onset: nothing further is in sight.
                    break;
                }
                continue;
            }
            let (y, ink) = (y_of(note), ink_of(note));
            // A grace note is engraved smaller.
            let small = if note.grace { space * 0.7 } else { space };
            if under_the_line(note) {
                picture.moving.push(Op::Glow {
                    x,
                    y,
                    radius: small * 1.1,
                    ink,
                });
            }
            picture.moving.push(glyph(
                note.head,
                x - S::NOTEHEAD_WIDTH * small / 2.0,
                y,
                small,
                ink,
            ));
            picture.spots.add(
                Area::around(x, y, head_width * 1.5, space * 1.7),
                Symbol::Note {
                    pitch: note.pitch,
                    figure: note.figure,
                    dots: note.dots,
                    grace: note.grace,
                },
            );
            if let Some((sign, which)) = note.accidental {
                let left = x - head_width / 2.0 - space * ACCIDENTAL_OFFSET;
                picture.moving.push(glyph(sign, left, y, space, ink));
                picture.spots.add(
                    Area::of(left, y - space * 1.4, space * 1.3, space * 2.6),
                    Symbol::Accidental(which),
                );
            }
            // A whole note has no stem; a beamed one gets its stem with its beam;
            // a chord shares the stem of its first note.
            if note.beamed == Beamed::No && note.head != S::NOTEHEAD_WHOLE && !note.chord {
                picture
                    .moving
                    .extend(stem_and_flag(x, y, small, ink, note.flags, up(note)));
                if note.flags > 0 {
                    let (stem_x, stem_y) = anchor(x, y, small, up(note));
                    let tip = stem_y + if up(note) { -1.0 } else { 1.0 } * small * STEM;
                    picture.spots.add(
                        Area {
                            left: stem_x,
                            top: tip.min(stem_y) + if up(note) { 0.0 } else { small * STEM * 0.4 },
                            right: stem_x + space * 1.1,
                            bottom: tip.max(stem_y)
                                - if up(note) { small * STEM * 0.4 } else { 0.0 },
                        },
                        Symbol::Flag,
                    );
                }
            }
            for dot in 0..note.dots {
                picture.moving.push(glyph(
                    S::AUGMENTATION_DOT,
                    x + head_width / 2.0 + space * (0.3 + f64::from(dot) * 0.5),
                    y,
                    space,
                    ink,
                ));
            }
            if note.dots > 0 {
                picture.spots.add(
                    Area::of(
                        x + head_width / 2.0,
                        y - space * 0.6,
                        space * (0.4 + f64::from(note.dots) * 0.5),
                        space * 1.2,
                    ),
                    Symbol::Dot,
                );
            }
            // Ledger lines, from the staff out to the head.
            let (bottom, top) = (base_of(note.staff), base_of(note.staff) - 4.0 * space);
            let mut ledger = bottom + space;
            while ledger <= y + 0.5 {
                picture
                    .moving
                    .push(line((x - space, ledger), (x + space, ledger)));
                ledger += space;
            }
            let mut ledger = top - space;
            while ledger >= y - 0.5 {
                picture
                    .moving
                    .push(line((x - space, ledger), (x + space, ledger)));
                ledger -= space;
            }
            if y > bottom + space * 0.5 || y < top - space * 0.5 {
                let edge = if y > bottom { bottom } else { top };
                picture.spots.add(
                    Area {
                        left: x - space * 1.1,
                        top: edge.min(y),
                        right: x + space * 1.1,
                        bottom: edge.max(y),
                    },
                    Symbol::LedgerLine,
                );
            }
        }

        // 6) The rests, on the middle line of their staff.
        for rest in &self.rests {
            let x = x_at(rest.onset_ms);
            if !visible(x) {
                continue;
            }
            let y = base_of(rest.staff) - 2.0 * space;
            picture
                .moving
                .extend(centred(&[rest.glyph], x, y, Ink::Line));
            picture.spots.add(
                Area::around(x, y - space * 0.5, space * 1.6, space * 2.4),
                Symbol::Rest {
                    figure: rest.figure,
                },
            );
            for dot in 0..rest.dots {
                picture.moving.push(glyph(
                    S::AUGMENTATION_DOT,
                    x + head_width / 2.0 + space * (0.3 + f64::from(dot) * 0.5),
                    y,
                    space,
                    Ink::Line,
                ));
            }
        }

        // 7) The beams: one straight bar a stem away from the outermost head, on
        // the side the first stem points to.
        for group in &self.beams {
            let members: Vec<&RollNote> = group.iter().map(|&index| &self.notes[index]).collect();
            let points: Vec<(f64, f64)> = members
                .iter()
                .map(|note| (x_at(note.onset_ms), y_of(note)))
                .collect();
            if points.iter().all(|&(x, _)| !visible(x)) {
                continue;
            }
            let first = members[0];
            if members.len() < 2 {
                let (x, y) = points[0];
                picture.moving.extend(stem_and_flag(
                    x,
                    y,
                    space,
                    ink_of(first),
                    first.flags,
                    up(first),
                ));
                continue;
            }
            let up = up(first);
            let anchors: Vec<(f64, f64)> = points
                .iter()
                .map(|&(x, y)| anchor(x, y, space, up))
                .collect();
            let beam_y = if up {
                anchors.iter().map(|a| a.1).fold(f64::INFINITY, f64::min) - space * STEM
            } else {
                anchors
                    .iter()
                    .map(|a| a.1)
                    .fold(f64::NEG_INFINITY, f64::max)
                    + space * STEM
            };
            let stroke = |from: (f64, f64), to: (f64, f64), width: f64, round: bool| Op::Line {
                from,
                to,
                width,
                ink: Ink::Line,
                opacity: 0.75,
                round,
            };
            for &from in &anchors {
                picture.moving.push(stroke(
                    from,
                    (from.0, beam_y),
                    S::STEM_THICKNESS * space,
                    true,
                ));
            }
            let (left, right) = (anchors[0].0, anchors[anchors.len() - 1].0);
            let thick = S::BEAM_THICKNESS * space;
            picture
                .moving
                .push(stroke((left, beam_y), (right, beam_y), thick, false));
            // A second beam between two sixteenths, on the heads' side.
            let short = |note: &RollNote| note.duration_ms / self.quarter_ms <= 0.32;
            let offset = if up { 1.0 } else { -1.0 } * (S::BEAM_THICKNESS + 0.2) * space;
            for (pair, ends) in members.windows(2).zip(anchors.windows(2)) {
                if short(pair[0]) && short(pair[1]) {
                    picture.moving.push(stroke(
                        (ends[0].0, beam_y + offset),
                        (ends[1].0, beam_y + offset),
                        thick,
                        false,
                    ));
                }
            }
            picture.spots.add(
                Area {
                    left,
                    top: beam_y - space * 0.6,
                    right,
                    bottom: beam_y + space * 0.6,
                },
                Symbol::Beam,
            );
        }

        // 8) The ties: from the note prolonged to its continuation, on the side
        // away from the stem, arching higher the longer they are.
        for note in &self.notes {
            let Some(from) = note.tie_from_ms else {
                continue;
            };
            let (x1, x2) = (
                x_at(from) + head_width / 2.0,
                x_at(note.onset_ms) - head_width / 2.0,
            );
            if x2 < MARGIN - space || x1 > width - MARGIN + space {
                continue;
            }
            let y = y_of(note);
            let bow_up = !up(note);
            let side = if bow_up { -1.0 } else { 1.0 };
            let edge = y + side * space * 0.55;
            let bow = ((x2 - x1).abs() * 0.12).clamp(space, space * 2.6);
            picture.moving.push(Op::Arc {
                from: (x1, edge),
                control: ((x1 + x2) / 2.0, edge + side * bow),
                to: (x2, edge),
                width: S::STEM_THICKNESS * space,
                ink: Ink::Line,
                opacity: 0.55,
            });
            let (above, below) = if bow_up { (1.6, 0.4) } else { (0.4, 1.6) };
            picture.spots.add(
                Area {
                    left: x1.min(x2),
                    top: y - space * above,
                    right: x1.max(x2),
                    bottom: y + space * below,
                },
                Symbol::Tie,
            );
        }
        picture
    }
}

/// The tightest spacing between two onsets of one staff that the piece commonly
/// has: the fifth percentile, so that one ornament does not decide for all.
fn onset_gap(notes: &[RollNote]) -> Option<f64> {
    let mut gaps = Vec::new();
    for staff in [1, 2] {
        let mut onsets: Vec<f64> = notes
            .iter()
            .filter(|note| note.tie_from_ms.is_none() && note.staff.min(2) == staff)
            .map(|note| note.onset_ms)
            .collect();
        onsets.sort_by(f64::total_cmp);
        onsets.dedup();
        gaps.extend(onsets.windows(2).map(|pair| pair[1] - pair[0]));
    }
    gaps.sort_by(f64::total_cmp);
    let at = ((gaps.len().checked_sub(1)?) as f64 * 0.05).round() as usize;
    gaps.get(at).copied()
}

/// How long a bar of the piece usually is: the median.
fn usual_measure(starts: &[f64], end_ms: f64) -> Option<f64> {
    if starts.len() < 2 {
        return None;
    }
    let mut spans: Vec<f64> = starts
        .windows(2)
        .map(|pair| pair[1] - pair[0])
        .chain(starts.last().map(|last| end_ms - last))
        .filter(|&span| span > 0.0)
        .collect();
    spans.sort_by(f64::total_cmp);
    spans.get(spans.len() / 2).copied()
}

#[cfg(test)]
mod tests {
    use music_ui_paint::samples;

    use super::*;
    use crate::Score;

    fn roll(bytes: &[u8], hands: Hands) -> Roll {
        Score::parse(bytes)
            .expect("the sample parses")
            .for_hands(hands)
            .roll()
    }

    fn frame(elapsed_ms: f64, held: &[u8]) -> Frame<'_> {
        Frame {
            width: 1000.0,
            height: 420.0,
            elapsed_ms,
            held,
            scale: 1.0,
        }
    }

    fn staff_lines(picture: &Picture) -> usize {
        picture
            .fixed
            .iter()
            .filter(|op| matches!(op, Op::Line { ink: Ink::Line, from, to, .. } if from.1 == to.1))
            .count()
    }

    fn glyphs(ops: &[Op], which: char) -> Vec<(f64, f64, Ink)> {
        ops.iter()
            .filter_map(|op| match *op {
                Op::Glyph { ch, x, y, ink, .. } if ch == which => Some((x, y, ink)),
                _ => None,
            })
            .collect()
    }

    #[test]
    fn two_hands_get_two_staves_and_one_hand_one() {
        let both = roll(samples::ODE_TO_JOY, Hands::Both).draw(&frame(0.0, &[]));
        assert_eq!(staff_lines(&both), 10);
        assert_eq!(glyphs(&both.fixed, S::G_CLEF).len(), 1);
        assert_eq!(glyphs(&both.fixed, S::F_CLEF).len(), 1);
        // 4/4, on both staves.
        assert_eq!(glyphs(&both.fixed, '\u{E084}').len(), 4);

        let right = roll(samples::ODE_TO_JOY, Hands::Right).draw(&frame(0.0, &[]));
        assert_eq!(staff_lines(&right), 5);
        assert_eq!(glyphs(&right.fixed, S::F_CLEF).len(), 0);

        // The left hand alone keeps its own clef on the one staff.
        let left = roll(samples::ODE_TO_JOY, Hands::Left).draw(&frame(0.0, &[]));
        assert_eq!(staff_lines(&left), 5);
        assert_eq!(glyphs(&left.fixed, S::F_CLEF).len(), 1);
        assert_eq!(glyphs(&left.fixed, S::G_CLEF).len(), 0);
    }

    #[test]
    fn the_music_goes_by_from_right_to_left_under_the_line_of_now() {
        let roll = roll(samples::ODE_TO_JOY, Hands::Right);
        let first = roll.notes[0].clone();
        let at = |ms: f64, held: &[u8]| {
            let picture = roll.draw(&frame(ms, held));
            let heads = glyphs(&picture.moving, first.head);
            (heads[0], picture)
        };
        let now_x = 1000.0 * NOW_AT;
        let half_head = S::NOTEHEAD_WIDTH * STAFF_SPACE / 2.0;

        // A second early, the first note is to the right of the line, in its
        // hand's colour.
        let ((x, _, ink), _) = at(first.onset_ms - 1000.0, &[]);
        assert!(x + half_head > now_x + 50.0, "{x}");
        assert_eq!(ink, Ink::Hand(Hand::Right));

        // When it is due it is on the line, brighter, with a glow behind it…
        let ((x, y, ink), picture) = at(first.onset_ms, &[]);
        assert!((x + half_head - now_x).abs() < 1e-6);
        assert_eq!(ink, Ink::Now(Hand::Right));
        assert!(matches!(picture.moving[0], Op::Glow { .. }));
        // …and pressing there finds that very note.
        assert_eq!(
            picture.spots.at(now_x, y),
            Some(Symbol::Note {
                pitch: first.pitch,
                figure: first.figure,
                dots: first.dots,
                grace: false,
            })
        );

        // Its key down, it turns green.
        let ((_, _, ink), _) = at(first.onset_ms, &[first.pitch]);
        assert_eq!(ink, Ink::Correct);

        // Later it has gone under the clef: nothing of the music is drawn to the
        // left of the head's edge that is not clipped by it.
        let (_, later) = at(first.onset_ms + 3000.0, &[]);
        assert!(later.clip_left > 6.0 && later.clip_left < now_x);
    }

    #[test]
    fn a_score_s_beams_accidentals_and_rests_are_drawn_and_can_be_explained() {
        let minuet = roll(samples::MINUET_IN_G, Hands::Both);
        assert!(minuet.beams.iter().any(|group| group.len() >= 2));
        let mut symbols = Vec::new();
        let mut ms = 0.0;
        while ms < minuet.end_ms {
            let picture = minuet.draw(&frame(ms, &[]));
            symbols.extend(picture.spots.iter().map(|&(_, symbol)| symbol));
            ms += 700.0;
        }
        for wanted in [
            Symbol::Beam,
            Symbol::BarLine,
            Symbol::Clef(ClefSign::G),
            Symbol::Clef(ClefSign::F),
            Symbol::KeySignature(1),
            Symbol::TimeSignature {
                beats: 3,
                beat_type: 4,
            },
        ] {
            assert!(symbols.contains(&wanted), "{wanted:?}");
        }
        // G major: one sharp on each staff.
        let head = minuet.draw(&frame(0.0, &[]));
        assert_eq!(glyphs(&head.fixed, S::ACCIDENTAL_SHARP).len(), 2);

        let arabesque = roll(samples::ARABESQUE, Hands::Both);
        let mut seen = std::collections::HashSet::new();
        let mut ms = 0.0;
        while ms < arabesque.end_ms {
            for &(_, symbol) in arabesque.draw(&frame(ms, &[])).spots.iter() {
                seen.insert(std::mem::discriminant(&symbol));
            }
            ms += 900.0;
        }
        for wanted in [
            Symbol::Tie,
            Symbol::Dot,
            Symbol::LedgerLine,
            Symbol::Accidental(Accidental::Sharp),
            Symbol::Rest { figure: None },
        ] {
            assert!(
                seen.contains(&std::mem::discriminant(&wanted)),
                "{wanted:?}"
            );
        }
    }

    #[test]
    fn the_staff_always_fits_the_height_it_is_given() {
        // A phone on its side, a tablet, a tall window: the system and the
        // room its stems need stay inside.
        for (width, height) in [(700.0, 230.0), (1180.0, 600.0), (900.0, 1400.0)] {
            for (hands, lines) in [(Hands::Both, 10), (Hands::Right, 5)] {
                let picture = roll(samples::ODE_TO_JOY, hands).draw(&Frame {
                    width,
                    height,
                    elapsed_ms: 0.0,
                    held: &[],
                    scale: 1.0,
                });
                assert_eq!(staff_lines(&picture), lines);
                for op in &picture.fixed {
                    if let Op::Line { from, to, .. } = op {
                        assert!(from.1 >= 0.0 && to.1 <= height, "{op:?} in {height}");
                    }
                }
            }
        }
        // A larger score size shows less of the future at once.
        let roll = roll(samples::ODE_TO_JOY, Hands::Right);
        assert!(roll.window_ms(700.0, 12.0, 1.2) < roll.window_ms(700.0, 12.0, 0.85));
        assert!(roll.window_ms(700.0, 12.0, 1.0) <= LOOK_AHEAD_MS);
        // Too small to draw anything: nothing, rather than a panic.
        let nothing = roll.draw(&Frame {
            width: 60.0,
            height: 0.0,
            elapsed_ms: 0.0,
            held: &[],
            scale: 1.0,
        });
        assert_eq!(nothing, Picture::default());
        assert!(!roll.is_empty());
    }

    #[test]
    fn spacing_is_measured_on_the_piece() {
        assert_eq!(staff_space(420.0, true, 1.0), 12.0);
        assert_eq!(staff_space(100.0, true, 1.0), 100.0 / 19.2);
        assert_eq!(staff_space(20.0, false, 1.0), 3.0);
        assert_eq!(bottom_line((ClefSign::G, 2)), 30);
        assert_eq!(bottom_line((ClefSign::F, 4)), 18);
        assert_eq!(bottom_line((ClefSign::C, 3)), 24);
        assert_eq!(usual_measure(&[0.0, 2000.0, 4000.0], 5000.0), Some(2000.0));
        assert_eq!(usual_measure(&[0.0], 5000.0), None);
        assert_eq!(onset_gap(&[]), None);
        assert_eq!(default_clef(2), (ClefSign::F, 4));
        assert_eq!(degree('B'), 6);
    }
}
