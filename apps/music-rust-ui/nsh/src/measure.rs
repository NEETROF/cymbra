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

//! The app started for a measurement nobody is there to click through
//! (PERF.md). With `CYMBRA_MEASURE` in the environment the app says on standard
//! error when things happen, as the Flutter app's twin of this file does
//! (`perf/flutter_perf_main.dart`), one line each:
//! `PERF <microseconds since 1970> <what>`.
//!
//! - `CYMBRA_MEASURE=start`: the library, and when it was first on screen;
//! - `CYMBRA_MEASURE=<score>:<cascade|staff|partition>`: that score's player at
//!   once, running without waiting for a keyboard, both hands, in that view —
//!   and its frames counted for `PERF_SECONDS` once the count-in is over.
//!
//! `CYMBRA_WINDOW=<width>x<height>` sizes the window, to give both apps the
//! same number of points to draw.

use std::cell::RefCell;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use crate::catalog::{self, Entry};
use crate::settings::Mode;

/// How long a piece runs before its frames are counted: past the count-in.
const SETTLE: Duration = Duration::from_secs(4);

/// One line on standard error, with the time it was said at.
pub fn say(what: &str) {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |since| since.as_micros());
    eprintln!("PERF {now} {what}");
}

/// Whether this run is a measurement at all.
pub fn on() -> bool {
    std::env::var_os("CYMBRA_MEASURE").is_some()
}

/// The score a measurement opens on, and the view it is played in.
pub(crate) fn asked() -> Option<(&'static Entry, Mode)> {
    read(&std::env::var("CYMBRA_MEASURE").ok()?)
}

/// `<score>:<view>`, as `CYMBRA_MEASURE` writes it.
pub(crate) fn read(asked: &str) -> Option<(&'static Entry, Mode)> {
    let (score, view) = asked.split_once(':')?;
    let mode = match view {
        "cascade" => Mode::Cascade,
        "staff" => Mode::Staff,
        "partition" => Mode::Partition,
        _ => return None,
    };
    Some((catalog::entry(score)?, mode))
}

/// The window's size, if `CYMBRA_WINDOW` names one.
pub fn window() -> Option<(i32, i32)> {
    size(&std::env::var("CYMBRA_WINDOW").ok()?)
}

/// `<width>x<height>`, in points.
fn size(asked: &str) -> Option<(i32, i32)> {
    let (width, height) = asked.split_once('x')?;
    let (width, height) = (width.parse().ok()?, height.parse().ok()?);
    (width > 0 && height > 0).then_some((width, height))
}

/// The frames of a running piece, from its first to the end of the window.
#[derive(Default)]
struct Frames {
    first: Option<Instant>,
    counted: Vec<Instant>,
    told: bool,
}

thread_local! {
    static FRAMES: RefCell<Frames> = RefCell::new(Frames::default());
}

/// A frame of the running piece began at `now`. Says so once the window opens
/// (`playing`), once it closes (`played`), and then what the frames were.
pub(crate) fn frame(now: Instant, view: &str) {
    let seconds = std::env::var("PERF_SECONDS")
        .ok()
        .and_then(|seconds| seconds.parse::<u64>().ok())
        .unwrap_or(15);
    FRAMES.with_borrow_mut(|frames| {
        if frames.told {
            return;
        }
        let first = *frames.first.get_or_insert(now);
        if now.duration_since(first) < SETTLE {
            return;
        }
        let Some(&opened) = frames.counted.first() else {
            say(&format!("playing {view}"));
            frames.counted.push(now);
            return;
        };
        if now.duration_since(opened) <= Duration::from_secs(seconds) {
            frames.counted.push(now);
            return;
        }
        frames.told = true;
        say(&format!("played {view}"));
        let gaps = frames
            .counted
            .windows(2)
            .map(|pair| pair[1].duration_since(pair[0]).as_secs_f64() * 1000.0)
            .collect();
        say(&format!("frames {}", summary(gaps, seconds)));
        say("done");
    });
}

/// What the gaps between the frames of a window of `seconds` say, in
/// milliseconds: how many frames, how far apart, and how many came late (half
/// as long again as the usual gap, or more).
pub(crate) fn summary(mut gaps: Vec<f64>, seconds: u64) -> String {
    if gaps.is_empty() {
        return "n=0".to_owned();
    }
    gaps.sort_by(f64::total_cmp);
    let of = |part: f64| gaps[((gaps.len() - 1) as f64 * part).round() as usize];
    let median = of(0.5);
    let late = gaps.iter().filter(|&&gap| gap > median * 1.5).count();
    let frames = gaps.len() + 1;
    format!(
        "n={frames} per-second={:.1} gap-median={median:.2} gap-p99={:.2} gap-max={:.2} late={late}",
        frames as f64 / seconds as f64,
        of(0.99),
        of(1.0),
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_measurement_names_a_score_of_the_library_and_a_view() {
        let (entry, mode) = read("ode-to-joy:staff").expect("a score and a view");
        assert_eq!((entry.id, mode), ("ode-to-joy", Mode::Staff));
        assert_eq!(
            read("ode-to-joy:cascade").map(|(_, mode)| mode),
            Some(Mode::Cascade)
        );
        assert_eq!(
            read("ode-to-joy:partition").map(|(_, mode)| mode),
            Some(Mode::Partition)
        );
    }

    #[test]
    fn anything_else_opens_nothing() {
        assert!(read("start").is_none());
        assert!(read("ode-to-joy").is_none());
        assert!(read("ode-to-joy:sideways").is_none());
        assert!(read("no-such-score:cascade").is_none());
    }

    #[test]
    fn a_window_is_sized_in_whole_points() {
        assert_eq!(size("800x600"), Some((800, 600)));
        assert_eq!(size("800"), None);
        assert_eq!(size("0x600"), None);
        assert_eq!(size("wide x tall"), None);
    }

    #[test]
    fn steady_frames_are_counted_and_none_is_late() {
        let said = summary(vec![10.0; 99], 1);
        assert_eq!(
            said,
            "n=100 per-second=100.0 gap-median=10.00 gap-p99=10.00 gap-max=10.00 late=0"
        );
    }

    #[test]
    fn a_frame_half_as_long_again_is_late() {
        let mut gaps = vec![10.0; 98];
        gaps.push(31.0);
        let said = summary(gaps, 1);
        assert!(said.ends_with("gap-max=31.00 late=1"), "{said}");
    }

    #[test]
    fn no_frame_is_said_plainly() {
        assert_eq!(summary(Vec::new(), 15), "n=0");
    }
}
