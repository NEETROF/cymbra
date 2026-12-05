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

//! Outline mode (design D5): glyphs as filled paths read from the font's own
//! outlines, for a framework whose text system will not draw a music font.
//!
//! It is the shared fallback, so it lives here and not in a shell: a shell that
//! needs it calls [`Painted::with_outlined_glyphs`] and then only ever fills paths.

use ttf_parser::OutlineBuilder;

use crate::font::Metrics;
use crate::{PaintOp, Painted};

/// One step of a filled outline, in the same coordinates as every other operation
/// (points, origin top-left, y downwards).
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum PathSegment {
    MoveTo {
        x: f64,
        y: f64,
    },
    LineTo {
        x: f64,
        y: f64,
    },
    /// Quadratic Bézier through control point `(cx, cy)`.
    QuadTo {
        cx: f64,
        cy: f64,
        x: f64,
        y: f64,
    },
    /// Cubic Bézier through control points `(c1x, c1y)` and `(c2x, c2y)`.
    CubicTo {
        c1x: f64,
        c1y: f64,
        c2x: f64,
        c2y: f64,
        x: f64,
        y: f64,
    },
    Close,
}

/// Collects a glyph's outline, mapping font units (y upwards, origin on the
/// baseline) to points around the glyph's baseline origin.
struct Collector {
    origin_x: f64,
    baseline_y: f64,
    scale: f64,
    segments: Vec<PathSegment>,
}

impl Collector {
    fn x(&self, x: f32) -> f64 {
        self.origin_x + f64::from(x) * self.scale
    }

    fn y(&self, y: f32) -> f64 {
        self.baseline_y - f64::from(y) * self.scale
    }
}

impl OutlineBuilder for Collector {
    fn move_to(&mut self, x: f32, y: f32) {
        let segment = PathSegment::MoveTo {
            x: self.x(x),
            y: self.y(y),
        };
        self.segments.push(segment);
    }

    fn line_to(&mut self, x: f32, y: f32) {
        let segment = PathSegment::LineTo {
            x: self.x(x),
            y: self.y(y),
        };
        self.segments.push(segment);
    }

    fn quad_to(&mut self, x1: f32, y1: f32, x: f32, y: f32) {
        let segment = PathSegment::QuadTo {
            cx: self.x(x1),
            cy: self.y(y1),
            x: self.x(x),
            y: self.y(y),
        };
        self.segments.push(segment);
    }

    fn curve_to(&mut self, x1: f32, y1: f32, x2: f32, y2: f32, x: f32, y: f32) {
        let segment = PathSegment::CubicTo {
            c1x: self.x(x1),
            c1y: self.y(y1),
            c2x: self.x(x2),
            c2y: self.y(y2),
            x: self.x(x),
            y: self.y(y),
        };
        self.segments.push(segment);
    }

    fn close(&mut self) {
        self.segments.push(PathSegment::Close);
    }
}

impl Metrics {
    /// The outline of `ch` drawn at `font_size` points with its baseline origin at
    /// `(x, y)`. `None` for a character the font lacks or a glyph with no contour.
    pub fn outline(&self, ch: char, x: f64, y: f64, font_size: f64) -> Option<Vec<PathSegment>> {
        let face = self.face();
        let glyph = face.glyph_index(ch)?;
        let mut collector = Collector {
            origin_x: x,
            baseline_y: y,
            scale: font_size / f64::from(face.units_per_em()),
            segments: Vec::new(),
        };
        face.outline_glyph(glyph, &mut collector)?;
        Some(collector.segments)
    }
}

impl Painted {
    /// The same drawing with every [`PaintOp::Glyph`] replaced by the
    /// [`PaintOp::Outline`] of that glyph. Nothing else changes: same order, same
    /// size, same roles.
    pub fn with_outlined_glyphs(self) -> Painted {
        let metrics = Metrics::bravura();
        let ops = self
            .ops
            .into_iter()
            .map(|op| match op {
                PaintOp::Glyph {
                    ch,
                    x,
                    y,
                    font_size,
                    role,
                } => match metrics.outline(ch, x, y, font_size) {
                    Some(segments) => PaintOp::Outline { segments, role },
                    // Never reached for the engraving's glyphs (a test pins that
                    // Bravura has them all); kept as a glyph rather than dropped so
                    // a gap would show as a fallback box, not as a missing symbol.
                    None => PaintOp::Glyph {
                        ch,
                        x,
                        y,
                        font_size,
                        role,
                    },
                },
                other => other,
            })
            .collect();
        Painted { ops, ..self }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{GlyphRole, paint_score, samples, smufl};

    fn roles(painted: &Painted) -> Vec<GlyphRole> {
        painted
            .ops
            .iter()
            .filter_map(|op| match op {
                PaintOp::Glyph { role, .. } | PaintOp::Outline { role, .. } => Some(*role),
                _ => None,
            })
            .collect()
    }

    #[test]
    fn outline_mode_leaves_no_glyph_and_keeps_everything_else() {
        let text = paint_score(samples::ODE_TO_JOY, 900.0).expect("paints");
        let outlined = text.clone().with_outlined_glyphs();

        assert!(
            !outlined
                .ops
                .iter()
                .any(|op| matches!(op, PaintOp::Glyph { .. }))
        );
        assert_eq!(outlined.ops.len(), text.ops.len());
        assert_eq!(roles(&outlined), roles(&text));
        assert_eq!((outlined.width, outlined.height), (text.width, text.height));
        assert_eq!(outlined.measures, text.measures);
        // Lines are untouched, in place.
        for (before, after) in text.ops.iter().zip(&outlined.ops) {
            if matches!(before, PaintOp::Line { .. }) {
                assert_eq!(before, after);
            }
        }
    }

    #[test]
    fn outlining_is_deterministic() {
        let once = paint_score(samples::ODE_TO_JOY, 900.0)
            .expect("paints")
            .with_outlined_glyphs();
        let twice = paint_score(samples::ODE_TO_JOY, 900.0)
            .expect("paints")
            .with_outlined_glyphs();
        assert_eq!(once, twice);
    }

    /// A black note head at 48 pt (one staff space = 12 pt) is about 1.18 staff
    /// spaces wide and one tall, centred on its baseline.
    #[test]
    fn an_outline_is_placed_and_scaled_around_the_baseline_origin() {
        let metrics = Metrics::bravura();
        let segments = metrics
            .outline(smufl::NOTEHEAD_BLACK, 100.0, 200.0, 48.0)
            .expect("the note head has an outline");
        assert!(matches!(segments.first(), Some(PathSegment::MoveTo { .. })));
        assert!(matches!(segments.last(), Some(PathSegment::Close)));

        let (mut min_x, mut max_x, mut min_y, mut max_y) = (f64::MAX, f64::MIN, f64::MAX, f64::MIN);
        for segment in &segments {
            let (x, y) = match *segment {
                PathSegment::MoveTo { x, y }
                | PathSegment::LineTo { x, y }
                | PathSegment::QuadTo { x, y, .. }
                | PathSegment::CubicTo { x, y, .. } => (x, y),
                PathSegment::Close => continue,
            };
            min_x = min_x.min(x);
            max_x = max_x.max(x);
            min_y = min_y.min(y);
            max_y = max_y.max(y);
        }
        assert!(
            (min_x - 100.0).abs() < 0.5,
            "left edge at the origin: {min_x}"
        );
        assert!(
            (max_x - min_x - 1.18 * 12.0).abs() < 0.5,
            "width {}",
            max_x - min_x
        );
        assert!(
            (max_y - min_y - 12.0).abs() < 1.0,
            "height {}",
            max_y - min_y
        );
        assert!(
            ((min_y + max_y) / 2.0 - 200.0).abs() < 0.5,
            "centred on the baseline"
        );
    }

    #[test]
    fn a_character_the_font_lacks_has_no_outline() {
        assert!(
            Metrics::bravura()
                .outline('\u{10FFFF}', 0.0, 0.0, 48.0)
                .is_none()
        );
    }

    /// Why outline mode exists at all: GPUI 0.2.2 refuses to load a font with no
    /// `m` glyph, and Bravura — a music font — has none.
    #[test]
    fn bravura_has_no_latin_m() {
        assert!(!Metrics::bravura().has_glyph('m'));
    }
}
