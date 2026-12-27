//! The opening notes of a score, reduced to one short line of text that a list
//! can carry and an app can draw without the file (change:
//! add-music-opening-notes).
//!
//! The text is a contract with installed apps. Its first token is the version:
//! an app shows its plain card for a version it does not know, so any change to
//! the grammar below needs a new number.
//!
//! ```text
//! 1 <clef> <key> <beats>/<beat type> <event> <event> …
//!
//! clef    G2 | F4 | C3 | …  sign and line; P for a percussion staff
//! key     fifths on the circle, negative for flats
//! event   |                 bar line
//!         &                 second drum voice, from the same starting point
//!         R                 rest filling the bar
//!         r/<value>         rest
//!         <note>/<value>    note; drum hits struck together are joined by +
//! note    <step><accidental><octave><head>
//!         accidental: # ## b bb n, only when it has to be engraved
//!         head: x cross, o cross with the open mark, nothing for the oval
//! value   0 (breve) 1 2 4 8 16 32 64 128, then dots, then ~<actual>:<normal>
//! ```
//!
//! The opening starts on the first note played: the silence before it is left out,
//! so its first bar may be shorter than the metre says.
//!
//! Example: `1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4`.

use std::collections::{BTreeMap, BTreeSet};

use crate::{
    Clef, ClefSign, HeadClass, InstrumentKind, NotationMeasure, NoteEvent, Pitch, ScoreDocument,
    instrument_of,
};

/// Version of the text, its first token.
pub const OPENING_VERSION: u32 = 1;
/// Bars kept from a pitched score. A drum score keeps one.
const MAX_BARS: usize = 3;
/// Notes and rests kept, drum voices together.
const MAX_EVENTS: usize = 24;

/// The opening notes of `doc`, or `None` when they cannot be told exactly: a
/// missing opening is better than a wrong one. Never panics.
pub fn opening_notes(doc: &ScoreDocument) -> Option<String> {
    if instrument_of(doc) == InstrumentKind::Percussion {
        drum_opening(doc)
    } else {
        pitched_opening(doc)
    }
}

/// A note or rest of the opening, at its onset within the bar.
struct Event {
    onset: u32,
    text: String,
}

impl Event {
    fn is_rest(&self) -> bool {
        self.text.starts_with(['r', 'R'])
    }
}

/// The notes a measure plays: its own, or those a `%` sign repeats.
fn notes_of<'a>(doc: &'a ScoreDocument, measure: &'a NotationMeasure) -> &'a [NoteEvent] {
    match measure.repeats.measure_repeat_of {
        Some(source) => doc
            .measures
            .get(source as usize)
            .map_or(&[], |m| m.notes.as_slice()),
        None => &measure.notes,
    }
}

/// The notes and rests that take time in the bar.
fn timed(notes: &[NoteEvent]) -> impl Iterator<Item = &NoteEvent> {
    notes
        .iter()
        .filter(|n| !n.is_grace && n.duration_divisions > 0)
}

/// The pitch a note is printed with, if it is printed.
fn printed_pitch(note: &NoteEvent) -> Option<&Pitch> {
    note.pitch.as_ref().filter(|_| !note.is_hidden)
}

/// Whether a drum hit is printed.
fn is_printed_hit(note: &NoteEvent) -> bool {
    note.unpitched.is_some() && !note.is_hidden
}

fn end_of(note: &NoteEvent) -> u32 {
    note.position_divisions
        .saturating_add(note.duration_divisions)
}

/// Where the bar's content ends, all staves together. A pick-up bar is short.
fn bar_length(notes: &[NoteEvent]) -> u32 {
    timed(notes).map(end_of).max().unwrap_or(0)
}

fn pitched_opening(doc: &ScoreDocument) -> Option<String> {
    let sounds_on = |m: &NotationMeasure, staff: Option<u32>| {
        timed(notes_of(doc, m))
            .any(|n| printed_pitch(n).is_some() && staff.is_none_or(|s| n.staff == s))
    };
    let start = doc.measures.iter().position(|m| sounds_on(m, None))?;
    let first = &doc.measures[start];
    let staff = if sounds_on(first, Some(1)) {
        1
    } else {
        timed(notes_of(doc, first))
            .filter(|n| printed_pitch(n).is_some())
            .map(|n| n.staff)
            .min()?
    };

    let mut events = Vec::new();
    let mut count = 0;
    for measure in doc.measures[start..].iter().take(MAX_BARS) {
        if measure.key_fifths != first.key_fifths || measure.time != first.time {
            break; // the header would no longer describe what follows
        }
        let mut bar = pitched_bar(doc, measure, staff)?;
        if count == 0 {
            let silence = bar.iter().take_while(|e| e.is_rest()).count();
            bar.drain(..silence);
        }
        if count == 0 && bar.len() > MAX_EVENTS {
            let cut = cut_onset(&[&bar], beat_divisions(doc, first));
            events.extend(
                bar.into_iter()
                    .take_while(|e| e.onset < cut)
                    .map(|e| e.text),
            );
            break;
        }
        if count + bar.len() > MAX_EVENTS {
            break;
        }
        if count > 0 {
            events.push("|".into());
        }
        count += bar.len();
        events.extend(bar.into_iter().map(|e| e.text));
    }
    Some(render(&clef_token(doc, start, staff), first, &events))
}

/// One bar of `staff` as a single line: the highest voice, the top note of each
/// chord, and another voice only where the highest one is silent.
fn pitched_bar(doc: &ScoreDocument, measure: &NotationMeasure, staff: u32) -> Option<Vec<Event>> {
    let all = notes_of(doc, measure);
    let length = bar_length(all);
    let on_staff: Vec<&NoteEvent> = timed(all).filter(|n| n.staff == staff).collect();
    let sounding: Vec<(&NoteEvent, &Pitch)> = on_staff
        .iter()
        .filter_map(|n| printed_pitch(n).map(|p| (*n, p)))
        .collect();
    let main = highest_voice(&sounding);

    let mut accidentals = Accidentals::new(measure.key_fifths);
    let mut events = Vec::new();
    let mut cursor = 0;
    while cursor < length {
        let next_main = sounding
            .iter()
            .filter(|(n, _)| Some(n.voice) == main && n.position_divisions > cursor)
            .map(|(n, _)| n.position_divisions)
            .min()
            .unwrap_or(length);
        let top = sounding
            .iter()
            .filter(|(n, _)| n.position_divisions == cursor)
            .filter(|(n, _)| Some(n.voice) == main || end_of(n) <= next_main)
            .max_by_key(|(n, p)| (Some(n.voice) == main, height(p)));
        if let Some((note, pitch)) = top {
            let text = format!(
                "{}{}{}/{}",
                step(pitch.step)?,
                accidentals.mark(pitch)?,
                octave(pitch.octave)?,
                value(note, doc.attributes.divisions)?
            );
            events.push(Event {
                onset: cursor,
                text,
            });
            cursor = end_of(note);
            continue;
        }
        let next = sounding
            .iter()
            .map(|(n, _)| n.position_divisions)
            .filter(|p| *p > cursor)
            .min()
            .unwrap_or(length);
        cursor = push_rest(
            &mut events,
            &on_staff,
            cursor,
            next,
            length,
            doc.attributes.divisions,
        )?;
    }
    Some(events)
}

fn highest_voice(sounding: &[(&NoteEvent, &Pitch)]) -> Option<u32> {
    let mut voices: BTreeMap<u32, (i32, i32)> = BTreeMap::new();
    for (note, pitch) in sounding {
        let (sum, count) = voices.entry(note.voice).or_default();
        *sum += height(pitch);
        *count += 1;
    }
    // On a tie the lowest voice number wins: it is the upper one by convention.
    voices
        .into_iter()
        .max_by_key(|(voice, (sum, count))| (sum * 100 / count, std::cmp::Reverse(*voice)))
        .map(|(voice, _)| voice)
}

fn drum_opening(doc: &ScoreDocument) -> Option<String> {
    let hit = |n: &&NoteEvent| is_printed_hit(n);
    let measure = doc
        .measures
        .iter()
        .find(|m| timed(notes_of(doc, m)).any(|n| hit(&n)))?;
    let all = notes_of(doc, measure);
    let length = bar_length(all);

    let mut voices: BTreeMap<u32, Vec<&NoteEvent>> = BTreeMap::new();
    for note in timed(all) {
        voices.entry(note.voice).or_default().push(note);
    }
    voices.retain(|_, notes| notes.iter().any(hit));
    if voices.len() > 2 {
        return None; // a third voice would have to be dropped
    }
    // Both voices start together, on the first hit of either.
    let start = timed(all).filter(hit).map(|n| n.position_divisions).min()?;
    let streams = voices
        .values()
        .map(|notes| drum_voice(notes, start, length, doc.attributes.divisions))
        .collect::<Option<Vec<_>>>()?;

    let total: usize = streams.iter().map(Vec::len).sum();
    let cut = if total > MAX_EVENTS {
        cut_onset(
            &streams.iter().collect::<Vec<_>>(),
            beat_divisions(doc, measure),
        )
    } else {
        length
    };
    let mut events = Vec::new();
    for (i, stream) in streams.into_iter().enumerate() {
        if i > 0 {
            events.push("&".into());
        }
        events.extend(
            stream
                .into_iter()
                .take_while(|e| e.onset < cut)
                .map(|e| e.text),
        );
    }
    Some(render("P", measure, &events))
}

fn drum_voice(notes: &[&NoteEvent], start: u32, length: u32, divisions: u32) -> Option<Vec<Event>> {
    let mut events = Vec::new();
    let mut cursor = start;
    while cursor < length {
        let struck: Vec<&NoteEvent> = notes
            .iter()
            .copied()
            .filter(|n| is_printed_hit(n) && n.position_divisions == cursor)
            .collect();
        if let Some(shortest) = struck.iter().min_by_key(|n| n.duration_divisions) {
            let mut hits = BTreeSet::new();
            for u in struck.iter().filter_map(|n| n.unpitched.as_ref()) {
                let head = match u.head_class {
                    HeadClass::Oval => "",
                    HeadClass::X => "x",
                    HeadClass::XOpen => "o",
                };
                let position = format!(
                    "{}{}{head}",
                    step(u.display_step)?,
                    octave(u.display_octave)?
                );
                hits.insert((degree(u.display_step, u.display_octave), position));
            }
            let hits: Vec<String> = hits.into_iter().map(|(_, text)| text).collect();
            events.push(Event {
                onset: cursor,
                text: format!("{}/{}", hits.join("+"), value(shortest, divisions)?),
            });
            cursor = end_of(shortest);
            continue;
        }
        let next = notes
            .iter()
            .filter(|n| is_printed_hit(n) && n.position_divisions > cursor)
            .map(|n| n.position_divisions)
            .min()
            .unwrap_or(length);
        cursor = push_rest(&mut events, notes, cursor, next, length, divisions)?;
    }
    Some(events)
}

/// Adds the silence from `cursor` to at most `next`, as written when a rest is
/// written there, and returns where it ends.
fn push_rest(
    events: &mut Vec<Event>,
    notes: &[&NoteEvent],
    cursor: u32,
    next: u32,
    length: u32,
    divisions: u32,
) -> Option<u32> {
    let mut push = |text: String| {
        events.push(Event {
            onset: cursor,
            text,
        })
    };
    if cursor == 0 && next == length {
        push("R".into());
        return Some(length);
    }
    let written = notes
        .iter()
        .find(|n| n.is_rest && n.position_divisions == cursor && end_of(n) <= next);
    if let Some(rest) = written {
        push(format!("r/{}", value(rest, divisions)?));
        return Some(end_of(rest));
    }
    // A gap the file leaves unwritten: the longest plain rest that fits.
    let gap = next - cursor;
    let (denominator, duration) = DENOMINATORS.iter().find_map(|d| {
        let whole = divisions.checked_mul(4)?;
        (whole % d == 0 && whole / d <= gap && whole / d > 0).then_some((d, whole / d))
    })?;
    push(format!("r/{denominator}"));
    Some(cursor + duration)
}

const DENOMINATORS: [u32; 8] = [1, 2, 4, 8, 16, 32, 64, 128];

/// The written value of a note: its type, or its duration when the file gives
/// no type. `None` when neither names a value that can be engraved.
fn value(note: &NoteEvent, divisions: u32) -> Option<String> {
    let (denominator, dots) = match note.note_type.as_deref() {
        Some(token) => (type_denominator(token)?, note.dots),
        None => plain_value(note.duration_divisions, divisions)?,
    };
    if dots > 3 {
        return None;
    }
    let mut text = denominator.to_string();
    text.extend(std::iter::repeat_n('.', dots as usize));
    if let Some(t) = &note.tuplet
        && t.actual != t.normal
    {
        text.push_str(&format!("~{}:{}", t.actual, t.normal));
    }
    Some(text)
}

fn type_denominator(token: &str) -> Option<u32> {
    Some(match token {
        "breve" => 0,
        "whole" => 1,
        "half" => 2,
        "quarter" => 4,
        "eighth" => 8,
        "16th" => 16,
        "32nd" => 32,
        "64th" => 64,
        "128th" => 128,
        _ => return None,
    })
}

fn plain_value(duration: u32, divisions: u32) -> Option<(u32, u32)> {
    let (duration, whole) = (u64::from(duration), u64::from(divisions) * 4);
    DENOMINATORS.iter().find_map(|&d| {
        (0..=2u32)
            .find(|dots| (duration * u64::from(d)) << dots == whole * ((2 << dots) - 1))
            .map(|dots| (d, dots))
    })
}

/// The beat of a measure in divisions: a dotted one in compound time.
fn beat_divisions(doc: &ScoreDocument, measure: &NotationMeasure) -> u32 {
    let time = &measure.time;
    let unit = doc.attributes.divisions.saturating_mul(4) / time.beat_type.max(1);
    let compound = time.beat_type >= 8 && time.beats > 3 && time.beats.is_multiple_of(3);
    (if compound { unit * 3 } else { unit }).max(1)
}

/// Where to cut a first bar that is too long: the last beat before which the
/// voices hold at most [`MAX_EVENTS`] events together, or the last onset that
/// fits when the very first beat holds more.
fn cut_onset(voices: &[&Vec<Event>], beat: u32) -> u32 {
    let mut onsets: Vec<u32> = voices
        .iter()
        .flat_map(|v| v.iter())
        .map(|e| e.onset)
        .collect();
    onsets.sort_unstable();
    let limit = onsets.get(MAX_EVENTS).copied().unwrap_or(u32::MAX);
    let on_beat = limit / beat * beat;
    // The opening may start late in its bar, after the last whole beat.
    if onsets.first().is_some_and(|first| on_beat > *first) {
        on_beat
    } else {
        limit
    }
}

fn render(clef: &str, first: &NotationMeasure, events: &[String]) -> String {
    format!(
        "{OPENING_VERSION} {clef} {} {}/{} {}",
        first.key_fifths,
        first.time.beats,
        first.time.beat_type,
        events.join(" ")
    )
}

/// The clef in force on `staff` when measure `start` begins.
fn clef_token(doc: &ScoreDocument, start: usize, staff: u32) -> String {
    let before = doc.measures[..start].iter().flat_map(|m| &m.clefs);
    let at_start = doc.measures[start]
        .clefs
        .iter()
        .filter(|c| c.position_divisions == 0);
    let clef: Option<&Clef> = doc
        .attributes
        .clefs
        .iter()
        .chain(before)
        .chain(at_start)
        .rfind(|c| c.staff == staff);
    match clef.map(|c| (c.sign, c.line)) {
        Some((ClefSign::G, line)) => format!("G{line}"),
        Some((ClefSign::F, line)) => format!("F{line}"),
        Some((ClefSign::C, line)) => format!("C{line}"),
        _ if staff == 1 => "G2".into(),
        _ => "F4".into(),
    }
}

/// The accidentals in force in one bar. They are worked out from the notes kept,
/// not copied from the file: an accidental may have been printed on a note the
/// reduction leaves out.
struct Accidentals {
    key_fifths: i32,
    altered: BTreeMap<i32, i32>,
}

impl Accidentals {
    fn new(key_fifths: i32) -> Self {
        Self {
            key_fifths,
            altered: BTreeMap::new(),
        }
    }

    /// The sign to engrave before `pitch`, empty when it is already in force.
    fn mark(&mut self, pitch: &Pitch) -> Option<&'static str> {
        let height = height(pitch);
        let in_force = self
            .altered
            .get(&height)
            .copied()
            .unwrap_or_else(|| key_alter(pitch.step, self.key_fifths));
        if in_force == pitch.alter {
            return Some("");
        }
        self.altered.insert(height, pitch.alter);
        Some(match pitch.alter {
            0 => "n",
            1 => "#",
            2 => "##",
            -1 => "b",
            -2 => "bb",
            _ => return None,
        })
    }
}

/// What the key signature does to a step, in semitones.
fn key_alter(step: char, fifths: i32) -> i32 {
    let Some(rank) = "FCGDAEB".find(step).map(|i| i as i32) else {
        return 0;
    };
    if fifths > rank {
        1
    } else if fifths < 0 && 6 - rank < -fifths {
        -1
    } else {
        0
    }
}

fn step(step: char) -> Option<char> {
    ('A'..='G').contains(&step).then_some(step)
}

fn octave(octave: i32) -> Option<i32> {
    (0..=9).contains(&octave).then_some(octave)
}

fn height(pitch: &Pitch) -> i32 {
    degree(pitch.step, pitch.octave)
}

/// Rank of a written position on an endless staff.
fn degree(step: char, octave: i32) -> i32 {
    octave * 7 + "CDEFGAB".find(step).map_or(0, |i| i as i32)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A one-part score, `divisions` 12 per quarter; `measures` in order.
    fn opening(attributes: &str, measures: &[String]) -> Option<String> {
        let bars: String = measures
            .iter()
            .enumerate()
            .map(|(i, m)| {
                let head = if i == 0 {
                    format!("<attributes><divisions>12</divisions>{attributes}</attributes>")
                } else {
                    String::new()
                };
                format!("<measure number=\"{}\">{head}{m}</measure>", i + 1)
            })
            .collect();
        let xml = format!(
            "<score-partwise><part-list><score-part id=\"P1\"/></part-list>\
             <part id=\"P1\">{bars}</part></score-partwise>"
        );
        opening_notes(&crate::parse(xml.as_bytes()).unwrap())
    }

    const FOUR_FOUR: &str = "<key><fifths>0</fifths></key>\
        <time><beats>4</beats><beat-type>4</beat-type></time>\
        <clef><sign>G</sign><line>2</line></clef>";
    const GRAND_STAFF: &str = "<key><fifths>0</fifths></key>\
        <time><beats>4</beats><beat-type>4</beat-type></time><staves>2</staves>\
        <clef number=\"1\"><sign>G</sign><line>2</line></clef>\
        <clef number=\"2\"><sign>F</sign><line>4</line></clef>";

    /// `what` is a pitch such as `C5` or `F5+1`, or `r`; `extra` comes after the
    /// duration, where voice, type, dots, tuplet and staff go.
    fn n(what: &str, duration: u32, extra: &str) -> String {
        let body = if what == "r" {
            "<rest/>".to_string()
        } else {
            let (position, alter) = what.split_once('+').unwrap_or((what, ""));
            let alter = if alter.is_empty() {
                String::new()
            } else {
                format!("<alter>{alter}</alter>")
            };
            format!(
                "<pitch><step>{}</step>{alter}<octave>{}</octave></pitch>",
                &position[..1],
                &position[1..]
            )
        };
        format!("<note>{body}<duration>{duration}</duration>{extra}</note>")
    }

    fn chord(what: &str, duration: u32) -> String {
        n(what, duration, "").replacen("<note>", "<note><chord/>", 1)
    }

    fn backup(duration: u32) -> String {
        format!("<backup><duration>{duration}</duration></backup>")
    }

    #[test]
    fn three_bars_with_bar_lines_then_stop() {
        let bar = [n("C5", 24, "<type>half</type>"), n("D5", 24, "")].concat();
        assert_eq!(
            opening(FOUR_FOUR, &vec![bar; 5]).unwrap(),
            "1 G2 0 4/4 C5/2 D5/2 | C5/2 D5/2 | C5/2 D5/2"
        );
    }

    #[test]
    fn a_pick_up_bar_stays_short() {
        let bars = [n("G4", 12, ""), n("C5", 48, "")];
        assert_eq!(opening(FOUR_FOUR, &bars).unwrap(), "1 G2 0 4/4 G4/4 | C5/1");
    }

    #[test]
    fn the_silence_before_the_first_note_is_left_out() {
        let bars = [
            n("r", 48, ""),
            n("r", 48, ""),
            [n("r", 24, "<type>half</type>"), n("E5", 24, "")].concat(),
            n("r", 48, ""),
        ];
        assert_eq!(opening(FOUR_FOUR, &bars).unwrap(), "1 G2 0 4/4 E5/2 | R");
    }

    #[test]
    fn notes_the_file_does_not_print_are_left_out() {
        let trill =
            |step| n(step, 24, "<voice>2</voice>").replace("<note>", "<note print-object=\"no\">");
        let bar = [
            n("C5", 48, "<voice>1</voice>"),
            backup(48),
            trill("D5"),
            trill("C5"),
        ]
        .concat();
        assert_eq!(opening(FOUR_FOUR, &[bar]).unwrap(), "1 G2 0 4/4 C5/1");
    }

    #[test]
    fn a_chord_gives_its_top_note() {
        let bar = [n("C4", 48, ""), chord("G4", 48), chord("E4", 48)].concat();
        assert_eq!(opening(FOUR_FOUR, &[bar]).unwrap(), "1 G2 0 4/4 G4/1");
    }

    #[test]
    fn the_left_hand_opens_when_it_starts_alone() {
        let left = n("C3", 48, "<staff>2</staff>");
        let bars = [
            [n("r", 48, "<staff>1</staff>"), backup(48), left.clone()].concat(),
            [n("C5", 48, "<staff>1</staff>"), backup(48), left].concat(),
        ];
        assert_eq!(
            opening(GRAND_STAFF, &bars).unwrap(),
            "1 F4 0 4/4 C3/1 | C3/1"
        );
    }

    #[test]
    fn a_lower_voice_only_fills_the_silences_of_the_upper_one() {
        let bar = [
            n("C6", 12, "<voice>1</voice>"),
            "<forward><duration>24</duration></forward>".to_string(),
            n("D6", 12, "<voice>1</voice>"),
            backup(48),
            n("E4", 12, "<voice>2</voice>"),
            n("F4", 12, "<voice>2</voice>"),
            // Overlaps the next note of the upper voice, so it stays out.
            n("G4", 24, "<voice>2</voice>"),
        ]
        .concat();
        assert_eq!(
            opening(FOUR_FOUR, &[bar]).unwrap(),
            "1 G2 0 4/4 C6/4 F4/4 r/4 D6/4"
        );
    }

    #[test]
    fn accidentals_follow_the_key_and_the_bar() {
        let attributes = FOUR_FOUR.replace("<fifths>0<", "<fifths>-2<");
        let bars = [
            [
                n("B4+-1", 12, ""),
                n("B4", 12, ""),
                n("B4", 12, ""),
                n("F5+1", 12, ""),
            ]
            .concat(),
            [n("B4+-1", 24, ""), n("F5+2", 12, ""), n("G4+-2", 12, "")].concat(),
        ];
        assert_eq!(
            opening(&attributes, &bars).unwrap(),
            "1 G2 -2 4/4 B4/4 Bn4/4 B4/4 F#5/4 | B4/2 F##5/4 Gbb4/4"
        );
    }

    #[test]
    fn key_signatures_alter_the_right_steps() {
        let altered = |fifths| -> String {
            "FCGDAEB"
                .chars()
                .filter(|s| key_alter(*s, fifths) != 0)
                .collect()
        };
        assert_eq!(altered(2), "FC");
        assert_eq!(altered(-3), "AEB");
        assert_eq!(altered(7), "FCGDAEB");
        assert_eq!(altered(-7), "FCGDAEB");
        assert_eq!(key_alter('?', 7), 0);
    }

    #[test]
    fn tuplets_and_dots_are_written_out() {
        let triplet = "<type>eighth</type><time-modification>\
            <actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification>";
        let bar = [
            n("C5", 4, triplet),
            n("r", 4, triplet),
            n("E5", 4, triplet),
            n("F5", 18, "<type>quarter</type><dot/>"),
            n("G5", 18, ""),
        ]
        .concat();
        assert_eq!(
            opening(FOUR_FOUR, &[bar]).unwrap(),
            "1 G2 0 4/4 C5/8~3:2 r/8~3:2 E5/8~3:2 F5/4. G5/4."
        );
    }

    #[test]
    fn a_dense_first_bar_is_cut_at_a_beat() {
        // 12 notes per beat, 48 in the bar.
        let bar = n("C5", 1, "<type>32nd</type>").repeat(48);
        let text = opening(FOUR_FOUR, &[bar.clone(), bar]).unwrap();
        assert_eq!(text.matches("C5/32").count(), 24);
        assert!(!text.contains('|'));

        // 9 per beat: two beats fit, not the 24 first notes.
        let beat = [
            n("C5", 4, "<type>16th</type>"),
            n("D5", 1, "<type>64th</type>").repeat(8),
        ]
        .concat();
        let text = opening(FOUR_FOUR, &[beat.repeat(4)]).unwrap();
        assert_eq!(text.matches('/').count() - 1, 18);
    }

    #[test]
    fn a_first_beat_that_is_too_long_is_still_bounded() {
        let bar = n("C5", 1, "<type>64th</type>").repeat(30);
        let attributes = FOUR_FOUR
            .replace("<beats>4<", "<beats>1<")
            .replace("<beat-type>4<", "<beat-type>1<");
        let text = opening(&attributes, &[bar]).unwrap();
        assert_eq!(text.matches("C5/64").count(), MAX_EVENTS);
    }

    #[test]
    fn a_later_bar_that_does_not_fit_is_left_out_whole() {
        let bar = n("C5", 3, "<type>16th</type>").repeat(16);
        let text = opening(FOUR_FOUR, &[bar.clone(), bar]).unwrap();
        assert_eq!(text.matches("C5/16").count(), 16);
    }

    #[test]
    fn the_opening_stops_where_the_key_or_metre_changes() {
        let bars = [
            n("C5", 48, ""),
            format!(
                "<attributes><time><beats>3</beats><beat-type>4</beat-type></time></attributes>{}",
                n("C5", 36, "")
            ),
        ];
        assert_eq!(opening(FOUR_FOUR, &bars).unwrap(), "1 G2 0 4/4 C5/1");
    }

    #[test]
    fn the_clef_is_the_one_in_force_where_the_opening_starts() {
        let bars = [
            n("r", 48, ""),
            format!(
                "<attributes><clef><sign>C</sign><line>3</line></clef></attributes>{}",
                n("C4", 48, "")
            ),
        ];
        assert_eq!(opening(FOUR_FOUR, &bars).unwrap(), "1 C3 0 4/4 C4/1");
        assert_eq!(
            opening(
                "<time><beats>4</beats><beat-type>4</beat-type></time>",
                &[n("C5", 48, "")]
            )
            .unwrap(),
            "1 G2 0 4/4 C5/1"
        );
    }

    #[test]
    fn grace_notes_are_left_out() {
        let bar = format!(
            "<note><grace/><pitch><step>B</step><octave>4</octave></pitch></note>{}",
            n("C5", 48, "")
        );
        assert_eq!(opening(FOUR_FOUR, &[bar]).unwrap(), "1 G2 0 4/4 C5/1");
    }

    #[test]
    fn an_opening_that_cannot_be_told_is_absent() {
        // Silent score, unknown note type, duration no value can write.
        for bar in [
            n("r", 48, ""),
            n("C5", 48, "<type>long</type>"),
            n("C5", 47, ""),
            n("C5+3", 48, ""),
        ] {
            assert_eq!(opening(FOUR_FOUR, &[bar]), None);
        }
    }

    #[test]
    fn a_drum_bar_keeps_both_voices_and_its_heads() {
        let doc = crate::parse(crate::fixtures::ROCK_GROOVE.as_bytes()).unwrap();
        assert_eq!(
            opening_notes(&doc).unwrap(),
            "1 P 0 4/4 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 \
             & F4/4 r/4 F4/4 r/4"
        );
    }

    /// Two drum voices: snare for the first, kick for the second.
    fn drum_bar(hands: &[(bool, u32)], feet: &[(bool, u32)]) -> Option<String> {
        let voice = |hits: &[(bool, u32)], number: u32, position: &str| -> String {
            hits.iter()
                .map(|(hit, duration)| {
                    let body = if *hit { position } else { "<rest/>" };
                    format!(
                        "<note>{body}<duration>{duration}</duration><voice>{number}</voice></note>"
                    )
                })
                .collect()
        };
        let snare = "<unpitched><display-step>C</display-step>\
            <display-octave>5</display-octave></unpitched>";
        let kick = "<unpitched><display-step>F</display-step>\
            <display-octave>4</display-octave></unpitched>";
        opening(
            &FOUR_FOUR.replace("<sign>G</sign><line>2</line>", "<sign>percussion</sign>"),
            &[[voice(hands, 1, snare), backup(48), voice(feet, 2, kick)].concat()],
        )
    }

    #[test]
    fn a_drum_opening_starts_on_the_first_hit_of_either_voice() {
        // The kick enters on beat 2, the snare on beat 3: one beat is dropped,
        // the voices stay aligned.
        assert_eq!(
            drum_bar(
                &[(false, 24), (true, 12), (true, 12)],
                &[(false, 12), (true, 12), (false, 24)]
            )
            .unwrap(),
            "1 P 0 4/4 r/4 C5/4 C5/4 & F4/4 r/2"
        );
    }

    #[test]
    fn a_dense_opening_that_starts_late_in_its_bar_is_not_emptied() {
        // 30 notes after a rest of more than three beats.
        let attributes = FOUR_FOUR
            .replace("<beats>4<", "<beats>1<")
            .replace("<beat-type>4<", "<beat-type>1<");
        let bar = [
            n("r", 12, "<type>quarter</type>"),
            n("C5", 1, "<type>64th</type>").repeat(30),
        ]
        .concat();
        let text = opening(&attributes, &[bar]).unwrap();
        assert_eq!(text.matches("C5/64").count(), MAX_EVENTS);
    }

    #[test]
    fn facets_carry_the_opening() {
        let doc = crate::parse(crate::fixtures::ROCK_GROOVE.as_bytes()).unwrap();
        assert_eq!(
            crate::ScoreFacets::from_document(&doc).opening_notes,
            opening_notes(&doc)
        );
    }
}
