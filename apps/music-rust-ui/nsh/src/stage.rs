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

//! What the player draws on canvases: the falling notes of the cascade, the piano
//! they fall onto, and the small pictures on its buttons. Where things go is
//! decided in `music-ui-play` ([`Piano`], [`Session`]); how they look is the app's
//! (`synthesia_painter.dart`, `piano_keyboard_painter.dart`).

use std::f32::consts::TAU;

use music_ui_play::{Hand, Piano, Session, note_name};
use nsh_core::canvas::{CanvasTextAlign, CanvasTextBaseline, LineCap, LineJoin};
use nsh_core::prelude::*;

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

/// The piano: every key in the colour of what it is doing.
pub(crate) fn keyboard(
    piano: &Piano,
    (w, h): (f32, f32),
    session: &Session,
    names: bool,
) -> Painter {
    let expected = session.expected();
    let held = session.held();
    let name_them = names && session.is_blocked();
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
        if name_them && asked.is_some() {
            let size = (width * 0.42).clamp(7.0, 15.0);
            p = p
                .fill_color(c(theme::SURFACE_LOWEST))
                .font(&format!("bold {size}px system-ui"))
                .fill_text(&note_name(pitch), centre, height - 8.0);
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
    use music_ui_play::{Hands, KeyboardSize, Score};
    use nsh_core::canvas::CanvasOp;

    use super::*;

    fn ode() -> Session {
        Session::new(
            &Score::parse(samples::ODE_TO_JOY)
                .expect("the sample parses")
                .for_hands(Hands::Right),
        )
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
        let fills = count(keyboard(&piano, (750.0, 120.0), &session, true), |op| {
            matches!(op, CanvasOp::Fill(..))
        });
        assert_eq!(fills, keys);
        // Paused, nothing is named but the Cs: three of them over two octaves.
        let labels = count(keyboard(&piano, (750.0, 120.0), &session, true), |op| {
            matches!(op, CanvasOp::FillText { .. })
        });
        assert_eq!(labels, 3);
    }

    #[test]
    fn a_waiting_key_is_named_when_names_are_on() {
        let mut session = ode();
        session.play();
        session.tick(1000.0);
        assert!(session.is_blocked());
        let piano = Piano::new(KeyboardSize::Auto.range(session.notes()), 750.0);
        let texts = |names: bool| {
            keyboard(&piano, (750.0, 120.0), &session, names)
                .finish()
                .ops
                .iter()
                .filter_map(|op| match op {
                    CanvasOp::FillText { text, .. } => Some(text.to_string()),
                    _ => None,
                })
                .collect::<Vec<_>>()
        };
        assert!(texts(true).contains(&"E4".to_owned()));
        assert!(!texts(false).contains(&"E4".to_owned()));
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
