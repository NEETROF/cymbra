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

//! `cargo run [-- ode|minuet|arabesque|glyph-proof [text|outline]]`
//!
//! Runs the Rust application directly on the machine's native backend.
//! `SCORE_PNG=<file>` also writes nsh's own render of the canvas to that file;
//! `SCORE_QUIT_AFTER_FIRST_FRAME=1` leaves once the score is on screen.

#![cfg_attr(target_os = "windows", windows_subsystem = "windows")]

#[cfg(target_os = "linux")]
use nsh_platform_linux as platform;
#[cfg(target_os = "macos")]
use nsh_platform_macos as platform;
#[cfg(target_os = "windows")]
use nsh_platform_windows as platform;

#[cfg(any(target_os = "linux", target_os = "macos", target_os = "windows"))]
fn main() -> impl std::process::Termination {
    use music_ui_nsh::{Content, GlyphMode, Launch, launch_with};
    use music_ui_paint::samples;

    env_logger::init();
    let mode = match std::env::args().nth(2).as_deref() {
        None | Some("text") => GlyphMode::Text,
        Some("outline") => GlyphMode::Outline,
        Some(other) => {
            eprintln!("unknown glyph mode {other:?}: expected text or outline");
            std::process::exit(2);
        }
    };
    let (content, title) = match std::env::args().nth(1).as_deref() {
        None | Some("ode") => (Content::Score(samples::ODE_TO_JOY), "Ode to Joy — nsh"),
        Some("minuet") => (Content::Score(samples::MINUET_IN_G), "Minuet in G — nsh"),
        Some("arabesque") => (Content::Score(samples::ARABESQUE), "Arabesque — nsh"),
        Some("glyph-proof") => (Content::GlyphProof, "Glyph proof — nsh"),
        Some(other) => {
            eprintln!("unknown content {other:?}: expected ode, minuet, arabesque or glyph-proof");
            std::process::exit(2);
        }
    };
    let png = std::env::var("SCORE_PNG")
        .ok()
        .map(|path| &*Box::leak(path.into_boxed_str()));
    launch_with(Launch {
        content,
        mode,
        png,
        quit_after_first_frame: std::env::var_os("SCORE_QUIT_AFTER_FIRST_FRAME").is_some(),
    });

    platform::run_app(
        platform::AppSource::Rust(platform::Root::of::<music_ui_nsh::App>()),
        platform::AppOptions {
            title: title.to_owned(),
            #[cfg(any(target_os = "linux", target_os = "windows"))]
            app_id: "com.example.cymbrascorespike".to_owned(),
            size: (960, 720),
            ..Default::default()
        },
    )
}

#[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
compile_error!(
    "Run this binary on macOS, Windows or Linux; use the TSX entry with nsh run for iOS and Android."
);
