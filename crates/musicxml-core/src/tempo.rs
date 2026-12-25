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

//! The tempos of a score: reading them, and turning positions into time.
//!
//! The *rules* (which mark counts, in which unit, which one wins) are applied
//! once, at parse time, into [`ScoreDocument::tempo_map`] and
//! [`ScoreDocument::main_tempo`]. [`Timeline`] then integrates that map over the
//! playback order; the app mirrors it in `state/tempo_timeline.dart`, and both are
//! asserted on the fixtures of `testdata/tempo/`.

use std::collections::BTreeMap;

use crate::model::{NotationMeasure, NoteEvent, ScoreDocument, TempoChange, TimeSignature};
use crate::playback::DEFAULT_BPM;

/// The fastest quarter-note rate taken seriously. Real files reach 999 for short
/// ornament effects; anything above is a typo, ignored rather than clamped.
const MAX_BPM: f64 = 1000.0;

/// `bpm` when it is a tempo that can be played: finite, positive, at most
/// [`MAX_BPM`].
pub(crate) fn usable(bpm: f64) -> Option<f64> {
    (bpm > 0.0 && bpm <= MAX_BPM).then_some(bpm)
}

/// A `<sound tempo>` attribute as a usable tempo.
pub(crate) fn parse_usable(text: &str) -> Option<f64> {
    text.trim().parse().ok().and_then(usable)
}

/// The number of a `<per-minute>`, which MusicXML types as free text: the text
/// itself when it is a number, else the first number in it (`"c. 72"`,
/// `"120-132"`).
pub(crate) fn first_number(text: &str) -> Option<f64> {
    let text = text.trim();
    if let Ok(v) = text.parse() {
        return Some(v);
    }
    let from = &text[text.find(|c: char| c.is_ascii_digit())?..];
    let mut end = 0;
    let mut seen_point = false;
    for (i, c) in from.char_indices() {
        if c.is_ascii_digit() {
            end = i + 1;
        } else if c == '.' && !seen_point {
            seen_point = true; // kept only if a digit follows
        } else {
            break;
        }
    }
    from[..end].parse().ok()
}

/// Length of a metronome mark's beat, in quarter notes. An absent or unknown
/// unit reads as a quarter.
pub(crate) fn beat_unit_quarters(unit: &str, dots: u32) -> f64 {
    let undotted = match unit {
        "maxima" => 32.0,
        "long" => 16.0,
        "breve" => 8.0,
        "whole" => 4.0,
        "half" => 2.0,
        "eighth" => 0.5,
        "16th" => 0.25,
        "32nd" => 0.125,
        "64th" => 0.0625,
        "128th" => 0.031_25,
        "256th" => 0.015_625,
        _ => 1.0,
    };
    // 1 dot = 1.5×, 2 dots = 1.75×, …
    undotted * (2.0 - 0.5_f64.powi(dots.min(8) as i32))
}

/// Order the tempos read from the file by written position, keeping the last one
/// in document order where several share a position, and dropping the entries that
/// repeat the tempo already in force.
pub(crate) fn resolve(mut read: Vec<TempoChange>) -> Vec<TempoChange> {
    let position = |t: &TempoChange| (t.measure_index, t.position_divisions);
    read.sort_by_key(position); // stable: document order survives within a position
    let mut map: Vec<TempoChange> = Vec::with_capacity(read.len());
    for t in read {
        if map.last().is_some_and(|p| position(p) == position(&t)) {
            map.pop();
        }
        if map.last().is_none_or(|p| p.quarter_bpm != t.quarter_bpm) {
            map.push(t);
        }
    }
    map
}

/// Length of a bar in divisions: what its signature says, or more when its notes
/// overrun it.
pub(crate) fn measure_span(time: &TimeSignature, notes: &[NoteEvent], divisions: u32) -> u32 {
    notes
        .iter()
        .map(|n| n.position_divisions + n.duration_divisions)
        .fold(time.measure_divisions(divisions), u32::max)
}

/// The stretches of constant tempo inside one written measure of `span`
/// divisions, as `(start position, quarter_bpm)`. The first starts at 0 with the
/// last tempo written at or before the barline — or the score's first one, for
/// the music before any mark. Empty when the map is.
fn tempos_in(
    map: &[TempoChange],
    measure_index: u32,
    span: u32,
) -> impl Iterator<Item = (u32, f64)> + '_ {
    let inside =
        map.partition_point(|t| (t.measure_index, t.position_divisions) <= (measure_index, 0));
    let opening = map
        .get(inside.saturating_sub(1))
        .map(|t| (0, t.quarter_bpm));
    opening.into_iter().chain(
        map[inside..]
            .iter()
            .take_while(move |t| t.measure_index == measure_index && t.position_divisions < span)
            .map(|t| (t.position_divisions, t.quarter_bpm)),
    )
}

/// The tempo, rounded to a whole number, covering the most written music — the
/// earliest on a tie. `None` when the score carries no usable tempo.
pub(crate) fn main_tempo(
    measures: &[NotationMeasure],
    map: &[TempoChange],
    divisions: u32,
) -> Option<u32> {
    // bpm → (divisions covered, order of first appearance)
    let mut cover: BTreeMap<u32, (u64, usize)> = BTreeMap::new();
    for m in measures {
        let sounding = m
            .repeats
            .measure_repeat_of
            .and_then(|i| measures.get(i as usize))
            .unwrap_or(m);
        let span = measure_span(&m.time, &sounding.notes, divisions.max(1));
        let mut tempos = tempos_in(map, m.index, span).peekable();
        while let Some((from, bpm)) = tempos.next() {
            let to = tempos.peek().map_or(span, |next| next.0);
            let order = cover.len();
            let entry = cover
                .entry((bpm.round() as u32).max(1))
                .or_insert((0, order));
            entry.0 += u64::from(to - from);
        }
    }
    cover
        .into_iter()
        .max_by_key(|(_, (covered, order))| (*covered, std::cmp::Reverse(*order)))
        .map(|(bpm, _)| bpm)
}

/// A stretch of the played music at one tempo.
#[derive(Debug, Clone, Copy)]
struct Segment {
    start_div: u32,
    start_ms: f64,
    quarter_ms: f64,
}

/// Positions of the played music (absolute divisions, repeats unrolled) → time.
///
/// Built bar by bar in playing order. Times stay in floating point — callers
/// round once, on output — and neighbouring stretches at the same tempo are one
/// segment, so a piece with a single tempo is a single multiplication.
pub(crate) struct Timeline<'a> {
    map: &'a [TempoChange],
    divisions: f64,
    segments: Vec<Segment>,
}

impl<'a> Timeline<'a> {
    pub(crate) fn new(document: &'a ScoreDocument) -> Self {
        Timeline {
            map: &document.tempo_map,
            divisions: f64::from(document.attributes.divisions.max(1)),
            segments: vec![],
        }
    }

    /// Append the played bar `written_index`, `span` divisions long, starting at
    /// `start_div`. A bar's tempo depends on where it is written, not on the pass.
    pub(crate) fn push_measure(&mut self, written_index: u32, start_div: u32, span: u32) {
        if self.map.is_empty() {
            self.push(start_div, f64::from(DEFAULT_BPM));
            return;
        }
        let map = self.map;
        for (position, bpm) in tempos_in(map, written_index, span) {
            self.push(start_div + position, bpm);
        }
    }

    fn push(&mut self, start_div: u32, bpm: f64) {
        let quarter_ms = 60000.0 / bpm;
        if self
            .segments
            .last()
            .is_some_and(|s| s.quarter_ms == quarter_ms)
        {
            return;
        }
        let start_ms = if self.segments.is_empty() {
            0.0
        } else {
            self.at(start_div)
        };
        self.segments.push(Segment {
            start_div,
            start_ms,
            quarter_ms,
        });
    }

    /// Index of the segment in force at `div`. At least one bar must be pushed.
    fn segment_at(&self, div: u32) -> usize {
        self.segments
            .partition_point(|s| s.start_div <= div)
            .saturating_sub(1)
    }

    /// Time (ms) of absolute position `div`.
    pub(crate) fn at(&self, div: u32) -> f64 {
        let s = &self.segments[self.segment_at(div)];
        s.start_ms + f64::from(div - s.start_div) * (s.quarter_ms / self.divisions)
    }

    /// Time (ms) between two positions, across every tempo in between.
    pub(crate) fn between(&self, from: u32, to: u32) -> f64 {
        let i = self.segment_at(from);
        match self.segments.get(i + 1) {
            Some(next) if next.start_div < to => self.at(to) - self.at(from),
            _ => f64::from(to - from) * (self.segments[i].quarter_ms / self.divisions),
        }
    }

    /// Length (ms) of a quarter note at `div`.
    pub(crate) fn quarter_ms_at(&self, div: u32) -> f64 {
        self.segments[self.segment_at(div)].quarter_ms
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{ScoreFacets, parse, schedule};

    /// One quarter-divided 4/4 score, one whole note per bar, with `inserts[i]`
    /// put at the start of bar `i`.
    fn score(inserts: &[&str]) -> ScoreDocument {
        let bars: String = inserts
            .iter()
            .enumerate()
            .map(|(i, insert)| {
                format!(
                    "<measure number=\"{}\">{insert}<note><pitch><step>C</step><octave>4</octave>\
                     </pitch><duration>4</duration><type>whole</type></note></measure>",
                    i + 1
                )
            })
            .collect();
        parse(
            format!(
                "<score-partwise><part-list><score-part id=\"P1\"/></part-list>\
                 <part id=\"P1\">{bars}</part></score-partwise>"
            )
            .as_bytes(),
        )
        .unwrap()
    }

    fn mark(unit: &str, dots: usize, per_minute: &str, sound: &str) -> String {
        format!(
            "<direction><direction-type><metronome><beat-unit>{unit}</beat-unit>{}\
             <per-minute>{per_minute}</per-minute></metronome></direction-type>{sound}</direction>",
            "<beat-unit-dot/>".repeat(dots)
        )
    }

    fn tempos(doc: &ScoreDocument) -> Vec<(u32, u32, f64)> {
        doc.tempo_map
            .iter()
            .map(|t| (t.measure_index, t.position_divisions, t.quarter_bpm))
            .collect()
    }

    fn only_tempo(insert: &str) -> Option<f64> {
        let map = score(&[insert]).tempo_map;
        assert!(map.len() <= 1, "{map:?}");
        map.first().map(|t| t.quarter_bpm)
    }

    #[test]
    fn a_mark_is_read_in_its_beat_unit() {
        assert_eq!(only_tempo(&mark("half", 0, "84", "")), Some(168.0));
        assert_eq!(only_tempo(&mark("quarter", 1, "60", "")), Some(90.0));
        assert_eq!(only_tempo(&mark("quarter", 2, "60", "")), Some(105.0));
        assert_eq!(only_tempo(&mark("eighth", 0, "120", "")), Some(60.0));
        assert_eq!(only_tempo(&mark("", 0, "72", "")), Some(72.0));
        for (unit, quarters) in [
            ("maxima", 32.0),
            ("long", 16.0),
            ("breve", 8.0),
            ("whole", 4.0),
            ("16th", 0.25),
            ("32nd", 0.125),
            ("64th", 0.0625),
            ("128th", 0.03125),
            ("256th", 0.015625),
        ] {
            assert_eq!(beat_unit_quarters(unit, 0), quarters, "{unit}");
        }
    }

    #[test]
    fn a_textual_mark_gives_its_first_number() {
        for (text, number) in [
            ("c. 72", Some(72.0)),
            ("c.72.5 env.", Some(72.5)),
            ("120-132", Some(120.0)),
            ("ca. 90.", Some(90.0)),
            (" 66 ", Some(66.0)),
            ("-5", Some(-5.0)),
            ("vivace", None),
            ("", None),
        ] {
            assert_eq!(first_number(text), number, "{text:?}");
        }
        assert_eq!(only_tempo(&mark("quarter", 0, "c. 72", "")), Some(72.0));
    }

    #[test]
    fn the_sound_tempo_wins_over_the_mark() {
        let both = mark("quarter", 0, "40", "<sound tempo=\"120\"/>");
        assert_eq!(only_tempo(&both), Some(120.0));
        // …and is read alone, inside a direction or directly under the measure.
        assert_eq!(
            only_tempo("<direction><sound tempo=\"132\"/></direction>"),
            Some(132.0)
        );
        assert_eq!(only_tempo("<sound tempo=\"132\"/>"), Some(132.0));
        // An unusable sound tempo is as good as none: the mark counts.
        let zero = mark("quarter", 0, "40", "<sound tempo=\"0\"/>");
        assert_eq!(only_tempo(&zero), Some(40.0));
    }

    #[test]
    fn unusable_values_are_ignored() {
        for bad in ["0", "-20", "1000.5", "fast", "NaN", "inf", ""] {
            let doc = score(&[
                "<sound tempo=\"100\"/>",
                &format!("<sound tempo=\"{bad}\"/>"),
            ]);
            assert_eq!(tempos(&doc), [(0, 0, 100.0)], "{bad:?}");
        }
        assert_eq!(only_tempo("<sound tempo=\"1000\"/>"), Some(1000.0));
    }

    #[test]
    fn the_last_tempo_at_a_position_wins_and_repeats_are_dropped() {
        let doc = score(&[
            "<sound tempo=\"80\"/><sound tempo=\"120\"/>",
            "<sound tempo=\"120\"/>",
            // Changed and changed back at one instant: nothing happens there.
            "<sound tempo=\"60\"/><sound tempo=\"120\"/>",
            // Written after a backup, i.e. out of order in the file.
            "<forward><duration>2</duration></forward><sound tempo=\"50\"/>\
             <backup><duration>2</duration></backup><sound tempo=\"70\"/>",
        ]);
        assert_eq!(tempos(&doc), [(0, 0, 120.0), (3, 0, 70.0), (3, 2, 50.0)]);
    }

    #[test]
    fn an_offset_moves_the_tempo_to_its_true_place() {
        let shifted = |offset: &str| {
            let doc = score(&[&format!(
                "<sound tempo=\"90\"/><forward><duration>4</duration></forward>\
                 <direction><direction-type><words>x</words></direction-type>{offset}\
                 <sound tempo=\"5\"/></direction>\
                 <backup><duration>4</duration></backup>"
            )]);
            // What is printed stays where the file puts it.
            assert_eq!(doc.measures[0].directions[0].position_divisions, 4);
            tempos(&doc)[1..].to_vec()
        };
        assert_eq!(shifted("<offset>-3</offset>"), [(0, 1, 5.0)]);
        assert_eq!(shifted("<offset sound=\"yes\">-1</offset>"), [(0, 3, 5.0)]);
        assert_eq!(shifted("<offset sound=\"no\">-3</offset>"), [(0, 4, 5.0)]);
        assert_eq!(shifted("<offset>x</offset>"), [(0, 4, 5.0)]);
        assert_eq!(shifted(""), [(0, 4, 5.0)]);
        // Never before its own bar.
        let doc = score(&[
            "<sound tempo=\"90\"/>",
            "<direction><offset>-9</offset><sound tempo=\"5\"/></direction>",
        ]);
        assert_eq!(tempos(&doc), [(0, 0, 90.0), (1, 0, 5.0)]);
        // An offset belongs to its own direction only.
        let doc = score(&[
            "<direction><offset>2</offset><sound tempo=\"90\"/></direction>\
             <direction><sound tempo=\"60\"/></direction>",
        ]);
        assert_eq!(tempos(&doc), [(0, 0, 60.0), (0, 2, 90.0)]);
    }

    #[test]
    fn only_the_first_part_is_read() {
        let doc = parse(
            br#"<score-partwise><part-list/>
            <part id="P1"><measure number="1"><sound tempo="100"/></measure></part>
            <part id="P2"><measure number="1"><sound tempo="50"/></measure></part>
            </score-partwise>"#,
        )
        .unwrap();
        assert_eq!(tempos(&doc), [(0, 0, 100.0)]);
    }

    #[test]
    fn music_before_the_first_tempo_uses_it() {
        let doc = score(&["", "<sound tempo=\"60\"/>", "<sound tempo=\"120\"/>"]);
        assert_eq!(schedule(&doc).measure_start_ms, [0, 4000, 8000]);
    }

    #[test]
    fn the_main_tempo_covers_the_most_music() {
        let mut bars = vec![""; 210];
        bars[0] = "<sound tempo=\"40\"/>";
        bars[10] = "<sound tempo=\"160\"/>";
        let doc = score(&bars);
        assert_eq!(doc.main_tempo, Some(160));
        assert_eq!(schedule(&doc).bpm, 160);
        assert_eq!(ScoreFacets::from_document(&doc).tempo_bpm, Some(160));
        // A first bar at 40 lasts 6 s, a later one at 160 only 1.5 s: it is the
        // written length that counts, not the time.
        assert_eq!(
            score(&["<sound tempo=\"40\"/>", "<sound tempo=\"160\"/>", ""]).main_tempo,
            Some(160)
        );
    }

    #[test]
    fn main_tempo_ties_rounding_and_absence() {
        let tie = score(&["<sound tempo=\"100\"/>", "<sound tempo=\"60\"/>"]);
        assert_eq!(tie.main_tempo, Some(100));
        // 99.8 and 100.2 are the same tempo to a reader.
        let grouped = score(&[
            "<sound tempo=\"99.8\"/>",
            "<sound tempo=\"60\"/>",
            "<sound tempo=\"100.2\"/>",
        ]);
        assert_eq!(grouped.main_tempo, Some(100));
        assert_eq!(score(&["<sound tempo=\"0.2\"/>"]).main_tempo, Some(1));
        let none = score(&["", ""]);
        assert_eq!(none.main_tempo, None);
        assert_eq!(ScoreFacets::from_document(&none).tempo_bpm, None);
        assert_eq!(schedule(&none).bpm, DEFAULT_BPM);
        assert_eq!(schedule(&none).song_end_ms, 5333);
    }

    #[test]
    fn many_small_steps_do_not_drift() {
        // 300 bars, each at its own tempo; every bar lasts 240 000 / bpm ms.
        let marks: Vec<String> = (0..300)
            .map(|i| format!("<sound tempo=\"{}\"/>", 60.0 + f64::from(i) / 7.0))
            .collect();
        let doc = score(&marks.iter().map(String::as_str).collect::<Vec<_>>());
        let exact: f64 = (0..300)
            .map(|i| 240_000.0 / (60.0 + f64::from(i) / 7.0))
            .sum();
        assert_eq!(schedule(&doc).song_end_ms, exact.round() as u32);
    }
}
