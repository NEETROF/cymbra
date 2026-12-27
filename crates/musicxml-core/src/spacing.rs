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

//! The tightest readable spacing of a measure (change:
//! space-partition-symbols): one column per onset, each far enough from the
//! previous one for the glyphs engraved between them. The Partition painter
//! places notes, cursor and hit areas from these columns, and
//! [`crate::layout_systems`] keeps a line from holding more than fits.
//!
//! Distances are in **staff spaces**, measured between note-head centres. The
//! glyph extents mirror what `partition_painter.dart` draws.

use std::collections::{BTreeMap, BTreeSet};

use crate::model::{NotationMeasure, NoteEvent, OnsetColumn, ScoreDocument, StemDir};

/// Staff space (px) the pixel widths of this crate are expressed at.
pub(crate) const STAFF_SPACE: f64 = 12.0;

/// Half a note head.
const HEAD: f64 = 0.59;
/// Distance from a head's left edge to the left edge of its accidental.
const ACCIDENTAL: f64 = 1.5;
/// Extra shift of a grace note's centre, and half its (smaller) head.
const GRACE_SHIFT: f64 = 1.65;
const GRACE_HEAD: f64 = 0.41;
/// Room for the flag of an up-stemmed note: less than its full reach, because
/// it hangs above the next head.
const FLAG: f64 = 0.4;
/// Half the widest rest glyph.
const REST: f64 = 0.64;
/// Step of a percussion head pushed aside by another on the same spot.
const SHARED_HEAD_STEP: f64 = 1.3;
/// Clear space kept between two neighbouring glyphs.
const CLEAR: f64 = 0.25;
/// Least distance between onsets of the same staff, and of different staves.
const MIN_SAME_STAFF: f64 = 1.6;
const MIN_ANY_STAFF: f64 = 0.8;
/// First column from the opening bar line, and last one to the closing one.
const LEFT_INSET: f64 = 1.0;
pub(crate) const RIGHT_INSET: f64 = 1.4;
/// Reach of a repeat sign inside its bar.
const REPEAT_SIGN: f64 = 1.2;
/// Width of the small clef drawn for a change inside a bar.
const INNER_CLEF: f64 = 1.96;
/// Clear space between a clef written after the last note and the bar line.
const CLEF_TO_BAR_LINE: f64 = 0.4;

/// How far the glyphs of one onset reach on each side of the column.
#[derive(Clone, Copy, Default)]
struct Extent {
    left: f64,
    right: f64,
}

fn is_flagged(note: &NoteEvent) -> bool {
    note.beams.is_empty()
        && note.stem != Some(StemDir::Down)
        && matches!(
            note.note_type.as_deref(),
            Some("eighth" | "16th" | "32nd" | "64th")
        )
}

/// Extent of the notes sharing one onset on one staff.
fn extent_of(notes: &[&NoteEvent]) -> Extent {
    let mut e = Extent::default();
    for n in notes.iter().filter(|n| !n.is_grace) {
        let dots = if n.dots > 0 {
            0.2 + 0.5 * f64::from(n.dots)
        } else {
            0.0
        };
        if n.is_rest {
            e.left = e.left.max(REST);
            // The dots of a rest that is not engraved take no room.
            e.right = e.right.max(REST + if n.is_hidden { 0.0 } else { dots });
            continue;
        }
        let accidental = if n.accidental.is_some() {
            ACCIDENTAL
        } else {
            0.0
        };
        let flag = if is_flagged(n) { FLAG } else { 0.0 };
        e.left = e.left.max(HEAD + accidental);
        e.right = e.right.max(HEAD + dots.max(flag));
    }
    // Two percussion voices on the same spot: the second head steps right.
    let spots: Vec<_> = notes
        .iter()
        .filter_map(|n| n.unpitched.as_ref())
        .map(|u| (u.display_step, u.display_octave))
        .collect();
    if (1..spots.len()).any(|i| spots[..i].contains(&spots[i])) {
        e.right += SHARED_HEAD_STEP;
    }
    // A grace note stands left of the principal and of its accidental.
    for n in notes.iter().filter(|n| n.is_grace) {
        let own = if n.accidental.is_some() {
            ACCIDENTAL
        } else {
            0.0
        };
        let principal = if notes.iter().any(|p| !p.is_grace && p.accidental.is_some()) {
            ACCIDENTAL
        } else {
            0.0
        };
        e.left = e.left.max(principal + GRACE_SHIFT + GRACE_HEAD + own);
    }
    e
}

/// Length of a measure in divisions: its signature's, or its content's when
/// that runs longer.
fn length_of(m: &NotationMeasure, divisions: u32) -> u32 {
    let nominal = m.time.measure_divisions(divisions);
    let content = m
        .notes
        .iter()
        .map(|n| n.position_divisions.saturating_add(n.duration_divisions))
        .max()
        .unwrap_or(0);
    match nominal.max(content) {
        0 => divisions.max(1).saturating_mul(4),
        length => length,
    }
}

/// The onset columns of `m`, from its start to its end (always both present),
/// each at the smallest distance from the opening bar line that keeps every
/// glyph clear of its neighbours on the same staff.
pub(crate) fn onset_columns(m: &NotationMeasure, divisions: u32) -> Vec<OnsetColumn> {
    let mut onsets: BTreeMap<u32, BTreeMap<u32, Vec<&NoteEvent>>> = BTreeMap::new();
    onsets.entry(0).or_default();
    // A clef written inside the bar stands left of its own column, even where
    // no note starts; one written after the music stands before the bar line.
    let length = length_of(m, divisions);
    let mut clefs: BTreeSet<(u32, u32)> = BTreeSet::new();
    for c in m.clefs.iter().filter(|c| c.position_divisions > 0) {
        clefs.insert((c.position_divisions.min(length), c.staff));
        if c.position_divisions < length {
            onsets.entry(c.position_divisions).or_default();
        }
    }
    // A note that is not printed takes no room.
    for n in m.notes.iter().filter(|n| n.is_rest || !n.is_hidden) {
        onsets
            .entry(n.position_divisions)
            .or_default()
            .entry(n.staff)
            .or_default()
            .push(n);
    }

    let opening = if m.repeats.forward { REPEAT_SIGN } else { 0.0 };
    let closing = if m.repeats.backward_times > 0 {
        REPEAT_SIGN
    } else {
        0.0
    };
    // Right edge of the last column of each staff.
    let mut reached: BTreeMap<u32, (f64, f64)> = BTreeMap::new();
    let mut columns: Vec<OnsetColumn> = Vec::new();
    for (&position, staves) in &onsets {
        let mut x = columns
            .last()
            .map_or(LEFT_INSET, |c| c.min_x + MIN_ANY_STAFF);
        let mut extents: BTreeMap<u32, Extent> =
            staves.iter().map(|(&s, n)| (s, extent_of(n))).collect();
        if position < length {
            for &(_, staff) in clefs.range((position, 0)..=(position, u32::MAX)) {
                extents.entry(staff).or_default().left += CLEAR + INNER_CLEF;
            }
        }
        for (staff, e) in &extents {
            x = x.max(opening + e.left + CLEAR);
            if let Some(&(centre, right)) = reached.get(staff) {
                x = x.max(centre + MIN_SAME_STAFF).max(right + CLEAR + e.left);
            }
        }
        for (staff, e) in extents {
            reached.insert(staff, (x, x + e.right));
        }
        columns.push(OnsetColumn {
            position_divisions: position,
            min_x: x,
        });
    }

    let last = columns.last().expect("the measure start is a column");
    // Content that starts at the very end (zero-length notes) is its own end.
    if last.position_divisions < length {
        let right = reached.values().map(|&(_, r)| r).fold(0.0, f64::max);
        let mut end = (last.min_x + MIN_ANY_STAFF).max(right + CLEAR + closing - RIGHT_INSET);
        for (_, staff) in clefs.range((length, 0)..) {
            let right = reached.get(staff).map_or(0.0, |&(_, r)| r);
            let clef = CLEAR + INNER_CLEF + CLEF_TO_BAR_LINE;
            end = end.max(right + clef + closing - RIGHT_INSET);
        }
        columns.push(OnsetColumn {
            position_divisions: length,
            min_x: end,
        });
    }
    // Drop floating-point noise, so a stored document reads back identical.
    for c in &mut columns {
        c.min_x = (c.min_x * 1000.0).round() / 1000.0;
    }
    columns
}

/// Number of accidentals drawn when the key changes from `old` to `new`:
/// naturals for what leaves the signature, then the new signature.
fn key_change_accidentals(old: i32, new: i32) -> i32 {
    let kept = if old.signum() == new.signum() {
        old.abs().min(new.abs())
    } else {
        0
    };
    old.abs().min(7) - kept.min(7) + new.abs().min(7)
}

fn key_width(accidentals: i32) -> f64 {
    if accidentals == 0 {
        0.0
    } else {
        0.95 * f64::from(accidentals) + 0.4
    }
}

/// Room (px) the measure at `index` needs at least on its line: the header when
/// it opens the line, its clef or key change otherwise, and its own columns.
/// A `percussion` staff carries no key signature.
pub(crate) fn tightest_width(
    doc: &ScoreDocument,
    index: usize,
    opens_line: bool,
    percussion: bool,
) -> f64 {
    let m = &doc.measures[index];
    let Some(end) = m.columns.last() else {
        return 0.0;
    };
    let previous = index.checked_sub(1).map(|i| doc.measures[i].key_fifths);
    let changes_key = previous.is_some_and(|p| p != m.key_fifths);
    let key = if percussion {
        0.0
    } else if changes_key {
        key_width(key_change_accidentals(
            previous.unwrap_or_default(),
            m.key_fifths,
        ))
    } else if opens_line {
        key_width(m.key_fifths.abs().min(7))
    } else {
        0.0
    };
    let lead = if opens_line {
        let time = if index == 0 { 2.2 } else { 0.0 };
        3.0 + time + 0.6
    } else if m.clefs.iter().any(|c| c.position_divisions == 0) {
        2.6
    } else {
        0.0
    };
    (lead + key + end.min_x + RIGHT_INSET) * STAFF_SPACE
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{layout_systems, parse};

    fn score(attributes: &str, bars: &[String]) -> ScoreDocument {
        let measures: String = bars
            .iter()
            .enumerate()
            .map(|(i, bar)| {
                let attributes = if i == 0 { attributes } else { "" };
                format!("<measure number=\"{i}\">{attributes}{bar}</measure>")
            })
            .collect();
        parse(
            format!(
                "<score-partwise version=\"4.0\"><part-list><score-part id=\"P1\"/></part-list>\
                 <part id=\"P1\">{measures}</part></score-partwise>"
            )
            .as_bytes(),
        )
        .expect("valid score")
    }

    fn attributes(fifths: i32) -> String {
        format!(
            "<attributes><divisions>4</divisions><key><fifths>{fifths}</fifths></key>\
             <time><beats>4</beats><beat-type>4</beat-type></time><staves>2</staves></attributes>"
        )
    }

    fn note(staff: u32, duration: u32, extra: &str) -> String {
        format!(
            "<note><pitch><step>G</step><octave>4</octave></pitch><duration>{duration}</duration>\
             <voice>{staff}</voice>{extra}<staff>{staff}</staff></note>"
        )
    }

    /// Distance between the columns of a bar, in staff spaces.
    fn gaps(bar: &str) -> Vec<f64> {
        let doc = score(&attributes(0), &[bar.to_string()]);
        doc.measures[0]
            .columns
            .windows(2)
            .map(|w| w[1].min_x - w[0].min_x)
            .collect()
    }

    fn sixteenths(count: usize) -> String {
        note(1, 1, "<type>16th</type><stem>down</stem>").repeat(count)
    }

    #[test]
    fn an_accidental_widens_only_the_gap_it_stands_in() {
        let plain = gaps(&sixteenths(4));
        let sharp = gaps(&format!(
            "{}{}{}",
            sixteenths(2),
            note(
                1,
                1,
                "<type>16th</type><accidental>sharp</accidental><stem>down</stem>"
            ),
            sixteenths(1)
        ));
        assert!((plain[1] - MIN_SAME_STAFF).abs() < 1e-9);
        assert!(sharp[1] >= 2.0 * HEAD + ACCIDENTAL);
        assert!((sharp[0] - plain[0]).abs() < 1e-9);
        assert!((sharp[2] - plain[2]).abs() < 1e-9);
    }

    #[test]
    fn dots_and_flags_reserve_room_on_the_right() {
        let next = note(1, 1, "<type>16th</type><stem>down</stem>");
        let plain = gaps(&format!(
            "{}{next}",
            note(1, 3, "<type>eighth</type><stem>down</stem>")
        ))[0];
        let dotted = gaps(&format!(
            "{}{next}",
            note(1, 3, "<type>eighth</type><dot/><dot/><stem>down</stem>")
        ))[0];
        let flagged = gaps(&format!(
            "{}{next}",
            note(1, 3, "<type>eighth</type><stem>up</stem>")
        ))[0];
        assert!(dotted > plain);
        assert!(flagged >= 2.0 * HEAD + FLAG);
    }

    #[test]
    fn the_dots_of_a_rest_reserve_room_too() {
        let gap = |print: &str, dots: &str| {
            gaps(&format!(
                "<note{print}><rest/><duration>3</duration><voice>1</voice><type>eighth</type>{dots}<staff>1</staff></note>{}",
                note(1, 1, "<type>16th</type><stem>down</stem>")
            ))[0]
        };
        assert!(gap("", "<dot/>") >= REST + 0.7 + HEAD);
        assert!(gap("", "<dot/><dot/>") >= REST + 1.2 + HEAD);
        // One that is not printed takes the room it always did.
        let hidden = " print-object=\"no\"";
        assert_eq!(gap(hidden, "<dot/>"), gap("", ""));
    }

    #[test]
    fn notes_that_are_not_printed_take_no_room() {
        let long = note(1, 4, "<type>quarter</type>");
        let hidden = sixteenths(4).replace("<note>", "<note print-object=\"no\">");
        let doc = |bar: String| score(&attributes(0), &[bar]);
        let alone = doc(long.clone());
        let written_out = doc(format!(
            "{long}<backup><duration>4</duration></backup>{hidden}"
        ));
        assert_eq!(alone.measures[0].columns, written_out.measures[0].columns);
        assert_eq!(
            alone.measures[0].min_width,
            written_out.measures[0].min_width
        );
        assert_eq!(written_out.measures[0].notes.len(), 5);
    }

    #[test]
    fn an_accidental_ignores_the_notes_of_the_other_staff() {
        // Staff 1 plays at 0; staff 2 at 1, with a sharp.
        let bar = format!(
            "{}<backup><duration>4</duration></backup><forward><duration>1</duration></forward>{}",
            note(1, 4, "<type>quarter</type><stem>up</stem>"),
            note(
                2,
                3,
                "<type>quarter</type><accidental>sharp</accidental><stem>up</stem>"
            )
        );
        let doc = score(&attributes(0), &[bar]);
        let columns = &doc.measures[0].columns;
        // Only the bar line on its left holds the sharp back.
        assert!((columns[1].min_x - (HEAD + ACCIDENTAL + CLEAR)).abs() < 1e-9);
    }

    #[test]
    fn a_grace_note_stands_clear_of_the_bar_line_and_of_the_accidental() {
        let grace = "<note><grace/><pitch><step>A</step><octave>4</octave></pitch><voice>1</voice>\
                     <type>eighth</type><staff>1</staff></note>";
        let first = |principal: &str| {
            let doc = score(&attributes(0), &[format!("{grace}{principal}")]);
            doc.measures[0].columns[0].min_x
        };
        let plain = first(&note(1, 4, ""));
        let sharp = first(&note(1, 4, "<accidental>sharp</accidental>"));
        assert!(plain > GRACE_SHIFT + GRACE_HEAD);
        assert!((sharp - plain - ACCIDENTAL).abs() < 1e-9);
    }

    #[test]
    fn repeat_signs_and_shared_percussion_heads_get_room() {
        let bar = |left: &str, right: &str| {
            let doc = score(
                &attributes(0),
                &[format!("{left}{}{right}", note(1, 16, "<dot/><dot/>"))],
            );
            let columns = doc.measures[0].columns.clone();
            (columns[0].min_x, columns[1].min_x - columns[0].min_x)
        };
        let plain = bar("", "");
        let repeated = bar(
            "<barline location=\"left\"><repeat direction=\"forward\"/></barline>",
            "<barline location=\"right\"><repeat direction=\"backward\"/></barline>",
        );
        assert!(repeated.0 > plain.0);
        assert!(repeated.1 > plain.1);

        let stroke = |voice: u32| {
            format!(
                "<note><unpitched><display-step>C</display-step><display-octave>5</display-octave>\
                 </unpitched><duration>1</duration><voice>{voice}</voice><stem>down</stem></note>"
            )
        };
        let one = gaps(&stroke(1).repeat(2))[0];
        let shared = gaps(&format!(
            "{}<backup><duration>2</duration></backup>{}",
            stroke(1).repeat(2),
            stroke(2)
        ))[0];
        assert!(shared > one);
    }

    fn clef(sign: &str, line: u32) -> String {
        format!(
            "<attributes><clef number=\"1\"><sign>{sign}</sign><line>{line}</line></clef></attributes>"
        )
    }

    #[test]
    fn a_clef_inside_the_bar_widens_only_the_gap_it_stands_in() {
        let plain = gaps(&sixteenths(4));
        let bar = |next: &str| format!("{}{}{next}", sixteenths(2), clef("F", 4));
        let changed = gaps(&bar(&sixteenths(2)));
        assert!(changed[1] >= 2.0 * HEAD + INNER_CLEF + 2.0 * CLEAR - 1e-9);
        assert!((changed[0] - plain[0]).abs() < 1e-9);
        assert!((changed[2] - plain[2]).abs() < 1e-9);

        // The clef stands left of the accidental, not over it.
        let sharp = gaps(&bar(&note(1, 1, "<accidental>sharp</accidental>")));
        assert!((sharp[1] - changed[1] - ACCIDENTAL).abs() < 1e-9);
    }

    #[test]
    fn a_clef_where_no_note_starts_gets_its_own_column() {
        // Staff 1 holds a note from 0 to 8; its clef is written at 4.
        let bar = format!(
            "{}<backup><duration>4</duration></backup>{}<forward><duration>4</duration></forward>{}",
            note(1, 8, ""),
            clef("F", 4),
            note(1, 8, "")
        );
        let doc = score(&attributes(0), &[bar]);
        let columns = &doc.measures[0].columns;
        let positions: Vec<u32> = columns.iter().map(|c| c.position_divisions).collect();
        assert_eq!(positions, [0, 4, 8, 16]);
        assert!(columns[1].min_x - columns[0].min_x >= HEAD + INNER_CLEF);
    }

    #[test]
    fn a_clef_after_the_last_note_fits_before_the_bar_line() {
        let end = |tail: &str| {
            let doc = score(&attributes(0), &[format!("{}{tail}", note(1, 16, ""))]);
            let columns = doc.measures[0].columns.clone();
            assert_eq!(columns.len(), 2);
            columns[1].min_x - columns[0].min_x + RIGHT_INSET
        };
        let repeat = "<barline location=\"right\"><repeat direction=\"backward\"/></barline>";
        let changed = end(&clef("F", 4));
        assert!(changed >= HEAD + CLEAR + INNER_CLEF + CLEF_TO_BAR_LINE - 1e-3);
        let repeated = end(&format!("{}{repeat}", clef("F", 4)));
        assert!((repeated - changed - REPEAT_SIGN).abs() < 1e-3);
    }

    #[test]
    fn a_clef_inside_the_bar_takes_no_room_at_its_start() {
        let bar = |first: String, second: String| {
            let doc = score(&attributes(0), &[note(1, 16, ""), first + &second]);
            let end = doc.measures[1].columns.last().expect("a column").min_x;
            tightest_width(&doc, 1, false, false) - (end + RIGHT_INSET) * STAFF_SPACE
        };
        let half = note(1, 8, "");
        assert!(bar(half.clone() + &clef("F", 4), half.clone()).abs() < 1e-9);
        assert!(bar(clef("F", 4) + &half, half.clone()) > 0.0);
    }

    #[test]
    fn the_columns_run_from_the_start_of_the_bar_to_its_end() {
        let doc = score(
            &attributes(0),
            &[String::new(), note(1, 20, ""), note(1, 4, "")],
        );
        let ends: Vec<(u32, u32)> = doc
            .measures
            .iter()
            .map(|m| {
                let at = |c: Option<&OnsetColumn>| c.expect("a column").position_divisions;
                (at(m.columns.first()), at(m.columns.last()))
            })
            .collect();
        // Empty, longer than its signature, and shorter than it.
        assert_eq!(ends, [(0, 16), (0, 20), (0, 16)]);
    }

    /// Bars per line at `width`.
    fn lines(doc: &ScoreDocument, width: f64) -> Vec<usize> {
        layout_systems(doc, width)
            .iter()
            .map(|s| s.measures.len())
            .collect()
    }

    #[test]
    fn a_line_counts_its_header_and_the_room_of_its_symbols() {
        let sharps = note(
            1,
            1,
            "<type>16th</type><accidental>sharp</accidental><stem>down</stem>",
        );
        let plain = score(&attributes(0), &[sixteenths(16), sixteenths(16)]);
        let dense = score(&attributes(0), &[sharps.repeat(16), sharps.repeat(16)]);
        let width = plain.measures.iter().map(|m| m.min_width).sum::<f64>() + 1.0;
        assert_eq!(lines(&plain, width), [2]);
        assert_eq!(lines(&dense, width), [1, 1]);
    }

    #[test]
    fn a_modulation_counts_its_naturals() {
        assert_eq!(key_change_accidentals(3, 1), 3);
        assert_eq!(key_change_accidentals(2, -1), 3);
        assert_eq!(key_change_accidentals(0, 4), 4);
        assert_eq!(key_width(0), 0.0);

        let modulation = "<attributes><key><fifths>-7</fifths></key>\
                          <clef number=\"2\"><sign>G</sign><line>2</line></clef></attributes>";
        let doc = score(
            &attributes(7),
            &[note(1, 16, ""), format!("{modulation}{}", note(1, 16, ""))],
        );
        let plain = tightest_width(&doc, 1, false, true);
        assert!(tightest_width(&doc, 1, false, false) > plain);
        assert!(tightest_width(&doc, 1, true, false) > tightest_width(&doc, 1, true, true));
        assert!(tightest_width(&doc, 0, true, false) > tightest_width(&doc, 0, false, false));
    }
}
