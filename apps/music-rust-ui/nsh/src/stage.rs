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
use music_ui_play::{Hand, Hint, KeySpan, Piano, Session, Verdict, note_name};
use nsh_core::canvas::{CanvasGradient, CanvasTextAlign, CanvasTextBaseline, LineCap, LineJoin};
use nsh_core::prelude::*;

use crate::settings::NotationTheme;
use crate::theme::{self, c, ca};

/// How much of the score the cascade shows above the keyboard.
pub(crate) const WINDOW_MS: f64 = 3000.0;
/// What a note gives up at its end: a little air before whatever follows.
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

/// Far outside any canvas: where [`halo`] puts the shape whose shadow it wants.
const AWAY: f32 = 8192.0;

/// A blurred copy of a shape in `colour`, `sigma` points soft, with nothing of
/// the shape itself: the app's `MaskFilter.blur`. The shape is filled far to the
/// left of the canvas, and its shadow — which no transform moves — falls back
/// where it would have been.
///
/// A measurement may ask for no halo at all, or for [`rings`] in its place.
fn halo(p: Painter, colour: Hsla, sigma: f32, shape: impl Fn(Painter) -> Painter) -> Painter {
    match crate::measure::halos() {
        crate::measure::Halos::None => return p,
        crate::measure::Halos::Rings => return rings(p, colour, sigma, shape),
        crate::measure::Halos::Blurred => {}
    }
    let p = p
        .save()
        .shadow(colour, px(sigma * 2.0), point(px(AWAY), px(0.0)))
        .translate(-AWAY, 0.0)
        .fill_color(c(theme::WHITE))
        .begin_path();
    shape(p).fill().restore()
}

/// How many outlines stand in for a blur, and how far out the last one reaches,
/// in sigmas: beyond it a blur has under a hundredth of its colour left.
const RINGS: u8 = 6;
const REACH: f32 = 2.4;

/// How much of its colour a blurred edge still has `sigmas` away from where the
/// edge was: half on it, fading out. A logistic curve stands in for the normal
/// one, which it follows to a hundredth.
fn faded(sigmas: f32) -> f32 {
    1.0 / (1.0 + (1.702 * sigmas).exp())
}

/// What `halo` draws, without a blur: the shape's outline stroked several times,
/// ever wider and fainter, so that the strokes lying over one another add up to
/// what a blur leaves at each distance. Only ordinary strokes, which cost a
/// processor little; inside the shape it is not a blur's picture, and every
/// caller draws its own shape over that.
fn rings(p: Painter, colour: Hsla, sigma: f32, shape: impl Fn(Painter) -> Painter) -> Painter {
    let step = REACH * sigma / f32::from(RINGS);
    let mut p = p.save().line_join(LineJoin::Round);
    // What the rings drawn so far — all wider than the next — already leave.
    let mut laid = 0.0_f32;
    for ring in (1..=RINGS).rev() {
        let outer = step * f32::from(ring);
        let wanted = colour.a * faded((outer - step / 2.0) / sigma);
        let alpha = 1.0 - (1.0 - wanted) / (1.0 - laid);
        laid = wanted;
        p = shape(p.begin_path())
            .stroke_color(Hsla { a: alpha, ..colour })
            .line_width(outer * 2.0)
            .stroke();
    }
    p.restore()
}

/// A rectangle whose bottom corners are rounded: a key, and the edge of a note
/// that strikes one.
fn rounded_below(x: f32, y: f32, w: f32, h: f32) -> (Bounds<Points>, Corners<Points>) {
    (
        area(x, y, w, h),
        Corners {
            top_left: px(0.0),
            top_right: px(0.0),
            bottom_right: px(4.0),
            bottom_left: px(4.0),
        },
    )
}

/// A repeated note gives up this much at its end when the next strike of its
/// key follows at once, and that much otherwise: two strikes never read as one.
const NOTCH_REPEAT: f64 = 9.0;
/// How close the next strike must follow for the wider notch.
const ABUTS_MS: f64 = 40.0;

/// The colour of a judged key's spark.
fn verdict_colour(verdict: Verdict) -> u32 {
    match verdict {
        Verdict::Perfect => theme::TERTIARY,
        Verdict::Good => theme::SECONDARY,
        Verdict::Early | Verdict::Late => theme::HAND_LEFT,
        Verdict::Missed | Verdict::Wrong => theme::ERROR,
    }
}

/// One thing the cascade draws: a shape, and how it is laid down. A canvas
/// replays the marks as path operations ([`lay`]); a view drawn by the graphics
/// processor takes them as they are (`crate::gpu`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Mark {
    pub(crate) shape: Shape,
    pub(crate) paint: Paint,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum Shape {
    /// A rectangle, each corner rounded by its own radius: top left, top
    /// right, bottom right, bottom left.
    Box {
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        corners: [f32; 4],
    },
    Disc {
        x: f32,
        y: f32,
        radius: f32,
    },
}

impl Shape {
    fn rect(x: f32, y: f32, w: f32, h: f32) -> Self {
        Self::rounded(x, y, w, h, 0.0)
    }

    fn rounded(x: f32, y: f32, w: f32, h: f32, radius: f32) -> Self {
        Shape::Box {
            x,
            y,
            w,
            h,
            corners: [radius; 4],
        }
    }

    /// A rectangle whose bottom corners are rounded ([`rounded_below`]).
    fn below(x: f32, y: f32, w: f32, h: f32) -> Self {
        Shape::Box {
            x,
            y,
            w,
            h,
            corners: [0.0, 0.0, 4.0, 4.0],
        }
    }

    /// Where it starts and ends, from the top down.
    fn span(self) -> (f32, f32) {
        match self {
            Shape::Box { y, h, .. } => (y, y + h),
            Shape::Disc { y, radius, .. } => (y - radius, y + radius),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum Paint {
    Fill(Hsla),
    /// Filled, from one colour at its top to another at its bottom.
    Fade(Hsla, Hsla),
    /// Its outline, this wide.
    Stroke(Hsla, f32),
    /// Its blurred copy, this soft, and nothing of itself ([`halo`]).
    Halo(Hsla, f32),
}

/// One mark on a canvas.
fn lay(p: Painter, mark: &Mark) -> Painter {
    let outline = |p: Painter| match mark.shape {
        Shape::Box {
            x,
            y,
            w,
            h,
            corners: [top_left, top_right, bottom_right, bottom_left],
        } => {
            if top_left == top_right && top_right == bottom_right && bottom_right == bottom_left {
                p.round_rect(area(x, y, w, h), px(top_left))
            } else {
                p.round_rect_corners(
                    area(x, y, w, h),
                    Corners {
                        top_left: px(top_left),
                        top_right: px(top_right),
                        bottom_right: px(bottom_right),
                        bottom_left: px(bottom_left),
                    },
                )
            }
        }
        Shape::Disc { x, y, radius } => p.arc(x, y, radius, 0.0_f32, TAU),
    };
    match (mark.paint, mark.shape) {
        (
            Paint::Fill(colour),
            Shape::Box {
                x,
                y,
                w,
                h,
                corners,
            },
        ) if corners == [0.0; 4] => p.fill_color(colour).fill_rect(x, y, w, h),
        (Paint::Fill(colour), _) => outline(p.fill_color(colour).begin_path()).fill(),
        (Paint::Fade(top, bottom), shape) => {
            let (from, to) = shape.span();
            let fade = CanvasGradient::linear(point(px(0.0), px(from)), point(px(0.0), px(to)))
                .add_color_stop(Percentage(0.0), top)
                .add_color_stop(Percentage(1.0), bottom);
            outline(p.fill_style(fade).begin_path()).fill()
        }
        (Paint::Stroke(colour, width), _) => {
            outline(p.stroke_color(colour).line_width(width).begin_path()).stroke()
        }
        (Paint::Halo(colour, sigma), _) => halo(p, colour, sigma, outline),
    }
}

/// One thing the cascade shows, before it is broken into marks: what a shader
/// is given (`crate::shade`), and what [`Part::marks`] turns into the marks a
/// canvas replays.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum Part {
    /// A note on its way down: its bar, in its colour.
    Note {
        x: f32,
        top: f32,
        w: f32,
        length: f32,
        colour: u32,
    },
    /// The glow of a lit key, rising from under the line at `y`.
    Glow { x: f32, y: f32, w: f32, colour: u32 },
    /// The ring a judged key leaves, `fade` gone (0 to 1), with or without
    /// the disc inside it.
    Ring {
        x: f32,
        y: f32,
        radius: f32,
        colour: u32,
        fade: f32,
        filled: bool,
    },
}

/// How soft a note's halo is, and a lit key's.
pub(crate) const NOTE_HALO: f32 = 8.0;
pub(crate) const GLOW_HALO: f32 = 12.0;
/// How far down a lit key's glow reaches under the line.
pub(crate) const GLOW_DEPTH: f32 = 64.0;

impl Part {
    /// The marks it is drawn with, in the order they are laid down.
    fn marks(self, marks: &mut Vec<Mark>) {
        match self {
            Part::Note {
                x,
                top,
                w,
                length,
                colour,
            } => {
                let body = Shape::rounded(x, top, w, length, 4.0);
                let cap = 4.0_f32.min(length * 0.3);
                marks.extend([
                    Mark {
                        shape: body,
                        paint: Paint::Halo(ca(colour, 0.55), NOTE_HALO),
                    },
                    // A hairline of background keeps the edge crisp over a
                    // neighbour's halo.
                    Mark {
                        shape: Shape::rounded(x - 0.75, top - 0.75, w + 1.5, length + 1.5, 4.75),
                        paint: Paint::Stroke(c(theme::BACKGROUND), 1.5),
                    },
                    // Lighter at the top: a little volume.
                    Mark {
                        shape: body,
                        paint: Paint::Fade(ca(colour, 0.85), c(colour)),
                    },
                    // The edge that strikes the key, brighter.
                    Mark {
                        shape: Shape::below(x, top + length - cap, w, cap),
                        paint: Paint::Fill(c(theme::mix(colour, theme::WHITE, 0.45))),
                    },
                ]);
            }
            Part::Glow { x, y, w, colour } => marks.push(Mark {
                shape: Shape::below(x, y, w, GLOW_DEPTH),
                paint: Paint::Halo(c(colour), GLOW_HALO),
            }),
            Part::Ring {
                x,
                y,
                radius,
                colour,
                fade,
                filled,
            } => {
                marks.push(Mark {
                    shape: Shape::Disc { x, y, radius },
                    paint: Paint::Stroke(ca(colour, 1.0 - fade), 2.0),
                });
                if filled {
                    marks.push(Mark {
                        shape: Shape::Disc {
                            x,
                            y,
                            radius: radius * 0.5,
                        },
                        paint: Paint::Fill(ca(colour, (1.0 - fade) * 0.35)),
                    });
                }
            }
        }
    }
}

/// What lies along the line the notes fall to, at the bottom of a canvas `h`
/// high over the keyboard: the glow of the lit keys rising from under it, and
/// a ring that opens and fades where each key was just judged.
fn hit_parts(piano: &Piano, h: f32, session: &Session) -> Vec<Part> {
    let mut parts = Vec::new();
    for (key, colour) in lit_keys(piano, session) {
        parts.push(Part::Glow {
            x: key.x as f32,
            y: h,
            w: key.width as f32,
            colour,
        });
    }
    for spark in session.sparks() {
        let Some(key) = piano.key(spark.pitch) else {
            continue;
        };
        let age = spark.age as f32;
        parts.push(Part::Ring {
            x: key.center() as f32,
            y: h - 2.0,
            radius: 8.0 + age * 16.0,
            colour: verdict_colour(spark.verdict),
            fade: age,
            filled: !matches!(spark.verdict, Verdict::Missed | Verdict::Wrong),
        });
    }
    parts
}

/// [`hit_parts`] on a canvas.
fn hit_line(p: Painter, piano: &Piano, h: f32, session: &Session) -> Painter {
    let mut marks = Vec::new();
    for part in hit_parts(piano, h, session) {
        part.marks(&mut marks);
    }
    marks.iter().fold(p, lay)
}

/// The notes on their way down to a keyboard whose top is the bottom edge of a
/// picture `h` high, then what lies along the line they fall to: everything
/// the cascade shows over its ground, in the order it is laid down.
pub(crate) fn cascade_parts(piano: &Piano, h: f32, session: &Session) -> Vec<Part> {
    let mut parts = Vec::new();
    let now = session.elapsed_ms();
    let per_ms = f64::from(h) / WINDOW_MS;
    let held = session.held();
    let notes = session.notes();
    for (at, note) in notes.iter().enumerate() {
        let until = note.onset_ms - now;
        if until > WINDOW_MS {
            // By onset: nothing further is in sight.
            break;
        }
        let end_ms = note.onset_ms + note.duration_ms;
        let bottom = f64::from(h) - until * per_ms;
        let length = note.duration_ms * per_ms;
        if bottom < 0.0 || bottom - length > f64::from(h) {
            continue;
        }
        let Some(key) = piano.key(note.pitch) else {
            continue;
        };
        // What the bar gives up at its end, never more than a third of it.
        let abuts = notes[at + 1..]
            .iter()
            .take_while(|next| next.onset_ms <= end_ms + ABUTS_MS)
            .any(|next| next.pitch == note.pitch && (next.onset_ms - end_ms).abs() <= ABUTS_MS);
        let notch = (if abuts { NOTCH_REPEAT } else { NOTCH }).min(length * 0.35);
        let length = length - notch;
        if length <= 0.0 {
            continue;
        }
        let sounding = until <= 0.0 && now < end_ms;
        let hand = hand_colour(note.hand);
        let colour = match (sounding, held.contains(&note.pitch)) {
            (true, true) => theme::TERTIARY,
            (true, false) => theme::mix(hand, theme::WHITE, 0.4),
            (false, _) => hand,
        };
        let inset = key.width * 0.12;
        parts.push(Part::Note {
            x: (key.x + inset) as f32,
            top: (bottom - length) as f32,
            w: (key.width - 2.0 * inset) as f32,
            length: length as f32,
            colour,
        });
    }
    parts.extend(hit_parts(piano, h, session));
    parts
}

/// The cascade's ground and the line the notes fall to, then [`cascade_parts`]:
/// every mark of the picture, in the order it is laid down.
pub(crate) fn cascade_marks(piano: &Piano, (w, h): (f32, f32), session: &Session) -> Vec<Mark> {
    let mut marks = vec![
        Mark {
            shape: Shape::rect(0.0, 0.0, w, h),
            paint: Paint::Fill(c(theme::BACKGROUND)),
        },
        // The line the notes fall to.
        Mark {
            shape: Shape::rect(0.0, h - 1.5, w, 1.0),
            paint: Paint::Fill(ca(theme::OUTLINE_VARIANT, 0.6)),
        },
    ];
    for part in cascade_parts(piano, h, session) {
        part.marks(&mut marks);
    }
    marks
}

/// [`cascade_marks`] on a canvas.
pub(crate) fn cascade(piano: &Piano, size: (f32, f32), session: &Session) -> Painter {
    cascade_marks(piano, size, session)
        .iter()
        .fold(Painter::new(), lay)
}

/// A frame of the Staff view: the staff and its head, then the music, which
/// slides under the clef rather than over it.
///
/// With the keyboard under it (`keys`), the line along its bottom is the one
/// the Cascade's notes fall to, and carries the same sparks.
pub(crate) fn staff(
    picture: &Picture,
    (w, h): (f32, f32),
    look: NotationTheme,
    keys: Option<(&Piano, &Session)>,
) -> Painter {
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
    let p = p.restore();
    match keys {
        Some((piano, session)) => hit_line(p, piano, h, session),
        None => p,
    }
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
            let (x, y, radius) = (x as f32, y as f32, radius as f32);
            halo(p, ca(roll_colour(ink, look), 0.45), 6.0, |p| {
                p.arc(x, y, radius, 0.0_f32, TAU)
            })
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

/// The keys that are lit, with their colour: the ones the score asks for — in
/// their hand's colour, breathing while it waits for them — and the ones held.
fn lit_keys(piano: &Piano, session: &Session) -> Vec<(KeySpan, u32)> {
    let expected = session.expected();
    let held = session.held();
    let pulse = 0.35 * session.pulse() as f32;
    piano
        .keys()
        .filter_map(|(pitch, key)| {
            let asked = expected
                .iter()
                .find(|(asked, _)| *asked == pitch)
                .map(|&(_, hand)| hand);
            let colour = match (asked, held.contains(&pitch)) {
                (Some(_), true) => theme::TERTIARY,
                (Some(hand), false) => theme::mix(hand_colour(hand), theme::WHITE, pulse),
                (None, true) => theme::PRIMARY_CONTAINER,
                (None, false) => return None,
            };
            Some((key, colour))
        })
        .collect()
}

/// The piano: every key in the colour of what it is doing. With a `hint`, the
/// keys the score waits for carry their note's name.
pub(crate) fn keyboard(
    piano: &Piano,
    (_, h): (f32, f32),
    session: &Session,
    hint: Option<&Hint>,
) -> Painter {
    let lit = lit_keys(piano, session);
    let mut p = Painter::new()
        .text_align(CanvasTextAlign::Center)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    let height_of = |key: KeySpan| {
        if key.black {
            h * music_ui_play::keys::BLACK_KEY as f32
        } else {
            h
        }
    };
    // White keys, then the black ones over them.
    for (_, key) in piano.keys() {
        let colour = lit
            .iter()
            .find(|(of, _)| *of == key)
            .map(|&(_, colour)| colour);
        let (shape, corners) = rounded_below(key.x as f32, 0.0, key.width as f32, height_of(key));
        if let Some(colour) = colour {
            p = halo(p, c(colour), 12.0, |p| p.round_rect_corners(shape, corners));
        }
        p = p
            .fill_color(c(colour.unwrap_or(if key.black {
                0x1E293B
            } else {
                theme::WHITE
            })))
            .begin_path()
            .round_rect_corners(shape, corners)
            .fill();
        p = match (key.black, colour) {
            // What separates two white keys.
            (false, _) => p.stroke_color(c(0xE2E8F0)).line_width(1.0).stroke(),
            // A lit black key is narrow: outlined, its state still reads.
            (true, Some(_)) => p
                .stroke_color(c(theme::ON_SURFACE))
                .line_width(2.0)
                .stroke(),
            (true, None) => p,
        };
    }
    for (pitch, key) in piano.keys() {
        let (centre, width, height) = (key.center() as f32, key.width as f32, height_of(key));
        let asked = session.expected().iter().any(|(asked, _)| *asked == pitch);
        let name = hint.filter(|_| asked).and_then(|hint| hint.name_of(pitch));
        if let Some(name) = name {
            p = key_label(p, name, centre, width, height);
        } else if pitch % 12 == 0 && !key.black {
            let middle = pitch == 60;
            let size = (width * 0.36).clamp(7.0, 11.0);
            p = p.fill_color(c(if middle {
                theme::PRIMARY_CONTAINER
            } else {
                0x64748B
            }));
            if middle {
                // Middle C keeps a dot, whatever becomes of its name.
                p = p
                    .begin_path()
                    .arc(
                        centre,
                        height - size - 8.0,
                        (width * 0.06).max(2.0),
                        0.0_f32,
                        TAU,
                    )
                    .fill();
            }
            p = p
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
        // Each has one hairline around it, a halo behind it, a body and the
        // edge that strikes; the lit key glows from under the line.
        let ops = |is: fn(&CanvasOp) -> bool| count(cascade(&piano, (800.0, 400.0), &session), is);
        assert_eq!(ops(|op| matches!(op, CanvasOp::Stroke(_))), ahead);
        assert_eq!(
            ops(|op| matches!(op, CanvasOp::Fill(..))),
            3 * ahead + session.expected().len()
        );
        assert_eq!(
            ops(|op| matches!(op, CanvasOp::ShadowBlur(blur) if blur.0 > 0.0)),
            ahead + session.expected().len()
        );
    }

    #[test]
    fn a_repeated_note_gives_up_more_of_its_end_than_another() {
        let session = ode();
        let piano = Piano::new(KeyboardSize::Auto.range(session.notes()), 800.0);
        // Ode to Joy opens on two Es in a row, then an F.
        let notes = session.notes();
        assert_eq!(notes[0].pitch, notes[1].pitch);
        assert_ne!(notes[1].pitch, notes[2].pitch);
        let tops: Vec<f32> = cascade(&piano, (800.0, 3000.0), &session)
            .finish()
            .ops
            .iter()
            .filter_map(|op| match op {
                CanvasOp::FillStyle(nsh_core::canvas::Paint::Gradient(gradient)) => {
                    match gradient.shape {
                        nsh_core::canvas::GradientShape::Linear { start, end } => {
                            Some(end.y.0 - start.y.0)
                        }
                        _ => None,
                    }
                }
                _ => None,
            })
            .collect();
        // A point a millisecond: both last as long, the first is shorter drawn.
        assert_eq!(notes[0].duration_ms, notes[1].duration_ms);
        assert!((tops[1] - tops[0] - (NOTCH_REPEAT - NOTCH) as f32).abs() < 0.01);
    }

    #[test]
    fn a_halo_of_outlines_is_strokes_and_no_blur_and_adds_up_to_the_blur_s_fade() {
        let colour = ca(theme::WHITE, 0.55);
        let drawn = rings(Painter::new(), colour, 8.0, |p| {
            p.round_rect(area(10.0, 10.0, 20.0, 60.0), px(4.0))
        });
        assert_eq!(
            count(drawn, |op| matches!(op, CanvasOp::Stroke(_))),
            usize::from(RINGS)
        );
        let drawn = rings(Painter::new(), colour, 8.0, |p| {
            p.round_rect(area(10.0, 10.0, 20.0, 60.0), px(4.0))
        });
        assert_eq!(count(drawn, |op| matches!(op, CanvasOp::ShadowBlur(_))), 0);
        // On the edge a blur keeps half its colour; far from it, next to none.
        assert!((faded(0.0) - 0.5).abs() < 1e-6);
        assert!(faded(REACH) < 0.02);
        // The strokes lie over one another: together, at the innermost ring,
        // they leave what the blur leaves there.
        let step = REACH * 8.0 / f32::from(RINGS);
        let mut through = 1.0_f32;
        let mut laid = 0.0_f32;
        for ring in (1..=RINGS).rev() {
            let wanted = colour.a * faded((step * f32::from(ring) - step / 2.0) / 8.0);
            through *= 1.0 - (1.0 - (1.0 - wanted) / (1.0 - laid));
            laid = wanted;
        }
        assert!((1.0 - through - colour.a * faded(step / 2.0 / 8.0)).abs() < 1e-5);
    }

    #[test]
    fn a_judged_key_leaves_a_ring_that_opens_and_fades() {
        let mut session = ode();
        session.set_wait(false);
        session.play();
        let piano = Piano::new(KeyboardSize::Auto.range(session.notes()), 800.0);
        let rings = |session: &Session| {
            count(hit_line(Painter::new(), &piano, 400.0, session), |op| {
                matches!(op, CanvasOp::Stroke(_))
            })
        };
        assert_eq!(rings(&session), 0);
        // Nobody plays: the first note goes by, missed.
        while session.tally().missed == 0 {
            session.tick(16.0);
        }
        assert_eq!(rings(&session), 1);
        let radius = |session: &Session| {
            hit_line(Painter::new(), &piano, 400.0, session)
                .finish()
                .ops
                .iter()
                .find_map(|op| match op {
                    CanvasOp::Path(nsh_core::canvas::PathOp::Arc { radius, .. }) => {
                        Some(format!("{radius:?}"))
                    }
                    _ => None,
                })
        };
        let first = radius(&session);
        session.tick(100.0);
        assert_ne!(radius(&session), first);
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
        // Every key, the halo of the one the score asks for, and middle C's dot.
        assert_eq!(fills, keys + session.expected().len() + 1);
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
            let ops = staff(&picture, (1000.0, 420.0), look, None).finish().ops;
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
