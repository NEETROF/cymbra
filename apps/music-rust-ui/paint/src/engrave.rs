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

//! The engraving rules: a translation of the back office's `painter.ts` (design D4),
//! pitched scores only. Same constants, same order of operations, so the result can
//! be laid beside the back-office preview of the same file.
//!
//! Deliberately not drawn, exactly as in the reference: directions and dynamics,
//! lyrics, ties, slurs, tuplet numbers, and anything that moves.

use std::collections::HashMap;

use cymbra_musicxml_core::{
    BeamState, Clef, ClefSign, NoteEvent, RepeatMarks, ScoreDocument, StemDir, System,
};

use crate::font::Metrics;
use crate::smufl as S;
use crate::{GlyphRole, HeadMark, MeasureRect, PaintOp, Painted, Stroke};

/// One staff space, in points. Every dimension derives from it.
pub const STAFF_SPACE: f64 = 12.0;
const SP: f64 = STAFF_SPACE;

const STAFF_HEIGHT: f64 = 4.0 * SP;
/// Treble bottom line → bass top line.
const INTER_STAFF: f64 = 8.0 * SP;
const TOP_PAD: f64 = 5.0 * SP;
const BOTTOM_PAD: f64 = 4.5 * SP;
const SYSTEM_GAP: f64 = 3.0 * SP;
/// Stem length, in staff spaces.
const STEM_LEN: f64 = 3.5;

/// True when the document is percussion notation: a percussion clef on any staff, or
/// any note on the unpitched channel. Either signal alone is enough — a drum part
/// exported without its clef still carries unpitched notes.
pub fn is_percussion(doc: &ScoreDocument) -> bool {
    let percussion_clef = |c: &Clef| c.sign == ClefSign::Percussion;
    doc.attributes.clefs.iter().any(percussion_clef)
        || doc.measures.iter().any(|m| {
            m.clefs.iter().any(percussion_clef) || m.notes.iter().any(|n| n.unpitched.is_some())
        })
}

/// Turn laid-out geometry into a paint list sized to `width` — the same width handed
/// to `layout_systems`, so the line breaks match. `None` for a percussion document.
pub fn build(doc: &ScoreDocument, systems: &[System], width: f64) -> Option<Painted> {
    if is_percussion(doc) {
        return None;
    }
    let two_staff = doc.staves >= 2;
    let system_height = TOP_PAD
        + STAFF_HEIGHT
        + if two_staff {
            INTER_STAFF + STAFF_HEIGHT
        } else {
            0.0
        }
        + BOTTOM_PAD;

    if systems.is_empty() {
        return Some(Painted {
            width,
            height: system_height,
            ops: Vec::new(),
            measures: Vec::new(),
            heads: Vec::new(),
        });
    }

    let mut ctx = Ctx {
        ops: Vec::new(),
        measures: Vec::new(),
        heads: Vec::new(),
        at: (0, 0),
        doc,
        width,
        div_per_measure: divisions_per_measure(doc),
        two_staff,
        clef_at: compute_clef_at(doc),
        metrics: Metrics::bravura(),
    };

    let mut y = SYSTEM_GAP;
    for (i, system) in systems.iter().enumerate() {
        ctx.paint_system(system, y, i == 0);
        y += system_height + SYSTEM_GAP;
    }

    Some(Painted {
        width,
        height: systems.len() as f64 * (system_height + SYSTEM_GAP) + SYSTEM_GAP,
        ops: ctx.ops,
        measures: ctx.measures,
        heads: ctx.heads,
    })
}

fn divisions_per_measure(doc: &ScoreDocument) -> u32 {
    let a = &doc.attributes;
    let beat_type = if a.time.beat_type == 0 {
        4
    } else {
        a.time.beat_type
    };
    let per_measure = a.divisions * a.time.beats * 4 / beat_type;
    if per_measure > 0 {
        per_measure
    } else {
        a.divisions * 4
    }
}

/// Clef in effect per staff for each measure, honouring mid-piece clef changes.
fn compute_clef_at(doc: &ScoreDocument) -> Vec<HashMap<u32, Clef>> {
    let mut running: HashMap<u32, Clef> = HashMap::new();
    for c in &doc.attributes.clefs {
        running.insert(c.staff, c.clone());
    }
    doc.measures
        .iter()
        .map(|m| {
            for c in &m.clefs {
                running.insert(c.staff, c.clone());
            }
            running.clone()
        })
        .collect()
}

fn clef_for(clefs: &HashMap<u32, Clef>, staff: u32) -> Clef {
    clefs.get(&staff).cloned().unwrap_or(if staff >= 2 {
        Clef {
            staff: 2,
            sign: ClefSign::F,
            line: 4,
        }
    } else {
        Clef {
            staff: 1,
            sign: ClefSign::G,
            line: 2,
        }
    })
}

/// A note waiting for its stem (and perhaps its beam).
#[derive(Clone, Copy)]
struct StemNote<'a> {
    x: f64,
    y: f64,
    up: bool,
    note: &'a NoteEvent,
}

/// Open beam groups of one measure, keyed by (staff, voice) so beams never merge
/// notes of different voices. A list, not a map: at most a handful of entries, and
/// insertion order keeps the output deterministic.
type BeamGroups<'a> = Vec<((u32, u32), Vec<StemNote<'a>>)>;

/// The two staves' bottom-line positions for the system being painted.
#[derive(Clone, Copy)]
struct Staves {
    treble_bottom: f64,
    bass_bottom: f64,
}

struct Ctx<'a> {
    ops: Vec<PaintOp>,
    measures: Vec<MeasureRect>,
    heads: Vec<HeadMark>,
    /// The note being painted, as `(measure index, note index)` in the document.
    at: (u32, u32),
    doc: &'a ScoreDocument,
    width: f64,
    div_per_measure: u32,
    two_staff: bool,
    clef_at: Vec<HashMap<u32, Clef>>,
    metrics: Metrics,
}

impl<'a> Ctx<'a> {
    fn line(&mut self, x1: f64, y1: f64, x2: f64, y2: f64, stroke: Stroke) {
        self.ops.push(PaintOp::Line {
            x1,
            y1,
            x2,
            y2,
            stroke,
        });
    }

    /// A glyph whose origin's left edge is at `x`. `size` is in points per staff
    /// space; Bravura's em is four staff spaces.
    fn glyph(&mut self, ch: char, x: f64, y: f64, size: f64, role: GlyphRole) {
        self.ops.push(PaintOp::Glyph {
            ch,
            x,
            y,
            font_size: size * 4.0,
            role,
        });
    }

    /// A run of glyphs centred on `cx` — the reference's `text-anchor="middle"`,
    /// resolved here from the font's advance widths.
    fn glyphs_centred(&mut self, chars: &[char], cx: f64, y: f64, size: f64, role: GlyphRole) {
        let font_size = size * 4.0;
        let total: f64 = chars
            .iter()
            .map(|&c| self.metrics.advance_em(c) * font_size)
            .sum();
        let mut x = cx - total / 2.0;
        for &ch in chars {
            self.glyph(ch, x, y, size, role);
            x += self.metrics.advance_em(ch) * font_size;
        }
    }

    fn paint_system(&mut self, system: &System, y_top: f64, is_first: bool) {
        let Some(&first_idx) = system.measures.first() else {
            return;
        };
        let doc = self.doc;
        let treble_bottom = y_top + TOP_PAD + STAFF_HEIGHT;
        let bass_bottom = treble_bottom + INTER_STAFF + STAFF_HEIGHT;
        let staves = Staves {
            treble_bottom,
            bass_bottom,
        };
        let system_bottom = if self.two_staff {
            bass_bottom
        } else {
            treble_bottom
        };
        let system_top = treble_bottom - STAFF_HEIGHT;

        self.staff_lines(treble_bottom);
        if self.two_staff {
            self.staff_lines(bass_bottom);
        }
        // Left system bracket connecting the grand staff.
        self.line(1.2, system_top, 1.2, system_bottom, Stroke::Bracket);

        // Header: clef, key signature and (first system only) time signature.
        let header_clefs = self.clef_at[first_idx as usize].clone();
        self.clef(&clef_for(&header_clefs, 1), SP * 0.4, treble_bottom);
        if self.two_staff {
            self.clef(&clef_for(&header_clefs, 2), SP * 0.4, bass_bottom);
        }
        let mut hx = SP * 3.0;

        // The key in force at this system's first measure — so a piece that
        // modulates shows the right signature on every line, and a change at the
        // system boundary shows cancelling naturals then the new signature.
        let system_key = doc.measures[first_idx as usize].key_fifths;
        let previous_key = first_idx
            .checked_sub(1)
            .map(|i| doc.measures[i as usize].key_fifths)
            .filter(|&k| k != system_key);
        let key_width = self.header_key(hx, treble_bottom, previous_key, system_key, false);
        if self.two_staff {
            self.header_key(hx, bass_bottom, previous_key, system_key, true);
        }
        hx += key_width;

        if is_first {
            let time = &doc.attributes.time;
            let time_width = self.time_signature(hx, treble_bottom, time.beats, time.beat_type);
            if self.two_staff {
                self.time_signature(hx, bass_bottom, time.beats, time.beat_type);
            }
            hx += time_width;
        }
        let header_x = hx + SP * 0.6;

        // Justify measures to fill the line after the header.
        let total_min: f64 = system
            .measures
            .iter()
            .map(|&i| doc.measures[i as usize].min_width)
            .sum();
        let usable = self.width - header_x;
        let scale = if total_min > 0.0 {
            usable / total_min
        } else {
            1.0
        };

        let mut x = header_x;
        for (k, &idx) in system.measures.iter().enumerate() {
            let measure = &doc.measures[idx as usize];
            let m_width = measure.min_width * scale;
            self.line(
                x + m_width,
                system_top,
                x + m_width,
                system_bottom,
                Stroke::Bar,
            );
            self.repeat_marks(
                &measure.repeats,
                x,
                m_width,
                system_top,
                system_bottom,
                staves,
            );
            self.measures.push(MeasureRect {
                index: idx,
                x,
                width: m_width,
                top: system_top,
                bottom: system_bottom,
            });
            let previous_key_fifths = k
                .checked_sub(1)
                .map(|p| doc.measures[system.measures[p] as usize].key_fifths);
            self.paint_measure(idx, x, m_width, staves, previous_key_fifths);
            x += m_width;
        }
    }

    fn staff_lines(&mut self, bottom: f64) {
        for i in 0..5 {
            let y = bottom - f64::from(i) * SP;
            self.line(0.0, y, self.width, y, Stroke::Staff);
        }
    }

    fn clef(&mut self, clef: &Clef, x: f64, staff_bottom: f64) {
        let baseline_y = staff_bottom - f64::from(clef.line - 1) * SP;
        self.glyph(S::clef_glyph(clef.sign), x, baseline_y, SP, GlyphRole::Clef);
    }

    fn header_key(
        &mut self,
        x: f64,
        staff_bottom: f64,
        previous: Option<i32>,
        current: i32,
        is_bass: bool,
    ) -> f64 {
        match previous {
            Some(old) => self.key_change(x, staff_bottom, old, current, is_bass),
            None => self.key_signature(x, staff_bottom, current, is_bass),
        }
    }

    /// Returns the width consumed.
    fn key_signature(
        &mut self,
        x_start: f64,
        staff_bottom: f64,
        fifths: i32,
        is_bass: bool,
    ) -> f64 {
        if fifths == 0 {
            return 0.0;
        }
        let (steps, glyph) = if fifths > 0 {
            (S::SHARP_STEPS, S::ACCIDENTAL_SHARP)
        } else {
            (S::FLAT_STEPS, S::ACCIDENTAL_FLAT)
        };
        let count = fifths.unsigned_abs().min(7) as usize;
        let adv = 0.95;
        for (i, &raw_step) in steps.iter().take(count).enumerate() {
            let step = raw_step - if is_bass { 2 } else { 0 };
            self.glyph(
                glyph,
                x_start + i as f64 * adv * SP,
                staff_bottom - f64::from(step) * (SP / 2.0),
                SP,
                GlyphRole::KeySignature,
            );
        }
        count as f64 * adv * SP + SP * 0.4
    }

    /// A key change: a natural cancels every accidental that leaves the signature
    /// (on its old staff position), then the new signature follows. Returns the
    /// width consumed.
    fn key_change(
        &mut self,
        x_start: f64,
        staff_bottom: f64,
        old_fifths: i32,
        new_fifths: i32,
        is_bass: bool,
    ) -> f64 {
        let steps_of = |fifths: i32| {
            if fifths > 0 {
                S::SHARP_STEPS
            } else {
                S::FLAT_STEPS
            }
        };
        let old_count = old_fifths.unsigned_abs().min(7) as usize;
        let new_count = new_fifths.unsigned_abs().min(7) as usize;
        let same_kind = (old_fifths > 0) == (new_fifths > 0);
        let kept: Vec<i32> = if same_kind {
            steps_of(new_fifths)[..new_count].to_vec()
        } else {
            Vec::new()
        };

        let adv = 0.95;
        let mut x = x_start;
        for &step in steps_of(old_fifths).iter().take(old_count) {
            if kept.contains(&step) {
                continue;
            }
            let shifted = step - if is_bass { 2 } else { 0 };
            self.glyph(
                S::ACCIDENTAL_NATURAL,
                x,
                staff_bottom - f64::from(shifted) * (SP / 2.0),
                SP,
                GlyphRole::KeySignature,
            );
            x += adv * SP;
        }
        let new_width = self.key_signature(x, staff_bottom, new_fifths, is_bass);
        x - x_start + new_width
    }

    fn time_signature(
        &mut self,
        x_start: f64,
        staff_bottom: f64,
        beats: u32,
        beat_type: u32,
    ) -> f64 {
        let mid_y = staff_bottom - 2.0 * SP;
        let cx = x_start + SP * 0.9;
        let role = GlyphRole::TimeSignature;
        self.glyphs_centred(&S::time_sig_number(beats), cx, mid_y - SP, SP, role);
        self.glyphs_centred(&S::time_sig_number(beat_type), cx, mid_y + SP, SP, role);
        SP * 2.2
    }

    /// Repeat notation on one measure: repeat barlines (thick line + dots on the
    /// repeated side), the volta bracket and number, the measure-repeat sign and
    /// segno/coda.
    fn repeat_marks(
        &mut self,
        marks: &RepeatMarks,
        x: f64,
        m_width: f64,
        system_top: f64,
        system_bottom: f64,
        staves: Staves,
    ) {
        if marks.forward {
            let bx = x + SP * 0.18;
            self.line(bx, system_top, bx, system_bottom, Stroke::ThickBar);
            self.repeat_dots(x + SP * 0.95, staves);
        }
        if marks.backward_times > 0 {
            let bx = x + m_width - SP * 0.18;
            self.line(bx, system_top, bx, system_bottom, Stroke::ThickBar);
            self.repeat_dots(x + m_width - SP * 0.95, staves);
        }
        if !marks.ending_start.is_empty() || marks.ending_stop || marks.ending_discontinue {
            let y = system_top - SP * 1.6;
            self.line(x, y, x + m_width, y, Stroke::Bar);
            if !marks.ending_start.is_empty() {
                self.line(x, y, x, y + SP * 1.1, Stroke::Bar);
                let numbers: Vec<String> = marks.ending_start.iter().map(u32::to_string).collect();
                self.ops.push(PaintOp::Label {
                    text: format!("{}.", numbers.join(".")),
                    x: x + SP * 0.4,
                    y: y + SP * 1.1,
                    size: SP * 1.1,
                });
            }
            if marks.ending_stop {
                self.line(x + m_width, y, x + m_width, y + SP * 1.1, Stroke::Bar);
            }
        }
        if marks.measure_repeat_of.is_some() {
            let sign = if marks.measure_repeat_slashes >= 2 {
                S::REPEAT_2_BARS
            } else {
                S::REPEAT_1_BAR
            };
            let y = staves.treble_bottom - 2.0 * SP;
            self.glyphs_centred(&[sign], x + m_width / 2.0, y, SP, GlyphRole::RepeatSign);
        }
        if marks.segno || marks.coda {
            let sign = if marks.segno { S::SEGNO } else { S::CODA };
            let y = system_top - SP * 1.8;
            self.glyphs_centred(&[sign], x + SP * 1.2, y, SP * 1.1, GlyphRole::RepeatSign);
        }
    }

    fn repeat_dots(&mut self, cx: f64, staves: Staves) {
        // The reference keys this on the document's stave count, not on the route.
        let bases: &[f64] = if self.doc.staves >= 2 {
            &[staves.treble_bottom, staves.bass_bottom]
        } else {
            &[staves.treble_bottom]
        };
        for &base in bases {
            for dy in [1.5, 2.5] {
                self.ops.push(PaintOp::Dot {
                    cx,
                    cy: base - dy * SP,
                    r: SP * 0.22,
                });
            }
        }
    }

    fn paint_measure(
        &mut self,
        measure_idx: u32,
        measure_x: f64,
        measure_width: f64,
        staves: Staves,
        previous_key_fifths: Option<i32>,
    ) {
        let doc = self.doc;
        let measure = &doc.measures[measure_idx as usize];
        let clefs = self.clef_at[measure_idx as usize].clone();
        let mut beam_groups: BeamGroups<'a> = Vec::new();

        // A mid-system key change: cancelling naturals + the new signature at the
        // measure start, reserving space before the first note.
        let mut key_lead = 0.0;
        if let Some(previous) = previous_key_fifths.filter(|&k| k != measure.key_fifths) {
            let x = measure_x + SP * 0.3;
            key_lead =
                self.key_change(x, staves.treble_bottom, previous, measure.key_fifths, false);
            if self.two_staff {
                self.key_change(x, staves.bass_bottom, previous, measure.key_fifths, true);
            }
        }

        let div_per_measure = f64::from(self.div_per_measure);
        for (note_idx, note) in measure.notes.iter().enumerate() {
            self.at = (measure_idx, note_idx as u32);
            let frac = if div_per_measure > 0.0 {
                (f64::from(note.position_divisions) / div_per_measure).clamp(0.0, 1.0)
            } else {
                0.0
            };
            let mut x = measure_x + SP + key_lead + frac * (measure_width - key_lead - 2.4 * SP);
            // A grace note shares its principal's position (duration 0): offset it
            // left of the principal's column so the two heads do not overlap.
            if note.is_grace {
                x -= S::NOTEHEAD_WIDTH * SP * 1.4;
            }
            self.paint_note(note, x, staves, &clefs, &mut beam_groups);
        }
        // Any beam group left open at the barline (defensive).
        for (_, group) in beam_groups {
            self.beam_group(&group);
        }
    }

    fn paint_note(
        &mut self,
        note: &'a NoteEvent,
        x: f64,
        staves: Staves,
        clefs: &HashMap<u32, Clef>,
        beam_groups: &mut BeamGroups<'a>,
    ) {
        let is_bass = note.staff >= 2 && self.two_staff;
        let staff_bottom = if is_bass {
            staves.bass_bottom
        } else {
            staves.treble_bottom
        };
        let mid_y = staff_bottom - 2.0 * SP;

        if note.is_rest {
            self.glyphs_centred(&[S::rest_glyph(note)], x, mid_y, SP, GlyphRole::Rest);
            return;
        }
        let Some(pitch) = &note.pitch else {
            return;
        };

        let y = y_for_pitch(
            pitch.step,
            pitch.octave,
            staff_bottom,
            &clef_for(clefs, note.staff),
        );
        self.ledger_lines(x, y, staff_bottom);

        let head = S::head_glyph(note, self.doc.attributes.divisions);
        let head_left = x - (S::NOTEHEAD_WIDTH * SP) / 2.0;
        self.heads.push(HeadMark {
            measure: self.at.0,
            note: self.at.1,
            op: self.ops.len(),
            x,
            y,
        });
        self.glyph(head, head_left, y, SP, GlyphRole::NoteHead);

        if let Some(glyph) = note.accidental.as_deref().and_then(S::accidental_glyph) {
            self.glyph(glyph, head_left - SP * 1.5, y, SP, GlyphRole::Accidental);
        }
        for i in 0..note.dots {
            let dot_x = x + (S::NOTEHEAD_WIDTH * SP) / 2.0 + SP * (0.3 + f64::from(i) * 0.5);
            self.glyph(S::AUGMENTATION_DOT, dot_x, y, SP, GlyphRole::Dot);
        }

        self.queue_stem(note, x, y, head, y >= mid_y, beam_groups);
    }

    /// Stem and beam grouping. Chord members share the principal note's stem; whole
    /// notes have none. A lone stem (with its flag) is drawn at once; a beamed note
    /// joins its group, which is flushed on the group's `End` note. `fallback_up`
    /// is the direction when the file carries no explicit `<stem>`.
    fn queue_stem(
        &mut self,
        note: &'a NoteEvent,
        x: f64,
        y: f64,
        head: char,
        fallback_up: bool,
        beam_groups: &mut BeamGroups<'a>,
    ) {
        if head == S::NOTEHEAD_WHOLE || note.is_chord {
            return;
        }
        let up = note
            .stem
            .as_ref()
            .map_or(fallback_up, |s| *s == StemDir::Up);
        let stem = StemNote { x, y, up, note };

        if note.beams.is_empty() {
            self.stem_and_flag(stem);
            return;
        }
        let key = (note.staff, note.voice);
        let slot = match beam_groups.iter().position(|(k, _)| *k == key) {
            Some(slot) => slot,
            None => {
                beam_groups.push((key, Vec::new()));
                beam_groups.len() - 1
            }
        };
        beam_groups[slot].1.push(stem);
        if note.beams.contains(&BeamState::End) {
            let (_, group) = beam_groups.remove(slot);
            self.beam_group(&group);
        }
    }

    fn stem_and_flag(&mut self, n: StemNote<'_>) {
        let (ax, ay) = stem_anchor(n);
        let tip_y = if n.up {
            ay - STEM_LEN * SP
        } else {
            ay + STEM_LEN * SP
        };
        self.line(ax, ay, ax, tip_y, Stroke::Stem);
        if let Some(flag) = S::flag_glyph(n.note, n.up) {
            self.glyph(flag, ax, tip_y, SP, GlyphRole::Flag);
        }
    }

    fn beam_group(&mut self, group: &[StemNote<'_>]) {
        let (Some(first), Some(_)) = (group.first(), group.get(1)) else {
            if let Some(&only) = group.first() {
                self.stem_and_flag(only);
            }
            return;
        };
        let up = first.up;
        let anchors: Vec<(f64, f64)> = group.iter().map(|&n| stem_anchor(n)).collect();
        let ys = anchors.iter().map(|a| a.1);
        let beam_y = if up {
            ys.fold(f64::INFINITY, f64::min) - STEM_LEN * SP
        } else {
            ys.fold(f64::NEG_INFINITY, f64::max) + STEM_LEN * SP
        };
        for &(ax, ay) in &anchors {
            self.line(ax, ay, ax, beam_y, Stroke::Stem);
        }
        let first_x = anchors[0].0;
        let last_x = anchors[anchors.len() - 1].0;
        self.line(first_x, beam_y, last_x, beam_y, Stroke::Beam);

        // Secondary beam for consecutive 16th-or-shorter notes.
        let off = if up { 1.0 } else { -1.0 } * (S::BEAM_THICKNESS + 0.2) * SP;
        for i in 0..group.len() - 1 {
            if S::flag_count(group[i].note) >= 2 && S::flag_count(group[i + 1].note) >= 2 {
                let y = beam_y + off;
                self.line(anchors[i].0, y, anchors[i + 1].0, y, Stroke::Beam);
            }
        }
    }

    fn ledger_lines(&mut self, x: f64, y: f64, bottom_line_y: f64) {
        let top_line_y = bottom_line_y - STAFF_HEIGHT;
        let half = (S::NOTEHEAD_WIDTH * SP) / 2.0 + S::LEGER_LINE_EXTENSION * SP;
        let mut ly = bottom_line_y + SP;
        while ly <= y + 0.5 {
            self.line(x - half, ly, x + half, ly, Stroke::Ledger);
            ly += SP;
        }
        let mut ly = top_line_y - SP;
        while ly >= y - 0.5 {
            self.line(x - half, ly, x + half, ly, Stroke::Ledger);
            ly -= SP;
        }
    }
}

fn step_order(step: char) -> i32 {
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

fn y_for_pitch(step: char, octave: i32, bottom_line_y: f64, clef: &Clef) -> f64 {
    let diatonic = octave * 7 + step_order(step);
    bottom_line_y - f64::from(diatonic - clef_bottom_diatonic(clef)) * (SP / 2.0)
}

/// Diatonic value of the line a clef sits on (G→G4, F→F3, C→C4).
fn clef_ref_diatonic(sign: ClefSign) -> i32 {
    match sign {
        ClefSign::F => 3 * 7 + 3,
        ClefSign::C => 4 * 7,
        ClefSign::G | ClefSign::Percussion => 4 * 7 + 4,
    }
}

/// Diatonic value of the staff's bottom line under `clef` (each line is 2 steps).
fn clef_bottom_diatonic(clef: &Clef) -> i32 {
    clef_ref_diatonic(clef.sign) - (clef.line - 1) * 2
}

fn stem_anchor(n: StemNote<'_>) -> (f64, f64) {
    let base_x = n.x - (S::NOTEHEAD_WIDTH * SP) / 2.0;
    if n.up {
        (
            base_x + S::STEM_UP_ANCHOR_X * SP,
            n.y - S::STEM_UP_ANCHOR_Y * SP,
        )
    } else {
        (
            base_x + S::STEM_DOWN_ANCHOR_X * SP,
            n.y - S::STEM_DOWN_ANCHOR_Y * SP,
        )
    }
}

#[cfg(test)]
mod tests {
    use cymbra_musicxml_core::{decode_and_parse, layout_systems};

    use super::*;
    use crate::{paint_score, samples};

    /// Every head mark points at the note-head operation it describes, and there
    /// is one per head drawn — in text mode and, the indices holding, in outline mode.
    #[test]
    fn every_drawn_head_is_marked_with_its_note() {
        let painted = paint_score(samples::ODE_TO_JOY, 900.0).expect("paints");
        let heads = painted
            .ops
            .iter()
            .filter(|op| {
                matches!(
                    op,
                    PaintOp::Glyph {
                        role: GlyphRole::NoteHead,
                        ..
                    }
                )
            })
            .count();
        assert_eq!(painted.heads.len(), heads);
        for mark in &painted.heads {
            assert!(matches!(
                painted.ops[mark.op],
                PaintOp::Glyph {
                    role: GlyphRole::NoteHead,
                    ..
                }
            ));
            assert!(mark.x > 0.0 && mark.x < painted.width);
            assert!(mark.y > 0.0 && mark.y < painted.height);
        }
        let outlined = painted.clone().with_outlined_glyphs();
        assert_eq!(outlined.heads, painted.heads);
        for mark in &outlined.heads {
            assert!(matches!(
                outlined.ops[mark.op],
                PaintOp::Outline {
                    role: GlyphRole::NoteHead,
                    ..
                }
            ));
        }
    }

    const WIDTH: f64 = 900.0;

    fn parsed(bytes: &[u8]) -> (ScoreDocument, Vec<System>) {
        let doc = decode_and_parse(bytes).expect("bundled score parses");
        let systems = layout_systems(&doc, WIDTH);
        (doc, systems)
    }

    fn ode() -> (ScoreDocument, Vec<System>, Painted) {
        let (doc, systems) = parsed(samples::ODE_TO_JOY);
        let painted = build(&doc, &systems, WIDTH).expect("a pitched score");
        (doc, systems, painted)
    }

    fn lines(painted: &Painted, wanted: Stroke) -> usize {
        painted
            .ops
            .iter()
            .filter(|op| matches!(op, PaintOp::Line { stroke, .. } if *stroke == wanted))
            .count()
    }

    fn glyphs(painted: &Painted, wanted: GlyphRole) -> usize {
        painted
            .ops
            .iter()
            .filter(|op| matches!(op, PaintOp::Glyph { role, .. } if *role == wanted))
            .count()
    }

    fn notes(doc: &ScoreDocument) -> impl Iterator<Item = &NoteEvent> {
        doc.measures.iter().flat_map(|m| m.notes.iter())
    }

    fn pitch(step: char, octave: i32) -> Option<cymbra_musicxml_core::Pitch> {
        Some(cymbra_musicxml_core::Pitch {
            step,
            octave,
            alter: 0,
        })
    }

    #[test]
    fn ode_to_joy_is_a_grand_staff_of_sixteen_measures() {
        let (doc, systems, painted) = ode();
        assert_eq!(doc.staves, 2);
        assert_eq!(doc.measures.len(), 16);
        assert_eq!(painted.measures.len(), 16);
        assert!(systems.len() > 1, "16 measures wrap at {WIDTH} points");
        assert_eq!(painted.width, WIDTH);
    }

    #[test]
    fn every_staff_of_every_system_has_five_lines_and_a_clef() {
        let (doc, systems, painted) = ode();
        let staves = systems.len() * doc.staves as usize;
        assert_eq!(lines(&painted, Stroke::Staff), 5 * staves);
        assert_eq!(glyphs(&painted, GlyphRole::Clef), staves);
        assert_eq!(lines(&painted, Stroke::Bracket), systems.len());
    }

    #[test]
    fn the_time_signature_is_drawn_on_the_first_system_only() {
        let (doc, _, painted) = ode();
        let digits = doc.attributes.time.beats.to_string().len()
            + doc.attributes.time.beat_type.to_string().len();
        assert_eq!(
            glyphs(&painted, GlyphRole::TimeSignature),
            digits * doc.staves as usize
        );
    }

    #[test]
    fn every_measure_ends_with_a_barline_spanning_the_system() {
        let (doc, _, painted) = ode();
        assert_eq!(lines(&painted, Stroke::Bar), doc.measures.len());
        for rect in &painted.measures {
            assert!(rect.width > 0.0);
            assert!(rect.bottom - rect.top > STAFF_HEIGHT, "spans both staves");
        }
    }

    #[test]
    fn there_is_one_note_head_per_sounding_note_and_one_rest_per_rest() {
        let (doc, _, painted) = ode();
        let sounding = notes(&doc)
            .filter(|n| !n.is_rest && n.pitch.is_some())
            .count();
        let rests = notes(&doc).filter(|n| n.is_rest).count();
        assert!(sounding > 0);
        assert_eq!(glyphs(&painted, GlyphRole::NoteHead), sounding);
        assert_eq!(glyphs(&painted, GlyphRole::Rest), rests);
    }

    #[test]
    fn accidentals_and_dots_follow_the_document() {
        let (doc, _, painted) = ode();
        let accidentals = notes(&doc)
            .filter(|n| !n.is_rest && n.pitch.is_some())
            .filter(|n| {
                n.accidental
                    .as_deref()
                    .and_then(S::accidental_glyph)
                    .is_some()
            })
            .count();
        let dots: u32 = notes(&doc)
            .filter(|n| !n.is_rest && n.pitch.is_some())
            .map(|n| n.dots)
            .sum();
        assert_eq!(glyphs(&painted, GlyphRole::Accidental), accidentals);
        assert_eq!(glyphs(&painted, GlyphRole::Dot), dots as usize);
    }

    /// One primary beam per beam group the document closes — and none it does not.
    #[test]
    fn beams_appear_exactly_where_the_document_marks_them() {
        for bytes in [samples::ODE_TO_JOY, samples::MINUET_IN_G] {
            let (doc, systems) = parsed(bytes);
            let painted = build(&doc, &systems, WIDTH).expect("a pitched score");
            let closed_groups = notes(&doc)
                .filter(|n| !n.is_chord && n.beams.contains(&BeamState::End))
                .count();
            let secondary = lines(&painted, Stroke::Beam) - closed_groups;
            assert!(closed_groups > 0, "the sample has beams");
            // Secondary beams only ever join 16ths; neither sample has a beamed 16th pair.
            let beamed_16ths = notes(&doc)
                .filter(|n| !n.beams.is_empty() && S::flag_count(n) >= 2)
                .count();
            if beamed_16ths == 0 {
                assert_eq!(secondary, 0);
            }
        }
    }

    #[test]
    fn a_score_without_beams_draws_no_beam() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        for measure in &mut doc.measures {
            for note in &mut measure.notes {
                note.beams.clear();
            }
        }
        let painted = build(&doc, &systems, WIDTH).expect("a pitched score");
        assert_eq!(lines(&painted, Stroke::Beam), 0);
    }

    #[test]
    fn stems_are_drawn_for_every_stemmed_principal_note() {
        let (doc, _, painted) = ode();
        let divisions = doc.attributes.divisions;
        let stemmed = notes(&doc)
            .filter(|n| !n.is_rest && n.pitch.is_some() && !n.is_chord)
            .filter(|n| S::head_glyph(n, divisions) != S::NOTEHEAD_WHOLE)
            .count();
        assert_eq!(lines(&painted, Stroke::Stem), stemmed);
    }

    #[test]
    fn every_operation_lies_inside_the_content_bounds() {
        let (_, _, painted) = ode();
        // Justifying measures to the line accumulates a float error of ~1e-13 on
        // the last barline; a hundredth of a point is far below anything visible.
        let slack = 0.01;
        let inside = |x: f64, y: f64| {
            (-slack..=painted.width + slack).contains(&x)
                && (-slack..=painted.height + slack).contains(&y)
        };
        for op in &painted.ops {
            match op {
                PaintOp::Line { x1, y1, x2, y2, .. } => {
                    assert!(inside(*x1, *y1) && inside(*x2, *y2), "{op:?}");
                }
                PaintOp::Glyph {
                    x, y, font_size, ..
                } => {
                    assert!(inside(*x, *y), "{op:?}");
                    assert!(*font_size > 0.0);
                }
                PaintOp::Outline { .. } => unreachable!("text mode emits no outline"),
                PaintOp::Dot { cx, cy, r } => assert!(inside(*cx, *cy) && *r > 0.0, "{op:?}"),
                PaintOp::Label { x, y, .. } => assert!(inside(*x, *y), "{op:?}"),
            }
        }
    }

    #[test]
    fn the_same_bytes_give_the_same_list() {
        let first = paint_score(samples::ODE_TO_JOY, WIDTH).expect("paints");
        let second = paint_score(samples::ODE_TO_JOY, WIDTH).expect("paints");
        assert_eq!(first, second);
    }

    #[test]
    fn a_narrower_width_re_flows_into_more_systems() {
        // The engine caps a system at three measures however wide the line, so the
        // narrow case must be narrow enough to hold fewer than three.
        let wide = paint_score(samples::ODE_TO_JOY, 1400.0).expect("paints");
        let narrow = paint_score(samples::ODE_TO_JOY, 260.0).expect("paints");
        assert!(narrow.height > wide.height);
        assert_eq!(narrow.measures.len(), wide.measures.len());
    }

    #[test]
    fn the_larger_samples_build_without_panicking() {
        for bytes in [samples::MINUET_IN_G, samples::ARABESQUE] {
            let painted = paint_score(bytes, WIDTH).expect("paints");
            assert!(!painted.ops.is_empty());
            assert!(painted.height > 0.0);
        }
    }

    #[test]
    fn a_document_with_no_system_still_has_a_size() {
        let (doc, _) = parsed(samples::ODE_TO_JOY);
        let painted = build(&doc, &[], WIDTH).expect("a pitched score");
        assert!(painted.ops.is_empty());
        assert!(painted.height > 0.0);
    }

    #[test]
    fn percussion_is_detected_by_clef_or_by_unpitched_notes() {
        let (pitched, _) = parsed(samples::ODE_TO_JOY);
        assert!(!is_percussion(&pitched));
        let (drums, systems) = parsed(samples::ROCK_BASIQUE);
        assert!(is_percussion(&drums));
        assert!(build(&drums, &systems, WIDTH).is_none());
    }

    /// Middle C sits one ledger line below the treble staff and one above the bass.
    #[test]
    fn notes_are_placed_from_the_clef() {
        let treble = Clef {
            staff: 1,
            sign: ClefSign::G,
            line: 2,
        };
        let bass = Clef {
            staff: 2,
            sign: ClefSign::F,
            line: 4,
        };
        let alto = Clef {
            staff: 1,
            sign: ClefSign::C,
            line: 3,
        };
        let bottom = 100.0;
        // Treble: bottom line is E4, top line F5, middle C one line below.
        assert_eq!(y_for_pitch('E', 4, bottom, &treble), bottom);
        assert_eq!(y_for_pitch('F', 5, bottom, &treble), bottom - STAFF_HEIGHT);
        assert_eq!(y_for_pitch('C', 4, bottom, &treble), bottom + SP);
        // Bass: bottom line is G2, middle C one line above the top line.
        assert_eq!(y_for_pitch('G', 2, bottom, &bass), bottom);
        assert_eq!(
            y_for_pitch('C', 4, bottom, &bass),
            bottom - STAFF_HEIGHT - SP
        );
        // Alto: middle C on the middle line.
        assert_eq!(y_for_pitch('C', 4, bottom, &alto), bottom - 2.0 * SP);
    }

    #[test]
    fn ledger_lines_reach_out_to_the_note() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        let before = lines(
            &build(&doc, &systems, WIDTH).expect("paints"),
            Stroke::Ledger,
        );
        // Move the first treble note to A3 (two ledger lines below) …
        let note = doc.measures[0]
            .notes
            .iter_mut()
            .find(|n| n.staff == 1 && n.pitch.is_some())
            .expect("a treble note");
        let original = note.pitch.clone();
        note.pitch = pitch('A', 3);
        let low = lines(
            &build(&doc, &systems, WIDTH).expect("paints"),
            Stroke::Ledger,
        );
        // … then to C6 (two ledger lines above).
        let note = doc.measures[0]
            .notes
            .iter_mut()
            .find(|n| n.staff == 1 && n.pitch.is_some())
            .expect("a treble note");
        note.pitch = pitch('C', 6);
        let high = lines(
            &build(&doc, &systems, WIDTH).expect("paints"),
            Stroke::Ledger,
        );
        assert!(original.is_some());
        assert_eq!(low, high, "two ledger lines either side");
        assert!(low >= before);
    }

    #[test]
    fn a_key_signature_draws_its_accidentals_on_both_staves() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        for measure in &mut doc.measures {
            measure.key_fifths = 2;
        }
        let sharps = build(&doc, &systems, WIDTH).expect("paints");
        assert_eq!(
            glyphs(&sharps, GlyphRole::KeySignature),
            2 * doc.staves as usize * systems.len()
        );
        for measure in &mut doc.measures {
            measure.key_fifths = -3;
        }
        let flats = build(&doc, &systems, WIDTH).expect("paints");
        assert_eq!(
            glyphs(&flats, GlyphRole::KeySignature),
            3 * doc.staves as usize * systems.len()
        );
    }

    /// Two sharps → one flat mid-system: two cancelling naturals then the flat, on
    /// each staff, at the changing measure.
    #[test]
    fn a_key_change_cancels_the_old_signature() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        let second = systems[0].measures[1] as usize;
        for (i, measure) in doc.measures.iter_mut().enumerate() {
            measure.key_fifths = if i < second { 2 } else { -1 };
        }
        let painted = build(&doc, &systems, WIDTH).expect("paints");
        let naturals = painted
            .ops
            .iter()
            .filter(|op| matches!(op, PaintOp::Glyph { ch, .. } if *ch == S::ACCIDENTAL_NATURAL))
            .count();
        assert_eq!(naturals, 2 * doc.staves as usize);

        // Same kind, fewer accidentals: only the one that leaves is cancelled.
        for (i, measure) in doc.measures.iter_mut().enumerate() {
            measure.key_fifths = if i < second { 2 } else { 1 };
        }
        let painted = build(&doc, &systems, WIDTH).expect("paints");
        let naturals = painted
            .ops
            .iter()
            .filter(|op| matches!(op, PaintOp::Glyph { ch, .. } if *ch == S::ACCIDENTAL_NATURAL))
            .count();
        assert_eq!(naturals, doc.staves as usize);
    }

    #[test]
    fn repeat_notation_is_engraved() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        doc.measures[0].repeats.forward = true;
        doc.measures[1].repeats.backward_times = 2;
        doc.measures[1].repeats.ending_start = vec![1, 2];
        doc.measures[1].repeats.ending_stop = true;
        doc.measures[2].repeats.measure_repeat_of = Some(1);
        doc.measures[2].repeats.measure_repeat_slashes = 2;
        doc.measures[3].repeats.segno = true;
        let painted = build(&doc, &systems, WIDTH).expect("paints");

        assert_eq!(lines(&painted, Stroke::ThickBar), 2);
        let dots = painted
            .ops
            .iter()
            .filter(|op| matches!(op, PaintOp::Dot { .. }))
            .count();
        assert_eq!(dots, 2 * 2 * doc.staves as usize);
        assert!(
            painted
                .ops
                .iter()
                .any(|op| matches!(op, PaintOp::Label { text, .. } if text == "1.2."))
        );
        assert_eq!(glyphs(&painted, GlyphRole::RepeatSign), 2);
        // The volta's horizontal line and its two hooks, on top of the 16 barlines.
        assert_eq!(lines(&painted, Stroke::Bar), doc.measures.len() + 3);
    }

    #[test]
    fn an_unbeamed_eighth_carries_a_flag_and_a_lone_beamed_note_falls_back_to_one() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        for measure in &mut doc.measures {
            for note in &mut measure.notes {
                note.beams.clear();
            }
        }
        let eighths = notes(&doc)
            .filter(|n| !n.is_rest && !n.is_chord && n.pitch.is_some())
            .filter(|n| n.note_type.as_deref() == Some("eighth"))
            .count();
        assert!(eighths > 0, "the sample has eighth notes");
        let painted = build(&doc, &systems, WIDTH).expect("paints");
        assert_eq!(glyphs(&painted, GlyphRole::Flag), eighths);

        // A group opened but never closed is flushed at the barline as a flagged stem.
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        for measure in &mut doc.measures {
            for note in &mut measure.notes {
                note.beams.clear();
            }
        }
        let lone = doc
            .measures
            .iter_mut()
            .flat_map(|m| m.notes.iter_mut())
            .find(|n| n.note_type.as_deref() == Some("eighth") && n.pitch.is_some())
            .expect("an eighth note");
        lone.beams = vec![BeamState::Begin];
        let painted = build(&doc, &systems, WIDTH).expect("paints");
        assert_eq!(lines(&painted, Stroke::Beam), 0);
        assert_eq!(glyphs(&painted, GlyphRole::Flag), eighths);
    }

    #[test]
    fn sixteenths_get_a_secondary_beam() {
        let (mut doc, systems) = parsed(samples::ODE_TO_JOY);
        let primary = lines(&build(&doc, &systems, WIDTH).expect("paints"), Stroke::Beam);
        for note in doc.measures.iter_mut().flat_map(|m| m.notes.iter_mut()) {
            if !note.beams.is_empty() {
                note.note_type = Some("16th".to_owned());
            }
        }
        let with_secondary = lines(&build(&doc, &systems, WIDTH).expect("paints"), Stroke::Beam);
        assert!(with_secondary > primary);
    }

    #[test]
    fn divisions_per_measure_follow_the_time_signature() {
        let (mut doc, _) = parsed(samples::ODE_TO_JOY);
        doc.attributes.divisions = 4;
        doc.attributes.time.beats = 3;
        doc.attributes.time.beat_type = 4;
        assert_eq!(divisions_per_measure(&doc), 12);
        doc.attributes.time.beat_type = 0; // malformed → treated as /4
        assert_eq!(divisions_per_measure(&doc), 12);
        doc.attributes.time.beats = 0; // malformed → a 4/4 measure
        assert_eq!(divisions_per_measure(&doc), 16);
    }

    #[test]
    fn a_staff_without_a_declared_clef_defaults_by_position() {
        let none = HashMap::new();
        assert_eq!(clef_for(&none, 1).sign, ClefSign::G);
        assert_eq!(clef_for(&none, 2).sign, ClefSign::F);
    }
}
