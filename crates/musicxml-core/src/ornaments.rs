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

//! Which notes an ornament sign asks for: the written one and its neighbours,
//! spelled as a reader of the measure would spell them.

use std::collections::BTreeMap;

use crate::model::{NotationMeasure, NoteEvent, Ornament, OrnamentKind, Pitch};
use crate::pitch_alter::key_signature_alter;

/// A sign as the file gives it, before the notes around it are known.
#[derive(Debug, Clone, Copy)]
pub(crate) struct Sign {
    pub kind: OrnamentKind,
    /// Alteration written with the sign for the note above and the one below.
    pub above: Option<i32>,
    pub below: Option<i32>,
}

impl Sign {
    pub fn of(element: &[u8]) -> Option<Self> {
        let kind = match element {
            b"trill-mark" => OrnamentKind::Trill,
            // MusicXML calls "inverted" the mordent that goes up, and keeps
            // "mordent" for the one drawn with a stroke.
            b"inverted-mordent" => OrnamentKind::Mordent,
            b"mordent" => OrnamentKind::LowerMordent,
            b"turn" => OrnamentKind::Turn,
            _ => return None,
        };
        Some(Self {
            kind,
            above: None,
            below: None,
        })
    }

    /// Takes the accidental written with the sign. Only a turn has two sides.
    pub fn alter(&mut self, accidental: &str, below: bool) {
        let Some(alter) = alteration_of(accidental) else {
            return;
        };
        let below = match self.kind {
            OrnamentKind::Turn => below,
            OrnamentKind::LowerMordent => true,
            OrnamentKind::Trill | OrnamentKind::Mordent => false,
        };
        if below {
            self.below = Some(alter);
        } else {
            self.above = Some(alter);
        }
    }
}

fn alteration_of(accidental: &str) -> Option<i32> {
    Some(match accidental {
        "natural" => 0,
        "sharp" | "natural-sharp" => 1,
        "flat" | "natural-flat" => -1,
        "double-sharp" | "sharp-sharp" => 2,
        "flat-flat" | "double-flat" => -2,
        _ => return None,
    })
}

/// Gives their ornament to the notes that carry one of `signs`, keyed by measure
/// and note. Run once every pitch of the score is settled.
pub(crate) fn resolve(measures: &mut [NotationMeasure], signs: &BTreeMap<(u32, usize), Sign>) {
    for (&(measure, note), sign) in signs {
        let Some(m) = measures.get_mut(measure as usize) else {
            continue;
        };
        let note = top_of_chord(&m.notes, note);
        if let Some(ornament) = ornament_of(m, note, sign) {
            m.notes[note].ornament = Some(ornament);
        }
    }
}

/// A chord carries its signs on its first note, whichever it is, and they are
/// read on its highest one. A sign on another member is meant for that one.
fn top_of_chord(notes: &[NoteEvent], note: usize) -> usize {
    if notes[note].is_chord {
        return note;
    }
    let members = notes[note + 1..].iter().take_while(|n| n.is_chord).count();
    (note..=note + members)
        .rev()
        .filter(|&i| !notes[i].is_hidden)
        .max_by_key(|&i| notes[i].pitch.as_ref().map(crate::midi_of_pitch))
        .unwrap_or(note)
}

fn ornament_of(m: &NotationMeasure, note: usize, sign: &Sign) -> Option<Ornament> {
    let carrier = &m.notes[note];
    let pitch = carrier.pitch.as_ref()?;
    if carrier.is_hidden {
        return None;
    }
    let beside = |up: bool, written: Option<i32>| {
        let mut beside = neighbour_step(pitch, up);
        beside.alter = written.unwrap_or_else(|| alteration_in_force(m, carrier, &beside));
        beside
    };
    let above = || Some(beside(true, sign.above));
    let below = || Some(beside(false, sign.below));
    Some(match sign.kind {
        OrnamentKind::Trill | OrnamentKind::Mordent => Ornament {
            kind: sign.kind,
            above: above(),
            below: None,
        },
        OrnamentKind::LowerMordent => Ornament {
            kind: sign.kind,
            above: None,
            below: below(),
        },
        OrnamentKind::Turn => Ornament {
            kind: sign.kind,
            above: above(),
            below: below(),
        },
    })
}

fn neighbour_step(pitch: &Pitch, up: bool) -> Pitch {
    const STEPS: [char; 7] = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
    let here = STEPS.iter().position(|&s| s == pitch.step).unwrap_or(0) as i32;
    let there = here + if up { 1 } else { -1 };
    Pitch {
        step: STEPS[there.rem_euclid(7) as usize],
        octave: pitch.octave + there.div_euclid(7),
        alter: 0,
    }
}

/// The alteration a reader gives to `pitch` where `carrier` stands: that of the
/// last note printed on the same line or space since the bar line, or the key's.
fn alteration_in_force(m: &NotationMeasure, carrier: &NoteEvent, pitch: &Pitch) -> i32 {
    m.notes
        .iter()
        .filter(|n| {
            // A note held over the bar line keeps its accidental to itself.
            !n.is_hidden
                && !(n.tie_stop && n.accidental.is_none())
                && n.staff == carrier.staff
                && n.position_divisions <= carrier.position_divisions
        })
        .filter_map(|n| n.pitch.as_ref().map(|p| (n.position_divisions, p)))
        .filter(|(_, p)| p.step == pitch.step && p.octave == pitch.octave)
        .max_by_key(|(at, _)| *at)
        .map_or_else(
            || key_signature_alter(m.key_fifths, pitch.step),
            |(_, p)| p.alter,
        )
}

#[cfg(test)]
mod tests {
    use crate::{Ornament, OrnamentKind, parse};

    /// The ornaments of a 4/4 bar written with `divisions` 4, in document order.
    fn ornaments(fifths: i32, notes: &str) -> Vec<(String, Ornament)> {
        let doc = parse(
            format!(
                "<score-partwise><part-list><score-part id=\"P1\"/></part-list><part id=\"P1\">\
                 <measure number=\"1\"><attributes><divisions>4</divisions>\
                 <key><fifths>{fifths}</fifths></key></attributes>{notes}</measure></part></score-partwise>"
            )
            .as_bytes(),
        )
        .expect("valid score");
        doc.measures[0]
            .notes
            .iter()
            .filter_map(|n| {
                let carrier = name(n.pitch.as_ref()?);
                n.ornament.clone().map(|o| (carrier, o))
            })
            .collect()
    }

    fn name(p: &crate::Pitch) -> String {
        format!("{}{}{}", p.step, p.alter, p.octave)
    }

    fn names(o: &Ornament) -> (Option<String>, Option<String>) {
        (o.above.as_ref().map(name), o.below.as_ref().map(name))
    }

    fn note(step: &str, alter: i32, octave: i32, ornaments: &str) -> String {
        format!(
            "<note><pitch><step>{step}</step><alter>{alter}</alter><octave>{octave}</octave></pitch>\
             <duration>4</duration><voice>1</voice><notations><ornaments>{ornaments}</ornaments></notations></note>"
        )
    }

    #[test]
    fn each_sign_asks_for_its_neighbours_in_the_key() {
        let of = |sign: &str| {
            let found = ornaments(1, &note("E", 0, 5, sign));
            let o = &found[0].1;
            (o.kind, names(o))
        };
        let up = Some("F15".to_string());
        let down = Some("D05".to_string());
        assert_eq!(
            of("<trill-mark/>"),
            (OrnamentKind::Trill, (up.clone(), None))
        );
        assert_eq!(
            of("<inverted-mordent/>"),
            (OrnamentKind::Mordent, (up.clone(), None))
        );
        assert_eq!(
            of("<mordent/>"),
            (OrnamentKind::LowerMordent, (None, down.clone()))
        );
        assert_eq!(of("<turn/>"), (OrnamentKind::Turn, (up, down)));
        assert!(ornaments(1, &note("E", 0, 5, "<tremolo>3</tremolo>")).is_empty());
    }

    #[test]
    fn the_neighbour_crosses_the_octave() {
        let found = ornaments(0, &note("B", 0, 4, "<trill-mark/>"));
        assert_eq!(names(&found[0].1).0.as_deref(), Some("C05"));
        let found = ornaments(0, &note("C", 0, 5, "<mordent/>"));
        assert_eq!(names(&found[0].1).1.as_deref(), Some("B04"));
    }

    #[test]
    fn an_accidental_of_the_measure_goes_before_the_key() {
        let trill = note("C", 0, 5, "<trill-mark/>");
        let above = |notes: String| names(&ornaments(1, &notes).last().unwrap().1).0;
        let altered = note("D", -1, 5, "");
        assert_eq!(
            above(format!("{altered}{trill}")).as_deref(),
            Some("D-15"),
            "in force from the note on"
        );
        assert_eq!(above(format!("{trill}{altered}")).as_deref(), Some("D05"));
        assert_eq!(
            above(format!("{}{trill}", note("D", -1, 4, ""))).as_deref(),
            Some("D05"),
            "only at its own octave"
        );
        let hidden = altered.replace("<note>", "<note print-object=\"no\">");
        assert_eq!(above(format!("{hidden}{trill}")).as_deref(), Some("D05"));
        let held = altered.replace("<voice>", "<tie type=\"stop\"/><voice>");
        assert_eq!(above(format!("{held}{trill}")).as_deref(), Some("D05"));
    }

    #[test]
    fn the_accidental_written_with_the_sign_wins() {
        let mark = |side: &str, a: &str| {
            format!("<accidental-mark placement=\"{side}\">{a}</accidental-mark>")
        };
        let of = |signs: String| names(&ornaments(1, &note("E", 0, 5, &signs))[0].1);
        assert_eq!(
            of(format!("<trill-mark/>{}", mark("above", "natural")))
                .0
                .as_deref(),
            Some("F05")
        );
        assert_eq!(
            of(format!("<mordent/>{}", mark("above", "sharp")))
                .1
                .as_deref(),
            Some("D15")
        );
        assert_eq!(
            of(format!(
                "<turn/>{}{}",
                mark("above", "double-sharp"),
                mark("below", "flat")
            )),
            (Some("F25".into()), Some("D-15".into()))
        );
        assert_eq!(
            of(format!("<trill-mark/>{}", mark("above", "slash-flat")))
                .0
                .as_deref(),
            Some("F15"),
            "an accidental that names no semitone is left out"
        );
    }

    #[test]
    fn a_chord_is_ornamented_on_its_highest_note() {
        let member =
            |step: &str, sign: &str| note(step, 0, 5, sign).replacen("<note>", "<note><chord/>", 1);
        let found = ornaments(
            0,
            &format!("{}{}", note("C", 0, 5, "<trill-mark/>"), member("E", "")),
        );
        assert_eq!(found.len(), 1);
        assert_eq!(found[0].0, "E05");
        let found = ornaments(
            0,
            &format!(
                "{}{}{}",
                note("C", 0, 5, ""),
                member("E", "<trill-mark/>"),
                member("G", "")
            ),
        );
        assert_eq!(found[0].0, "E05");
    }

    #[test]
    fn a_chord_is_led_by_a_note_that_is_printed() {
        let first = note("C", 0, 5, "<trill-mark/>")
            .replace("<note>", "<note print-object=\"no\">")
            .replace(
                "</voice>",
                "</voice><stem>down</stem><beam number=\"1\">begin</beam>",
            );
        let doc = parse(
            format!(
                "<score-partwise><part-list><score-part id=\"P1\"/></part-list><part id=\"P1\">\
                 <measure number=\"1\">{first}{}</measure></part></score-partwise>",
                note("E", 0, 5, "").replace("<note>", "<note><chord/>")
            )
            .as_bytes(),
        )
        .expect("valid score");
        let [lead, hidden] = &doc.measures[0].notes[..] else {
            panic!("two notes");
        };
        assert!(!lead.is_chord && !lead.is_hidden);
        assert_eq!(lead.stem, Some(crate::StemDir::Down));
        assert_eq!(lead.beams, [crate::BeamState::Begin]);
        assert!(lead.ornament.is_some());
        assert!(hidden.is_chord && hidden.is_hidden);
    }

    #[test]
    fn a_hidden_note_carries_no_ornament() {
        let hidden =
            note("E", 0, 5, "<trill-mark/>").replace("<note>", "<note print-object=\"no\">");
        assert!(ornaments(0, &hidden).is_empty());
    }

    #[test]
    fn the_prelude_in_e_minor_carries_its_five_signs() {
        const PRELUDE: &[u8] =
            include_bytes!("../../../apps/music/assets/scores/advanced/prelude_e_minor.musicxml");
        let doc = parse(PRELUDE).expect("valid score");
        let signs: Vec<_> = doc
            .measures
            .iter()
            .flat_map(|m| m.notes.iter().map(move |n| (m.index + 1, n)))
            .filter_map(|(bar, n)| {
                let o = n.ornament.as_ref()?;
                Some((bar, o.kind, name(n.pitch.as_ref()?), names(o).0?))
            })
            .collect();
        let expected = [
            (1, OrnamentKind::Mordent, "E05", "F15"),
            (10, OrnamentKind::Trill, "F15", "G05"),
            (12, OrnamentKind::Trill, "D05", "E05"),
            (14, OrnamentKind::Mordent, "C05", "D05"),
            (20, OrnamentKind::Trill, "D15", "E05"),
        ]
        .map(|(bar, kind, note, above)| (bar, kind, note.to_string(), above.to_string()));
        assert_eq!(signs, expected);
    }

    #[test]
    fn a_score_without_any_accidental_still_follows_its_key() {
        let bare = |step: &str, sign: &str| note(step, 0, 5, sign).replace("<alter>0</alter>", "");
        let found = ornaments(
            1,
            &format!("{}{}", bare("F", ""), bare("E", "<trill-mark/>")),
        );
        assert_eq!(names(&found[0].1).0.as_deref(), Some("F15"));
    }
}
