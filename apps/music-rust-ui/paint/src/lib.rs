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

//! Score → flat list of drawing operations, with no GUI framework in sight
//! (change: add-music-rust-ui-render-spike, design D3).
//!
//! ```text
//! bytes ─decode_and_parse─▶ ScoreDocument ─layout_systems─▶ Vec<System>
//!                                 └──────────── build ───────────┘
//!                                                │
//!                                             Painted   (this crate; tested)
//!                                    ┌───────────┴───────────┐
//!                               nsh shell               GPUI shell   (replay only)
//! ```
//!
//! Every engraving decision — where a note head goes, how long a stem is, how thick
//! a staff line is — is made here. A shell replays [`PaintOp`]s and knows nothing
//! about music: if a shell needs a number that is not in an operation, the number
//! belongs here.

mod engrave;
pub mod font;
mod outline;
pub mod samples;
pub mod smufl;

use std::fmt;

use cymbra_musicxml_core::{RejectReason, decode_and_parse, layout_systems};

pub use engrave::{STAFF_SPACE, build, is_percussion};
pub use font::{BRAVURA_OTF, FONT_FAMILY};
pub use outline::PathSegment;

/// What a line is, which fixes how it is stroked. Carried on the operation (rather
/// than a bare width) so a test can count staff lines without guessing from
/// thicknesses, and so the stroke rules stay in one table.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Stroke {
    Staff,
    Ledger,
    Bar,
    ThickBar,
    Stem,
    Beam,
    Bracket,
}

/// The inks of the engraving. A shell maps them to its theme's colours.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Tone {
    /// Notes, stems, beams, barlines.
    Ink,
    /// Staff and ledger lines, which sit behind the notes.
    Muted,
    /// What is being played: the notes expected now, and the cursor.
    Accent,
}

impl Stroke {
    /// Stroke width in points.
    pub fn width(self) -> f64 {
        let staff_spaces = match self {
            Stroke::Staff => smufl::STAFF_LINE_THICKNESS,
            Stroke::Ledger => smufl::LEGER_LINE_THICKNESS,
            Stroke::Bar => smufl::THIN_BARLINE_THICKNESS,
            Stroke::ThickBar => smufl::THICK_BARLINE_THICKNESS,
            Stroke::Stem => smufl::STEM_THICKNESS,
            Stroke::Beam => smufl::BEAM_THICKNESS,
            Stroke::Bracket => 0.35,
        };
        staff_spaces * STAFF_SPACE
    }

    pub fn tone(self) -> Tone {
        match self {
            Stroke::Staff | Stroke::Ledger => Tone::Muted,
            _ => Tone::Ink,
        }
    }

    /// Opacity in `0.0..=1.0`.
    pub fn opacity(self) -> f64 {
        match self {
            Stroke::Staff | Stroke::Bar | Stroke::ThickBar => 0.7,
            Stroke::Ledger | Stroke::Bracket => 0.8,
            Stroke::Stem | Stroke::Beam => 1.0,
        }
    }

    /// Round line caps (stems and the system bracket); every other line is butt-capped.
    pub fn round_cap(self) -> bool {
        matches!(self, Stroke::Stem | Stroke::Bracket)
    }
}

/// What a glyph is. Changes nothing about how it is drawn; it lets a test assert
/// "one note head per sounding note" and gives the next spike something to
/// highlight.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum GlyphRole {
    Clef,
    KeySignature,
    TimeSignature,
    NoteHead,
    Accidental,
    Dot,
    Flag,
    Rest,
    RepeatSign,
}

/// One drawing instruction, in points, origin top-left, y growing downwards.
#[derive(Debug, Clone, PartialEq)]
pub enum PaintOp {
    /// A straight stroke from `(x1, y1)` to `(x2, y2)`.
    Line {
        x1: f64,
        y1: f64,
        x2: f64,
        y2: f64,
        stroke: Stroke,
    },
    /// One Bravura glyph: its origin's left edge at `x`, its baseline at `y`, drawn
    /// in [`Tone::Ink`] at `font_size` points. Already resolved — never centred or
    /// measured by the shell.
    Glyph {
        ch: char,
        x: f64,
        y: f64,
        font_size: f64,
        role: GlyphRole,
    },
    /// A glyph as a closed outline, filled in [`Tone::Ink`] with the non-zero
    /// winding rule. Only produced by [`Painted::with_outlined_glyphs`].
    Outline {
        segments: Vec<PathSegment>,
        role: GlyphRole,
    },
    /// A filled ink disc (repeat-barline dots).
    Dot { cx: f64, cy: f64, r: f64 },
    /// Plain text in the interface font, semibold (volta numbers): left edge at
    /// `x`, baseline at `y`.
    Label {
        text: String,
        x: f64,
        y: f64,
        size: f64,
    },
}

/// A measure's box, in the same coordinates as the operations. Not needed to draw;
/// kept because it is what a playback cursor would be positioned from.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct MeasureRect {
    pub index: u32,
    pub x: f64,
    pub width: f64,
    pub top: f64,
    pub bottom: f64,
}

/// A drawn note head and the note it stands for: what ties a sounding note to its
/// place on the page (a cursor to put there, a head to light up).
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct HeadMark {
    /// Index of the written measure in the document.
    pub measure: u32,
    /// Index of the note in that measure's `notes`.
    pub note: u32,
    /// Index in [`Painted::ops`] of the head's operation (a glyph, or its outline:
    /// outline mode replaces operations in place, so the index holds in both).
    pub op: usize,
    /// Centre of the head, in the operations' coordinates.
    pub x: f64,
    pub y: f64,
}

/// A score ready to draw: the content size and the operations that fill it.
#[derive(Debug, Clone, PartialEq)]
pub struct Painted {
    pub width: f64,
    pub height: f64,
    pub ops: Vec<PaintOp>,
    pub measures: Vec<MeasureRect>,
    /// Every pitched note head drawn, in drawing order.
    pub heads: Vec<HeadMark>,
}

/// Why a score could not be turned into a paint list.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PaintError {
    /// The bytes are not a usable score (the shared engine's verdict).
    Rejected(RejectReason),
    /// Percussion notation: its engraving rules are deliberately not ported in this
    /// spike, and drawing it with pitched-staff assumptions would be a confident
    /// wrong rendering.
    Percussion,
}

impl fmt::Display for PaintError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            PaintError::Rejected(reason) => write!(f, "score rejected: {}", reason.code()),
            PaintError::Percussion => f.write_str("percussion notation is not supported"),
        }
    }
}

impl std::error::Error for PaintError {}

/// The whole pipeline a shell needs: score bytes and an available width in, a paint
/// list out. Parsing and system breaking are the shared engine's; only the
/// engraving is this crate's.
pub fn paint_score(bytes: &[u8], width: f64) -> Result<Painted, PaintError> {
    let document = decode_and_parse(bytes).map_err(PaintError::Rejected)?;
    let systems = layout_systems(&document, width);
    build(&document, &systems, width).ok_or(PaintError::Percussion)
}

/// The glyph proof (tasks 1.4 and 2.3): a five-line staff with one treble clef and
/// one black note head, at four times the engraving size so a fallback box cannot
/// be mistaken for a note. It is a paint list like any other, so both shells show
/// the very same picture — and so the proof exercises the replay code the score
/// will use, not a one-off drawing.
pub fn glyph_proof(width: f64) -> Painted {
    let space = 4.0 * STAFF_SPACE;
    let bottom = 420.0;
    let mut ops: Vec<PaintOp> = (0..5)
        .map(|i| PaintOp::Line {
            x1: 40.0,
            y1: bottom - f64::from(i) * space,
            x2: width - 40.0,
            y2: bottom - f64::from(i) * space,
            stroke: Stroke::Staff,
        })
        .collect();
    // The clef sits on the G line (second from the bottom), the note head on the
    // middle line: SMuFL puts each glyph's origin on its own reference line.
    ops.push(PaintOp::Glyph {
        ch: smufl::G_CLEF,
        x: 70.0,
        y: bottom - space,
        font_size: space * 4.0,
        role: GlyphRole::Clef,
    });
    ops.push(PaintOp::Glyph {
        ch: smufl::NOTEHEAD_BLACK,
        x: 330.0,
        y: bottom - 2.0 * space,
        font_size: space * 4.0,
        role: GlyphRole::NoteHead,
    });
    Painted {
        width,
        height: 560.0,
        ops,
        measures: Vec::new(),
        heads: Vec::new(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_glyph_proof_is_a_staff_a_clef_and_a_note_head() {
        let proof = glyph_proof(600.0);
        let staff_lines = proof
            .ops
            .iter()
            .filter(|op| {
                matches!(
                    op,
                    PaintOp::Line {
                        stroke: Stroke::Staff,
                        ..
                    }
                )
            })
            .count();
        let glyphs: Vec<char> = proof
            .ops
            .iter()
            .filter_map(|op| match op {
                PaintOp::Glyph { ch, .. } => Some(*ch),
                _ => None,
            })
            .collect();
        assert_eq!(staff_lines, 5);
        assert_eq!(glyphs, [smufl::G_CLEF, smufl::NOTEHEAD_BLACK]);
        assert_eq!((proof.width, proof.height), (600.0, 560.0));
    }

    #[test]
    fn strokes_carry_the_reference_painter_s_widths_and_inks() {
        assert!((Stroke::Staff.width() - 0.13 * STAFF_SPACE).abs() < 1e-9);
        assert!((Stroke::Beam.width() - 0.5 * STAFF_SPACE).abs() < 1e-9);
        assert!((Stroke::Bracket.width() - 0.35 * STAFF_SPACE).abs() < 1e-9);
        assert!(Stroke::ThickBar.width() > Stroke::Bar.width());
        assert!(Stroke::Ledger.width() > Stroke::Stem.width());

        assert_eq!(Stroke::Staff.tone(), Tone::Muted);
        assert_eq!(Stroke::Ledger.tone(), Tone::Muted);
        assert_eq!(Stroke::Stem.tone(), Tone::Ink);

        assert_eq!(Stroke::Staff.opacity(), 0.7);
        assert_eq!(Stroke::Ledger.opacity(), 0.8);
        assert_eq!(Stroke::Beam.opacity(), 1.0);

        assert!(Stroke::Stem.round_cap());
        assert!(Stroke::Bracket.round_cap());
        assert!(!Stroke::Beam.round_cap());
    }

    #[test]
    fn bytes_that_are_not_a_score_are_rejected_not_drawn() {
        // Which reason the engine gives is its business; that it is a rejection is ours.
        assert!(matches!(
            paint_score(b"not a score", 900.0),
            Err(PaintError::Rejected(_))
        ));
        assert_eq!(
            PaintError::Rejected(RejectReason::Unparseable).to_string(),
            "score rejected: unparseable"
        );
    }

    #[test]
    fn a_percussion_score_is_refused() {
        assert_eq!(
            paint_score(samples::ROCK_BASIQUE, 900.0),
            Err(PaintError::Percussion)
        );
        assert_eq!(
            PaintError::Percussion.to_string(),
            "percussion notation is not supported"
        );
    }
}
