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

//! What the player draws on canvases: the falling notes of the cascade, the staff
//! the music scrolls along, the piano under them, and the small pictures on its
//! buttons. Where things go is
//! decided in `music-ui-play` ([`Piano`], [`Session`]); how they look is the app's
//! (`synthesia_painter.dart`, `staff_painter.dart`, `piano_keyboard_painter.dart`).

use std::f32::consts::{FRAC_PI_2, TAU};

use music_ui_paint::FONT_FAMILY;
use music_ui_play::roll::{Ink, Op, Picture};
use music_ui_play::{Hand, Hint, Piano, Session, note_name};
use nsh_core::canvas::{CanvasTextAlign, CanvasTextBaseline, LineCap, LineJoin};
use nsh_core::prelude::*;

use crate::settings::NotationTheme;
use crate::theme::{self, c, ca};

/// How much of the score the cascade shows above the keyboard.
pub(crate) const WINDOW_MS: f64 = 3000.0;
/// What a note gives up at its end, so that a repeated note reads as two.
const NOTCH: f64 = 3.0;

fn area(x: f32, y: f32, w: f32, h: f32) -> Bounds<Points> {
    Bounds {
        origin: point(px(x), px(y)),
        size: size(px(w), px(h)),
    }
}

fn hand_colour(hand: Hand) -> u32 {
    match hand {
        Hand::Right => theme::HAND_RIGHT,
        Hand::Left => theme::HAND_LEFT,
    }
}

/// The notes on their way down to the keyboard, whose top is the bottom edge.
pub(crate) fn cascade(piano: &Piano, (w, h): (f32, f32), session: &Session) -> Painter {
    let mut p = Painter::new()
        .fill_color(c(theme::BACKGROUND))
        .fill_rect(0.0, 0.0, w, h);
    // A faint line up from every C, to find one's way across the octaves.
    let (low, high) = piano.range();
    for key in (low..=high)
        .filter(|pitch| pitch % 12 == 0)
        .filter_map(|pitch| piano.key(pitch))
    {
        p = p
            .fill_color(ca(theme::WHITE, 0.05))
            .fill_rect(key.x as f32, 0.0, 1.0, h);
    }

    let now = session.elapsed_ms();
    let per_ms = f64::from(h) / WINDOW_MS;
    let held = session.held();
    for note in session.notes() {
        let until = note.onset_ms - now;
        if until > WINDOW_MS {
            // By onset: nothing further is in sight.
            break;
        }
        let bottom = f64::from(h) - until * per_ms;
        let length = (note.duration_ms * per_ms - NOTCH).max(6.0);
        if bottom - length > f64::from(h) {
            continue;
        }
        let Some(key) = piano.key(note.pitch) else {
            continue;
        };
        let sounding = until <= 0.0 && now < note.onset_ms + note.duration_ms;
        let hand = hand_colour(note.hand);
        let colour = match (sounding, held.contains(&note.pitch)) {
            (true, true) => theme::TERTIARY,
            (true, false) => theme::mix(hand, theme::WHITE, 0.4),
            (false, _) => hand,
        };
        let inset = key.width * 0.12;
        let (x, bar) = ((key.x + inset) as f32, (key.width - 2.0 * inset) as f32);
        let (top, length) = ((bottom - length) as f32, length as f32);
        p = p
            .fill_color(c(colour))
            .begin_path()
            .round_rect(area(x, top, bar, length), px(4.0))
            .fill()
            // The edge that strikes the key, a little brighter.
            .fill_color(ca(theme::WHITE, 0.3))
            .fill_rect(x, top + length - 4.0, bar, 4.0);
    }
    p
}

/// A frame of the Staff view: the staff and its head, then the music, which
/// slides under the clef rather than over it.
pub(crate) fn staff(picture: &Picture, (w, h): (f32, f32), look: NotationTheme) -> Painter {
    let mut p = Painter::new()
        .fill_color(c(look.page()))
        .fill_rect(0.0, 0.0, w, h)
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    for op in &picture.fixed {
        p = roll_op(p, op, look);
    }
    let left = picture.clip_left as f32;
    p = p
        .save()
        .begin_path()
        .rect(area(left, 0.0, (w - left).max(0.0), h))
        .clip();
    for op in &picture.moving {
        p = roll_op(p, op, look);
    }
    p.restore()
}

/// The colour of an ink of the Staff view on a page of that look.
fn roll_colour(ink: Ink, look: NotationTheme) -> u32 {
    let (right, left) = look.hands();
    let of = |hand| match hand {
        Hand::Right => right,
        Hand::Left => left,
    };
    match ink {
        Ink::Line => look.inks().muted,
        Ink::Bar => look.inks().ink,
        Ink::Accent => look.inks().accent,
        Ink::Hand(hand) => of(hand),
        Ink::Now(hand) => theme::mix(of(hand), look.emphasis(), 0.4),
        Ink::Correct => look.correct(),
    }
}

fn roll_op(p: Painter, op: &Op, look: NotationTheme) -> Painter {
    match *op {
        Op::Line {
            from,
            to,
            width,
            ink,
            opacity,
            round,
        } => p
            .stroke_color(ca(roll_colour(ink, look), opacity as f32))
            .line_width(width as f32)
            .line_cap(if round { LineCap::Round } else { LineCap::Butt })
            .begin_path()
            .move_to(from.0 as f32, from.1 as f32)
            .line_to(to.0 as f32, to.1 as f32)
            .stroke(),
        Op::Glyph {
            ch,
            x,
            y,
            font_size,
            ink,
        } => p
            .fill_color(c(roll_colour(ink, look)))
            .font(&format!("{font_size}px {FONT_FAMILY}"))
            .fill_text(ch.encode_utf8(&mut [0; 4]), x as f32, y as f32),
        Op::Glow { x, y, radius, ink } => {
            // Two discs, the inner one denser: a soft halo without a blur.
            let (x, y, radius) = (x as f32, y as f32, radius as f32);
            p.fill_color(ca(roll_colour(ink, look), 0.16))
                .begin_path()
                .arc(x, y, radius, 0.0_f32, TAU)
                .fill()
                .begin_path()
                .arc(x, y, radius * 0.7, 0.0_f32, TAU)
                .fill()
        }
        Op::Arc {
            from,
            control,
            to,
            width,
            ink,
            opacity,
        } => p
            .stroke_color(ca(roll_colour(ink, look), opacity as f32))
            .line_width(width as f32)
            .line_cap(LineCap::Round)
            .begin_path()
            .move_to(from.0 as f32, from.1 as f32)
            .quadratic_curve_to(
                point(px(control.0 as f32), px(control.1 as f32)),
                point(px(to.0 as f32), px(to.1 as f32)),
            )
            .stroke(),
    }
}

/// How wide a letter of the bold interface font is, for its size: enough to
/// know whether a name fits a key without asking the text system.
const LETTER: f32 = 0.66;

/// The name of an awaited key, on it. It never leaves its key: as large as
/// fits across, and turned a quarter — read from the bottom up — on a key too
/// narrow for it.
fn key_label(p: Painter, name: &str, centre: f32, width: f32, height: f32) -> Painter {
    let letters = name.chars().count().max(1) as f32;
    let room = (width - 4.0).max(1.0);
    let across = room / (letters * LETTER);
    let p = p.fill_color(c(theme::SURFACE_LOWEST));
    if across >= 9.0 {
        let size = across.min(15.0);
        return p
            .font(&format!("bold {size}px system-ui"))
            .fill_text(name, centre, height - 8.0);
    }
    // Turned: the key's width is now the room for the letters' height, and
    // its length the room for the word.
    let size = room
        .min((height - 12.0) / (letters * LETTER))
        .clamp(6.0, 14.0);
    p.save()
        .translate(centre, height - 6.0)
        .rotate(-FRAC_PI_2)
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Middle)
        .font(&format!("bold {size}px system-ui"))
        .fill_text(name, 0.0, 0.0)
        .restore()
}

/// The piano: every key in the colour of what it is doing. With a `hint`, the
/// keys the score waits for carry their note's name.
pub(crate) fn keyboard(
    piano: &Piano,
    (w, h): (f32, f32),
    session: &Session,
    hint: Option<&Hint>,
) -> Painter {
    let expected = session.expected();
    let held = session.held();
    // The gaps between white keys show this.
    let mut p = Painter::new()
        .fill_color(c(0xE2E8F0))
        .fill_rect(0.0, 0.0, w, h)
        .text_align(CanvasTextAlign::Center)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    for (pitch, key) in piano.keys() {
        let asked = expected
            .iter()
            .find(|(asked, _)| *asked == pitch)
            .map(|&(_, hand)| hand);
        let down = held.contains(&pitch);
        let colour = match (asked, down) {
            (Some(_), true) => theme::TERTIARY,
            (Some(hand), false) => hand_colour(hand),
            (None, true) => theme::PRIMARY_CONTAINER,
            (None, false) if key.black => 0x1E293B,
            (None, false) => theme::WHITE,
        };
        let (x, width) = (key.x as f32, key.width as f32);
        let height = if key.black {
            h * music_ui_play::keys::BLACK_KEY as f32
        } else {
            h
        };
        let gap = if key.black { 0.0 } else { 0.5 };
        p = p
            .fill_color(c(colour))
            .begin_path()
            .round_rect_corners(
                area(x + gap, 0.0, width - 2.0 * gap, height),
                Corners {
                    top_left: px(0.0),
                    top_right: px(0.0),
                    bottom_right: px(3.0),
                    bottom_left: px(3.0),
                },
            )
            .fill();

        let centre = key.center() as f32;
        let name = hint
            .filter(|_| asked.is_some())
            .and_then(|hint| hint.name_of(pitch));
        if let Some(name) = name {
            p = key_label(p, name, centre, width, height);
        } else if pitch % 12 == 0 && !key.black {
            let middle = pitch == 60;
            let size = (width * 0.36).clamp(7.0, 11.0);
            p = p
                .fill_color(c(if middle {
                    theme::PRIMARY_CONTAINER
                } else {
                    0x64748B
                }))
                .font(&format!(
                    "{}{size}px system-ui",
                    if middle { "bold " } else { "" }
                ))
                .fill_text(&note_name(pitch), centre, height - 6.0);
        }
    }
    p
}

/// The pictures on the player's buttons.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Icon {
    Back,
    Play,
    Pause,
    /// Back one bar.
    Rewind,
    /// Back to the top.
    Restart,
    Plus,
    Minus,
    /// Wait mode.
    Hourglass,
    /// Settings.
    Tune,
    Close,
    /// The written part is played.
    Speaker,
    /// The written part is muted.
    SpeakerOff,
}

/// `icon` in a square of `s` points, in `colour`.
pub(crate) fn icon_art(icon: Icon, s: f32, colour: Hsla) -> Painter {
    let p = Painter::new()
        .fill_color(colour)
        .stroke_color(colour)
        .line_width(s * 0.1)
        .line_cap(LineCap::Round)
        .line_join(LineJoin::Round);
    let triangle = |p: Painter, [a, b, c]: [(f32, f32); 3]| {
        p.begin_path()
            .move_to(a.0 * s, a.1 * s)
            .line_to(b.0 * s, b.1 * s)
            .line_to(c.0 * s, c.1 * s)
            .close_path()
            .fill()
    };
    let bar = |p: Painter, x: f32, y: f32, w: f32, h: f32| p.fill_rect(x * s, y * s, w * s, h * s);
    let stroke = |p: Painter, points: &[(f32, f32)]| {
        let mut p = p.begin_path().move_to(points[0].0 * s, points[0].1 * s);
        for point in &points[1..] {
            p = p.line_to(point.0 * s, point.1 * s);
        }
        p.stroke()
    };
    match icon {
        Icon::Play => triangle(p, [(0.3, 0.2), (0.3, 0.8), (0.82, 0.5)]),
        Icon::Pause => bar(bar(p, 0.27, 0.2, 0.16, 0.6), 0.57, 0.2, 0.16, 0.6),
        Icon::Rewind => triangle(
            triangle(p, [(0.5, 0.25), (0.5, 0.75), (0.1, 0.5)]),
            [(0.9, 0.25), (0.9, 0.75), (0.5, 0.5)],
        ),
        Icon::Restart => triangle(
            bar(p, 0.2, 0.25, 0.1, 0.5),
            [(0.82, 0.25), (0.82, 0.75), (0.36, 0.5)],
        ),
        Icon::Plus => bar(bar(p, 0.2, 0.44, 0.6, 0.12), 0.44, 0.2, 0.12, 0.6),
        Icon::Minus => bar(p, 0.2, 0.44, 0.6, 0.12),
        Icon::Back => stroke(
            stroke(p, &[(0.82, 0.5), (0.2, 0.5)]),
            &[(0.46, 0.24), (0.2, 0.5), (0.46, 0.76)],
        ),
        Icon::Close => stroke(
            stroke(p, &[(0.25, 0.25), (0.75, 0.75)]),
            &[(0.75, 0.25), (0.25, 0.75)],
        ),
        Icon::Hourglass => {
            let p = bar(bar(p, 0.22, 0.12, 0.56, 0.08), 0.22, 0.8, 0.56, 0.08);
            triangle(
                triangle(p, [(0.27, 0.2), (0.73, 0.2), (0.5, 0.5)]),
                [(0.27, 0.8), (0.73, 0.8), (0.5, 0.5)],
            )
        }
        Icon::Speaker | Icon::SpeakerOff => {
            let p = triangle(
                bar(p, 0.1, 0.38, 0.2, 0.24),
                [(0.26, 0.5), (0.52, 0.22), (0.52, 0.78)],
            );
            if icon == Icon::Speaker {
                stroke(
                    stroke(p, &[(0.66, 0.38), (0.71, 0.5), (0.66, 0.62)]),
                    &[(0.8, 0.26), (0.9, 0.5), (0.8, 0.74)],
                )
            } else {
                stroke(
                    stroke(p, &[(0.66, 0.38), (0.9, 0.62)]),
                    &[(0.9, 0.38), (0.66, 0.62)],
                )
            }
        }
        Icon::Tune => {
            let mut p = p;
            for (y, knob) in [(0.25, 0.66), (0.5, 0.34), (0.75, 0.6)] {
                p = stroke(p, &[(0.15, y), (0.85, y)])
                    .begin_path()
                    .arc(knob * s, y * s, 0.11 * s, 0.0_f32, TAU)
                    .fill();
            }
            p
        }
    }
}

/// `icon` as an element.
pub(crate) fn icon(icon: Icon, s: f32, colour: Hsla) -> impl IntoElement {
    canvas(icon_art(icon, s, colour)).w(px(s)).h(px(s))
}

#[cfg(test)]
mod tests {
    use music_ui_paint::samples;
    use music_ui_play::roll::Frame;
    use music_ui_play::{Aid, Hands, KeyboardSize, Score};
    use nsh_core::canvas::CanvasOp;

    use super::*;

    fn right_hand() -> Score {
        Score::parse(samples::ODE_TO_JOY)
            .expect("the sample parses")
            .for_hands(Hands::Right)
    }

    fn ode() -> Session {
        Session::new(&right_hand())
    }

    fn count(p: Painter, is: impl Fn(&CanvasOp) -> bool) -> usize {
        p.finish().ops.iter().filter(|op| is(op)).count()
    }

    #[test]
    fn the_cascade_shows_only_the_notes_three_seconds_ahead() {
        let session = ode();
        let piano = Piano::new(KeyboardSize::Auto.range(session.notes()), 800.0);
        // One second before the first note: the notes of the next three seconds.
        let ahead = session
            .notes()
            .iter()
            .filter(|note| note.onset_ms - session.elapsed_ms() <= WINDOW_MS)
            .count();
        assert!(ahead > 0 && ahead < session.notes().len());
        let bars = count(cascade(&piano, (800.0, 400.0), &session), |op| {
            matches!(op, CanvasOp::Fill(..))
        });
        assert_eq!(bars, ahead);
    }

    #[test]
    fn the_keyboard_draws_every_key_and_names_the_cs() {
        let session = ode();
        let piano = Piano::new(KeyboardSize::Auto.range(session.notes()), 750.0);
        let (low, high) = piano.range();
        let keys = usize::from(high - low) + 1;
        let fills = count(keyboard(&piano, (750.0, 120.0), &session, None), |op| {
            matches!(op, CanvasOp::Fill(..))
        });
        assert_eq!(fills, keys);
        // Paused, nothing is named but the Cs: three of them over two octaves.
        let labels = count(keyboard(&piano, (750.0, 120.0), &session, None), |op| {
            matches!(op, CanvasOp::FillText { .. })
        });
        assert_eq!(labels, 3);
    }

    #[test]
    fn a_waiting_key_carries_its_note_s_name() {
        let score = right_hand();
        let mut session = Session::new(&score);
        session.play();
        session.tick(1000.0);
        assert!(session.is_blocked());
        let step = session.current_step().expect("a step is waited for");
        let hint = score.hint(step, Aid::Name).expect("the aid is on");
        let piano = Piano::new(KeyboardSize::Auto.range(session.notes()), 750.0);
        let texts = |hint: Option<&Hint>| {
            keyboard(&piano, (750.0, 120.0), &session, hint)
                .finish()
                .ops
                .iter()
                .filter_map(|op| match op {
                    CanvasOp::FillText { text, .. } => Some(text.to_string()),
                    _ => None,
                })
                .collect::<Vec<_>>()
        };
        // Its name as written — no octave — and only with the aid.
        assert!(texts(Some(&hint)).contains(&"E".to_owned()));
        assert!(!texts(None).contains(&"E".to_owned()));
    }

    #[test]
    fn a_name_too_wide_for_its_key_is_turned_to_fit() {
        let turned = |name: &str, width: f32| {
            count(key_label(Painter::new(), name, 50.0, width, 120.0), |op| {
                matches!(op, CanvasOp::Rotate(_))
            }) == 1
        };
        assert!(!turned("E", 24.0));
        assert!(!turned("A♭", 24.0));
        assert!(turned("A♭", 12.0));
        assert!(turned("E", 8.0));
        // Turned or not, it is drawn once.
        for width in [6.0, 12.0, 24.0, 60.0] {
            let drawn = count(
                key_label(Painter::new(), "F♯♯", 50.0, width, 120.0),
                |op| matches!(op, CanvasOp::FillText { .. }),
            );
            assert_eq!(drawn, 1);
        }
    }

    #[test]
    fn the_staff_view_draws_every_operation_and_clips_the_music() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let picture = score.roll().draw(&Frame {
            width: 1000.0,
            height: 420.0,
            elapsed_ms: 0.0,
            held: &[],
            scale: 1.0,
        });
        let glyphs = picture
            .fixed
            .iter()
            .chain(&picture.moving)
            .filter(|op| matches!(op, Op::Glyph { .. }))
            .count();
        assert!(glyphs > 10);
        for look in NotationTheme::ALL {
            let ops = staff(&picture, (1000.0, 420.0), look).finish().ops;
            let texts = ops
                .iter()
                .filter(|op| matches!(op, CanvasOp::FillText { .. }))
                .count();
            assert_eq!(texts, glyphs);
            // The music is clipped; the staff and its head, before it, are not.
            let clip = ops
                .iter()
                .position(|op| matches!(op, CanvasOp::Clip(..)))
                .expect("the music is clipped");
            assert!(matches!(ops.last(), Some(CanvasOp::Restore)));
            assert!(
                ops[..clip]
                    .iter()
                    .any(|op| matches!(op, CanvasOp::FillText { .. }))
            );
        }
        // Each ink has a colour of its own on each page.
        for look in NotationTheme::ALL {
            let colours: std::collections::HashSet<u32> = [
                Ink::Line,
                Ink::Bar,
                Ink::Accent,
                Ink::Hand(Hand::Right),
                Ink::Hand(Hand::Left),
                Ink::Now(Hand::Right),
                Ink::Now(Hand::Left),
                Ink::Correct,
            ]
            .map(|ink| roll_colour(ink, look))
            .into();
            assert_eq!(colours.len(), 8, "{look:?}");
        }
    }

    #[test]
    fn every_icon_draws_something() {
        for icon in [
            Icon::Back,
            Icon::Play,
            Icon::Pause,
            Icon::Rewind,
            Icon::Restart,
            Icon::Plus,
            Icon::Minus,
            Icon::Hourglass,
            Icon::Tune,
            Icon::Close,
            Icon::Speaker,
            Icon::SpeakerOff,
        ] {
            let ops = icon_art(icon, 24.0, c(theme::WHITE)).finish().ops;
            assert!(
                ops.iter().any(|op| matches!(
                    op,
                    CanvasOp::Fill(..) | CanvasOp::Stroke(_) | CanvasOp::FillRect { .. }
                )),
                "{icon:?}"
            );
        }
    }
}
