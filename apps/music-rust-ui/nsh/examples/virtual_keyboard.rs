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

//! A keyboard that is not there: a virtual CoreMIDI source that plays a score, for
//! trying the play screen with no instrument on the desk.
//!
//! ```bash
//! cargo run -- play ode                              # in one terminal
//! cargo run --example virtual_keyboard -- ode 20     # in another: the first 20 steps
//! ```
//!
//! To the play screen it is a keyboard like any other: it appears (plugged in while
//! the app runs), sends note-on and note-off bytes, and disappears when it ends.
//! It plays the right hand, which is what the play screen waits for by default.
//! Arguments: the score (`ode`, `minuet`, `arabesque`), how many steps to play (all
//! by default), and a speed factor (1 by default; 4 plays four times faster).

#[cfg(target_os = "macos")]
fn main() {
    use std::thread::sleep;
    use std::time::Duration;

    use coremidi::{Client, PacketBuffer};
    use music_ui_paint::samples;
    use music_ui_play::{Hands, Score};

    let mut args = std::env::args().skip(1);
    let bytes = match args.next().as_deref() {
        None | Some("ode") => samples::ODE_TO_JOY,
        Some("minuet") => samples::MINUET_IN_G,
        Some("arabesque") => samples::ARABESQUE,
        Some(other) => {
            eprintln!("unknown score {other:?}: expected ode, minuet or arabesque");
            std::process::exit(2);
        }
    };
    // The right hand, as the play screen asks for by default.
    let score = Score::parse(bytes)
        .expect("the sample parses")
        .for_hands(Hands::Right);
    let count = args
        .next()
        .and_then(|count| count.parse().ok())
        .unwrap_or(score.steps().len());
    let speed: f64 = args
        .next()
        .and_then(|speed| speed.parse().ok())
        .filter(|speed| *speed > 0.0)
        .unwrap_or(1.0);

    let client = Client::new("Cymbra virtual keyboard").expect("a CoreMIDI client");
    let source = client
        .virtual_source("Virtual Piano")
        .expect("a virtual source");
    // Let listeners hear that a keyboard appeared and connect to it.
    sleep(Duration::from_millis(1500));

    let steps = &score.steps()[..count.min(score.steps().len())];
    for (index, step) in steps.iter().enumerate() {
        let lasts = steps
            .get(index + 1)
            .map_or(600, |next| next.onset_ms - step.onset_ms);
        let lasts = Duration::from_secs_f64(f64::from(lasts.max(60)) / 1000.0 / speed);
        for &pitch in &step.pitches {
            let on = PacketBuffer::new(0, &[0x90, pitch, 80]);
            source.received(&on).expect("the note-on is sent");
        }
        sleep(lasts.mul_f64(0.8));
        for &pitch in &step.pitches {
            let off = PacketBuffer::new(0, &[0x80, pitch, 0]);
            source.received(&off).expect("the note-off is sent");
        }
        sleep(lasts.mul_f64(0.2));
    }
    println!("played {} steps", steps.len());
    sleep(Duration::from_millis(300));
}

#[cfg(not(target_os = "macos"))]
fn main() {
    eprintln!("the virtual keyboard is a CoreMIDI source: macOS only");
}
