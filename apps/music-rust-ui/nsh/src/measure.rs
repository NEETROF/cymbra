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
//!
//! On a phone or a tablet nothing can be read from outside the app, so on
//! Apple's systems it also says what the system knows of it: when the process
//! was started (`spawn`), and the processor time it used and the memory it
//! holds over each window (`usage`). `PERF_EXIT` has it leave once done.
//!
//! On Android an app has none of its launcher's environment and no standard
//! error anyone reads: each switch is the system property `debug.perf.<name in
//! lower case>` (`adb shell setprop debug.perf.cymbra_measure …`), and the lines
//! go to the system log under the tag `PERF`. There the app also says of itself
//! what Linux knows: its start, its processor time, and the memory it is
//! charged (its proportional set size, what `dumpsys meminfo` totals).

use std::cell::RefCell;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use crate::catalog::{self, Entry};
use crate::settings::Mode;

/// How long a piece runs before its frames are counted: past the count-in.
const SETTLE: Duration = Duration::from_secs(4);

/// One switch of a measurement: a variable of the environment, or on Android
/// the system property of the same name (see the top of this file).
fn switch(name: &str) -> Option<String> {
    #[cfg(target_os = "android")]
    return own::property(&format!("debug.perf.{}", name.to_ascii_lowercase()));
    #[cfg(not(target_os = "android"))]
    return std::env::var(name).ok();
}

/// One line where a measurement is read — standard error, or Android's log —
/// with the time it was said at.
pub fn say(what: &str) {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |since| since.as_micros());
    line(&format!("PERF {now} {what}"));
}

fn line(text: &str) {
    #[cfg(target_os = "android")]
    own::log(text);
    #[cfg(not(target_os = "android"))]
    eprintln!("{text}");
}

/// The first lines of a measured run, from the program's `main`: when the
/// system started the process, where it knows, and that `main` was reached.
///
/// Android has no `main` of the app's: there it is said when the app's view is
/// first asked for, which is as early as the app's own code runs.
pub fn begin() {
    static BEGUN: std::sync::Once = std::sync::Once::new();
    if !on() {
        return;
    }
    BEGUN.call_once(|| {
        if let Some(started) = own::started() {
            line(&format!("PERF {started} spawn"));
        }
        say("main");
    });
}

/// The last line of a measured run; the app leaves if `PERF_EXIT` says so.
pub(crate) fn done() {
    say("done");
    if switch("PERF_EXIT").is_some() {
        std::process::exit(0);
    }
}

/// The processor time this process has used so far, in seconds.
pub(crate) fn cpu_seconds() -> Option<f64> {
    own::cpu_seconds()
}

/// What a span of the process's life cost: the processor time used since
/// `before`, over how long, and the memory it holds now.
pub(crate) fn usage(before: Option<f64>, over: Duration) -> String {
    let cpu = match (before, own::cpu_seconds()) {
        (Some(before), Some(now)) => format!("{:.2}", now - before),
        _ => "unknown".to_owned(),
    };
    let memory = own::footprint_mb().map_or("unknown".to_owned(), |mb| format!("{mb:.0}"));
    format!(
        "cpu-seconds={cpu} over={:.1}s footprint-mb={memory}",
        over.as_secs_f64()
    )
}

/// The processor time of all the process's threads, in seconds.
#[cfg(any(target_vendor = "apple", target_os = "android"))]
fn processor_seconds() -> Option<f64> {
    let mut usage = std::mem::MaybeUninit::<libc::rusage>::uninit();
    // SAFETY: `getrusage` fills the structure it is given, or fails.
    let usage = unsafe {
        if libc::getrusage(libc::RUSAGE_SELF, usage.as_mut_ptr()) != 0 {
            return None;
        }
        usage.assume_init()
    };
    let seconds = |time: libc::timeval| time.tv_sec as f64 + time.tv_usec as f64 / 1e6;
    Some(seconds(usage.ru_utime) + seconds(usage.ru_stime))
}

/// What the system says of this process, on Apple's systems.
#[cfg(target_vendor = "apple")]
mod own {
    use std::ffi::c_void;

    /// When the process was started, in microseconds since 1970, by the
    /// kernel's own record of it.
    pub(super) fn started() -> Option<u128> {
        // `struct kinfo_proc` (648 bytes) begins with the start time, a
        // `timeval`: seconds in eight bytes, microseconds in the next four.
        let mut record = [0_u64; 96];
        let mut size = std::mem::size_of_val(&record);
        let mut name = [
            libc::CTL_KERN,
            libc::KERN_PROC,
            libc::KERN_PROC_PID,
            libc::c_int::try_from(std::process::id()).ok()?,
        ];
        // SAFETY: `name` has the four integers it says, and `record` the room
        // `size` says; the kernel writes at most that.
        let failed = unsafe {
            libc::sysctl(
                name.as_mut_ptr(),
                4,
                record.as_mut_ptr().cast::<c_void>(),
                &mut size,
                std::ptr::null_mut(),
                0,
            )
        };
        if failed != 0 || size < 16 {
            return None;
        }
        let (seconds, micros) = (record[0], record[1] & 0xffff_ffff);
        Some(u128::from(seconds) * 1_000_000 + u128::from(micros))
    }

    pub(super) fn cpu_seconds() -> Option<f64> {
        super::processor_seconds()
    }

    /// The memory the system charges to the process (its "physical footprint",
    /// what Xcode and Activity Monitor show), in megabytes.
    pub(super) fn footprint_mb() -> Option<f64> {
        const TASK_VM_INFO: u32 = 22;
        /// `phys_footprint` in `struct task_vm_info`, counted in 64-bit words.
        const FOOTPRINT: usize = 18;
        unsafe extern "C" {
            static mach_task_self_: u32;
            fn task_info(task: u32, flavor: u32, info: *mut i32, count: *mut u32) -> i32;
        }
        let mut info = [0_u64; 64];
        let mut count = u32::try_from(std::mem::size_of_val(&info) / 4).ok()?;
        // SAFETY: `info` has room for `count` 32-bit words, more than any
        // revision of the structure; the kernel says in `count` what it wrote.
        let failed = unsafe {
            task_info(
                mach_task_self_,
                TASK_VM_INFO,
                info.as_mut_ptr().cast::<i32>(),
                &mut count,
            )
        };
        if failed != 0 || (count as usize) < (FOOTPRINT + 1) * 2 {
            return None;
        }
        Some(info[FOOTPRINT] as f64 / 1e6)
    }
}

/// What the system says of this process, and how the app is spoken to and
/// heard, on Android.
#[cfg(target_os = "android")]
mod own {
    use std::ffi::{CString, c_char, c_int};

    /// The longest value a system property holds, and its closing zero.
    const PROPERTY: usize = 92 + 1;
    /// `ANDROID_LOG_INFO`.
    const INFO: c_int = 4;

    #[link(name = "log")]
    unsafe extern "C" {
        fn __android_log_write(priority: c_int, tag: *const c_char, text: *const c_char) -> c_int;
    }

    /// A system property, if it is set to anything.
    pub(super) fn property(name: &str) -> Option<String> {
        let name = CString::new(name).ok()?;
        let mut value = [0_u8; PROPERTY];
        // SAFETY: `value` has the room every property fits in, and the system
        // writes a zero-ended string of at most that.
        let length = unsafe {
            libc::__system_property_get(name.as_ptr(), value.as_mut_ptr().cast::<c_char>())
        };
        let length = usize::try_from(length).ok().filter(|&length| length > 0)?;
        String::from_utf8(value.get(..length)?.to_vec()).ok()
    }

    /// One line in the system's log, under the tag `PERF`.
    pub(super) fn log(text: &str) {
        let Ok(text) = CString::new(text) else {
            return;
        };
        // SAFETY: both strings are zero-ended and outlive the call.
        unsafe {
            __android_log_write(INFO, c"PERF".as_ptr(), text.as_ptr());
        }
    }

    /// Seconds on one of the system's clocks.
    fn clock(which: libc::clockid_t) -> Option<f64> {
        let mut time = std::mem::MaybeUninit::<libc::timespec>::uninit();
        // SAFETY: `clock_gettime` fills the structure it is given, or fails.
        let time = unsafe {
            if libc::clock_gettime(which, time.as_mut_ptr()) != 0 {
                return None;
            }
            time.assume_init()
        };
        Some(time.tv_sec as f64 + time.tv_nsec as f64 / 1e9)
    }

    /// When the process was started, in microseconds since 1970: the kernel
    /// keeps it in ticks since the device booted (`/proc/self/stat`).
    pub(super) fn started() -> Option<u128> {
        let stat = std::fs::read_to_string("/proc/self/stat").ok()?;
        // The fields after the name, which is in brackets and may hold spaces;
        // the start time is the 22nd of the line, the 20th after the name.
        let ticks: f64 = stat
            .rsplit_once(')')?
            .1
            .split_whitespace()
            .nth(19)?
            .parse()
            .ok()?;
        // SAFETY: `sysconf` only reads a constant of the system.
        let per_second = unsafe { libc::sysconf(libc::_SC_CLK_TCK) };
        if per_second <= 0 {
            return None;
        }
        let ago = clock(libc::CLOCK_BOOTTIME)? - ticks / per_second as f64;
        let started = clock(libc::CLOCK_REALTIME)? - ago;
        (started > 0.0).then_some((started * 1e6) as u128)
    }

    pub(super) fn cpu_seconds() -> Option<f64> {
        super::processor_seconds()
    }

    /// The memory the system charges to the process — its proportional set
    /// size, what `dumpsys meminfo` totals — in megabytes.
    pub(super) fn footprint_mb() -> Option<f64> {
        let rollup = std::fs::read_to_string("/proc/self/smaps_rollup").ok()?;
        let kibibytes: f64 = rollup
            .lines()
            .find_map(|line| line.strip_prefix("Pss:"))?
            .trim()
            .trim_end_matches("kB")
            .trim()
            .parse()
            .ok()?;
        Some(kibibytes * 1024.0 / 1e6)
    }
}

/// Elsewhere the app says nothing of itself: it is read from outside.
#[cfg(not(any(target_vendor = "apple", target_os = "android")))]
mod own {
    pub(super) fn started() -> Option<u128> {
        None
    }

    pub(super) fn cpu_seconds() -> Option<f64> {
        None
    }

    pub(super) fn footprint_mb() -> Option<f64> {
        None
    }
}

/// Whether this run is a measurement at all.
pub fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| switch("CYMBRA_MEASURE").is_some())
}

/// Whether the app runs without its three trials (`CYMBRA_ALONE`): the library
/// and the player alone, which is all the Flutter twin has (see `PERF.md`).
pub fn alone() -> bool {
    switch("CYMBRA_ALONE").is_some()
}

/// How the halos are drawn, which a measurement may change to say what they
/// cost: as the Flutter app's are, a blur (the default); not at all
/// (`CYMBRA_FLAT`); or as a few stacked outlines that look like one
/// (`CYMBRA_RINGS`). Everything else of the scene stays.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Halos {
    Blurred,
    None,
    Rings,
}

pub(crate) fn halos() -> Halos {
    static HALOS: std::sync::OnceLock<Halos> = std::sync::OnceLock::new();
    *HALOS.get_or_init(|| {
        if switch("CYMBRA_FLAT").is_some() {
            Halos::None
        } else if switch("CYMBRA_RINGS").is_some() {
            Halos::Rings
        } else {
            Halos::Blurred
        }
    })
}

/// Whether the cascade is drawn by the graphics processor (`CYMBRA_GPU`) rather
/// than on a canvas: a trial (`crate::gpu`). On Android nsh shows such a view
/// since 0.10.0.
#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
pub(crate) fn on_gpu() -> bool {
    static GPU: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *GPU.get_or_init(|| switch("CYMBRA_GPU").is_some())
}

/// Whether the cascade is drawn by a shader view (`CYMBRA_SHADER`) rather
/// than on a canvas — a trial, of the way nsh's Android backend has to the
/// graphics processor (`crate::shade`) — and how many times smaller than its
/// picture the view then is: 1 unless the switch names a larger number, for a
/// view of fewer pixels shown enlarged.
pub(crate) fn shader_zoom() -> Option<f32> {
    static SHADER: std::sync::OnceLock<Option<f32>> = std::sync::OnceLock::new();
    *SHADER.get_or_init(|| {
        let asked = switch("CYMBRA_SHADER")?;
        Some(
            asked
                .parse()
                .ok()
                .filter(|zoom| *zoom >= 1.0)
                .unwrap_or(1.0),
        )
    })
}

/// The pictures a render thread finished encoding, when a view is drawn by the
/// graphics processor: the frames [`frame`] counts are then only the main
/// thread's, which lists what to draw and draws nothing.
static DRAWN: std::sync::Mutex<Vec<Instant>> = std::sync::Mutex::new(Vec::new());

/// Whether the cascade is drawn on a surface of the app's own (`CYMBRA_SURFACE`)
/// rather than on a canvas: a trial, on Android (`android/src/surface.rs`).
#[cfg(target_os = "android")]
pub(crate) fn on_surface() -> bool {
    surface().is_some()
}

/// Whether that surface only draws what nsh's frames list
/// (`CYMBRA_SURFACE=ticks`), instead of keeping time itself between two of
/// them: the first form of the trial, kept to measure one against the other.
#[cfg(target_os = "android")]
pub(crate) fn surface_follows() -> bool {
    surface() == Some("ticks")
}

/// What `CYMBRA_SURFACE` is set to, if it is.
#[cfg(target_os = "android")]
fn surface() -> Option<&'static str> {
    static SURFACE: std::sync::OnceLock<Option<String>> = std::sync::OnceLock::new();
    SURFACE.get_or_init(|| switch("CYMBRA_SURFACE")).as_deref()
}

/// A render thread encoded a picture now.
#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
pub fn drawn() {
    if on() {
        DRAWN
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .push(Instant::now());
    }
}

/// The score a measurement opens on, and the view it is played in.
pub(crate) fn asked() -> Option<(&'static Entry, Mode)> {
    read(&switch("CYMBRA_MEASURE")?)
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
    size(&switch("CYMBRA_WINDOW")?)
}

/// `<width>x<height>`, in points.
fn size(asked: &str) -> Option<(i32, i32)> {
    let (width, height) = asked.split_once('x')?;
    let (width, height) = (width.parse().ok()?, height.parse().ok()?);
    (width > 0 && height > 0).then_some((width, height))
}

/// The size the player was given, said when it changes: the points both apps
/// have to draw must be the same.
pub(crate) fn window_is(width: f32, height: f32) {
    FRAMES.with_borrow_mut(|frames| {
        if frames.window != (width, height) {
            frames.window = (width, height);
            say(&format!("window {}x{}", width.round(), height.round()));
        }
    });
}

/// The frames of a running piece, from its first to the end of the window.
#[derive(Default)]
struct Frames {
    first: Option<Instant>,
    counted: Vec<Instant>,
    /// The processor time used when the window opened.
    cpu: Option<f64>,
    told: bool,
    /// The size last said of the player.
    window: (f32, f32),
}

thread_local! {
    static FRAMES: RefCell<Frames> = RefCell::new(Frames::default());
}

/// A frame of the running piece began at `now`. Says so once the window opens
/// (`playing`), once it closes (`played`), and then what the frames were.
pub(crate) fn frame(now: Instant, view: &str) {
    static SECONDS: std::sync::OnceLock<u64> = std::sync::OnceLock::new();
    let seconds = *SECONDS.get_or_init(|| {
        switch("PERF_SECONDS")
            .and_then(|seconds| seconds.parse().ok())
            .unwrap_or(15)
    });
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
            frames.cpu = cpu_seconds();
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
        let drawn: Vec<Instant> = DRAWN
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .iter()
            .copied()
            .filter(|&at| at >= opened && at <= now)
            .collect();
        if !drawn.is_empty() {
            let gaps = drawn
                .windows(2)
                .map(|pair| pair[1].duration_since(pair[0]).as_secs_f64() * 1000.0)
                .collect();
            say(&format!("drawn {}", summary(gaps, seconds)));
        }
        say(&format!(
            "usage {}",
            usage(frames.cpu, now.duration_since(opened))
        ));
        done();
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
    fn the_system_accounts_for_this_process() {
        let before = cpu_seconds();
        let told = usage(before, Duration::from_secs(5));
        assert!(told.contains("over=5.0s"), "{told}");
        if cfg!(target_vendor = "apple") {
            // Started in the past, has used some processor, holds some memory.
            let started = own::started().expect("the kernel knows this process");
            let now = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .expect("after 1970")
                .as_micros();
            assert!(started > 0 && started <= now);
            assert!(before.is_some_and(|seconds| seconds > 0.0));
            assert!(own::footprint_mb().is_some_and(|mb| mb > 1.0));
            assert!(!told.contains("unknown"), "{told}");
        } else {
            assert_eq!(told, "cpu-seconds=unknown over=5.0s footprint-mb=unknown");
        }
    }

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
