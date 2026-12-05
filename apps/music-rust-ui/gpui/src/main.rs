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

//! `cargo run -p music-ui-gpui [-- ode|minuet|arabesque|glyph-proof [text]]`
//!
//! The optional `text` draws glyphs through GPUI's text system instead of as
//! outlines — it shows fallback boxes, which is the finding it is kept to reproduce.

use music_ui_gpui::{Content, GlyphMode, run};
use music_ui_paint::samples;

fn main() {
    let mode = match std::env::args().nth(2).as_deref() {
        Some("text") => GlyphMode::Text,
        _ => GlyphMode::Outline,
    };
    let (content, title) = match std::env::args().nth(1).as_deref() {
        None | Some("ode") => (Content::Score(samples::ODE_TO_JOY), "Ode to Joy — GPUI"),
        Some("minuet") => (Content::Score(samples::MINUET_IN_G), "Minuet in G — GPUI"),
        Some("arabesque") => (Content::Score(samples::ARABESQUE), "Arabesque — GPUI"),
        Some("glyph-proof") => (Content::GlyphProof, "Glyph proof — GPUI"),
        Some(other) => {
            eprintln!("unknown content {other:?}: expected ode, minuet, arabesque or glyph-proof");
            std::process::exit(2);
        }
    };
    run(content, mode, title);
}
