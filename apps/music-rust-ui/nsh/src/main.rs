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

//! `cargo run [-- app [midi|demo]]` — the app: the library, then the player.
//! `cargo run -- ode|minuet|arabesque|glyph-proof [text|outline]` — show a score.
//! `cargo run -- play [ode|minuet|arabesque] [midi|demo] [right|left|both]` — play
//! it: the score waits for a MIDI keyboard (`midi`, the default) or plays itself
//! (`demo`), for the right hand (the default), the left one, or both.
//!
//! Runs the Rust application directly on the machine's native backend.
//! `SCORE_PNG=<file>` also writes nsh's own render of the canvas to that file
//! (on the play screen, once step `SCORE_PNG_STEP` is reached; 0 by default);
//! `SCORE_QUIT_AFTER_FIRST_FRAME=1` leaves once the score is on screen.

#![cfg_attr(target_os = "windows", windows_subsystem = "windows")]

#[cfg(target_os = "linux")]
use nsh_platform_linux as platform;
#[cfg(target_os = "macos")]
use nsh_platform_macos as platform;
#[cfg(target_os = "windows")]
use nsh_platform_windows as platform;

#[cfg(any(target_os = "linux", target_os = "macos", target_os = "windows"))]
fn main() -> std::process::ExitCode {
    use music_ui_nsh::{Content, GlyphMode, Launch, launch_with};
    use music_ui_paint::samples;

    env_logger::init();
    if music_ui_nsh::measure::on() {
        music_ui_nsh::measure::say("main");
    }
    let png = std::env::var("SCORE_PNG")
        .ok()
        .map(|path| &*Box::leak(path.into_boxed_str()));
    match std::env::args().nth(1).as_deref() {
        Some("play") => return play(png),
        None | Some("app") => return app(),
        Some(_) => {}
    }
    let mode = match std::env::args().nth(2).as_deref() {
        None | Some("text") => GlyphMode::Text,
        Some("outline") => GlyphMode::Outline,
        Some(other) => {
            eprintln!("unknown glyph mode {other:?}: expected text or outline");
            std::process::exit(2);
        }
    };
    let (content, title) = match std::env::args().nth(1).as_deref() {
        Some("ode") => (Content::Score(samples::ODE_TO_JOY), "Ode to Joy"),
        Some("minuet") => (Content::Score(samples::MINUET_IN_G), "Minuet in G"),
        Some("arabesque") => (Content::Score(samples::ARABESQUE), "Arabesque"),
        Some("glyph-proof") => (Content::GlyphProof, "Glyph proof"),
        other => {
            eprintln!(
                "unknown command {other:?}: expected app, play, ode, minuet, arabesque or glyph-proof"
            );
            std::process::exit(2);
        }
    };
    launch_with(Launch {
        content,
        mode,
        png,
        quit_after_first_frame: std::env::var_os("SCORE_QUIT_AFTER_FIRST_FRAME").is_some(),
    });

    run(title)
}

/// `app [midi|demo]`: the library, then the player.
#[cfg(any(target_os = "linux", target_os = "macos", target_os = "windows"))]
fn app() -> std::process::ExitCode {
    use music_ui_nsh::launch_app;
    use music_ui_nsh::play::Keys;

    launch_app(match std::env::args().nth(2).as_deref() {
        None | Some("midi") => Keys::Midi,
        Some("demo") => Keys::Demo,
        Some(other) => {
            eprintln!("unknown key source {other:?}: expected midi or demo");
            std::process::exit(2);
        }
    });
    run("Cymbra Music")
}

/// `play [score] [midi|demo] [right|left|both]`.
#[cfg(any(target_os = "linux", target_os = "macos", target_os = "windows"))]
fn play(png: Option<&'static str>) -> std::process::ExitCode {
    use music_ui_nsh::play::{Keys, Play, Shot};
    use music_ui_nsh::{GlyphMode, launch_play};
    use music_ui_paint::samples;
    use music_ui_play::Hands;

    let (score, title) = match std::env::args().nth(2).as_deref() {
        None | Some("ode") => (samples::ODE_TO_JOY, "Ode to Joy"),
        Some("minuet") => (samples::MINUET_IN_G, "Minuet in G"),
        Some("arabesque") => (samples::ARABESQUE, "Arabesque"),
        Some(other) => {
            eprintln!("unknown score {other:?}: expected ode, minuet or arabesque");
            std::process::exit(2);
        }
    };
    let keys = match std::env::args().nth(3).as_deref() {
        None | Some("midi") => Keys::Midi,
        Some("demo") => Keys::Demo,
        Some(other) => {
            eprintln!("unknown key source {other:?}: expected midi or demo");
            std::process::exit(2);
        }
    };
    let hands = match std::env::args().nth(4).as_deref() {
        None | Some("right") => Hands::Right,
        Some("left") => Hands::Left,
        Some("both") => Hands::Both,
        Some(other) => {
            eprintln!("unknown hands {other:?}: expected right, left or both");
            std::process::exit(2);
        }
    };
    let at_step = std::env::var("SCORE_PNG_STEP")
        .ok()
        .and_then(|step| step.parse().ok())
        .unwrap_or(0);
    launch_play(Play {
        score,
        title,
        mode: GlyphMode::Text,
        keys,
        hands,
        shot: png.map(|path| Shot { path, at_step }),
    });
    run(title)
}

#[cfg(any(target_os = "linux", target_os = "macos", target_os = "windows"))]
fn run(title: &str) -> std::process::ExitCode {
    platform::run_app(
        platform::AppSource::Rust(platform::Root::of::<music_ui_nsh::App>()),
        platform::AppOptions {
            title: format!("{title} — nsh"),
            #[cfg(any(target_os = "linux", target_os = "windows"))]
            app_id: "com.example.cymbrascorespike".to_owned(),
            size: music_ui_nsh::measure::window().unwrap_or((1180, 820)),
            ..Default::default()
        },
    )
}

/// On iOS there is no command line: the app opens on its library
/// (`music_ui_nsh::App`'s default), listening to whatever MIDI keyboard is plugged
/// into the device. `ios/bundle.sh` wraps this binary in an `.app`.
#[cfg(target_os = "ios")]
fn main() {
    // To standard error: what `simctl launch --console-pty` and Xcode show.
    env_logger::init();
    // Before the app runs: nsh decides then whether it hears of pushes.
    music_ui_nsh::apns::install();
    nsh_platform_ios::run_app(
        nsh_platform_ios::AppSource::Rust(nsh_platform_ios::Root::of::<music_ui_nsh::App>()),
        nsh_platform_ios::AppOptions::default(),
    )
}

#[cfg(not(any(
    target_os = "linux",
    target_os = "macos",
    target_os = "windows",
    target_os = "ios"
)))]
compile_error!("This binary runs on macOS, Windows, Linux and iOS.");
