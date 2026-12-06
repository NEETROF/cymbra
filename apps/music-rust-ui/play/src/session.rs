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

//! A play session in time: a playhead that runs through the score, the way the
//! app's player does (`apps/music/lib/state/player_notifier.dart`).
//!
//! Two ways of playing, chosen by [`Session::set_wait`]:
//!
//! - **Wait mode** (the default): the playhead stops at every onset until each of
//!   its keys has been struck — in any order, and without having to hold them. A
//!   key struck a little early counts; so does one struck early and still held on
//!   arrival; a repeated note needs a fresh attack. A wrong key is counted while
//!   the score is waiting and changes nothing else.
//! - **Free run**: the playhead never stops. A key is a hit when its note starts
//!   within [`LATE_MS`] of it, a wrong note otherwise; a note nobody played is
//!   missed. Starting from the top is preceded by a countdown.
//!
//! Nothing here knows what a frame or a MIDI port is: a shell calls [`Session::tick`]
//! with the time that passed and [`Session::note_on`] with the keys it receives.

use crate::Score;

/// The hand a note is written for: the upper staff is the right hand's.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Hand {
    Right,
    Left,
}

/// One note of the score in time. A tied note is one note, as long as its chain.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct TimedKey {
    pub pitch: u8,
    pub onset_ms: f64,
    pub duration_ms: f64,
    pub hand: Hand,
}

/// The whole score in time, both hands.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Timeline {
    /// By onset.
    pub notes: Vec<TimedKey>,
    /// When each played measure starts.
    pub measure_start_ms: Vec<f64>,
    pub end_ms: f64,
}

/// The playhead starts this long before the first note.
pub const LEAD_IN_MS: f64 = 1000.0;
/// Free run from the top counts "3, 2, 1, GO" first: three seconds and 700 ms.
pub const COUNTDOWN_MS: f64 = 3700.0;
/// Wait mode: a key struck this long before its note counts for it.
pub const EARLY_MS: f64 = 250.0;
/// Free run: how far from its note a key may be struck.
pub const LATE_MS: f64 = 160.0;
/// Free run: a key within this of its note is perfectly timed.
pub const PERFECT_MS: f64 = 40.0;
/// Free run: within this, well timed; further, early or late.
pub const GOOD_MS: f64 = 90.0;
/// Wait mode: a key struck within this of the score stopping is perfectly timed.
pub const WAIT_PERFECT_MS: f64 = 120.0;
/// Wait mode: within this, well timed; later, late.
pub const WAIT_GOOD_MS: f64 = 300.0;
/// How long a spark lasts.
pub const SPARK_MS: f64 = 600.0;
/// One breath of the keys the score waits for.
pub const PULSE_MS: f64 = 1100.0;
/// Rewind goes to the previous bar when the playhead is this close to its own.
const SAME_BAR_MS: f64 = 300.0;

pub const SLOWEST: f64 = 0.25;
pub const FASTEST: f64 = 2.0;
pub const SPEED_STEP: f64 = 0.25;

/// What a struck key was.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Struck {
    /// One of the keys asked for.
    Hit,
    /// A key the score did not ask for, counted.
    Wrong,
    /// Nothing to judge it against: paused, counting down, finished, or simply
    /// early.
    Unjudged,
}

/// How a judged key was timed, for the spark at the foot of its column.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Verdict {
    Perfect,
    Good,
    Early,
    Late,
    /// Free run went past a key nobody struck.
    Missed,
    /// A key the score did not ask for.
    Wrong,
}

impl Verdict {
    /// Free run: by how far from its note a key was struck, early being negative.
    fn of_offset(ms: f64) -> Self {
        match ms {
            ms if ms.abs() <= PERFECT_MS => Verdict::Perfect,
            ms if ms.abs() <= GOOD_MS => Verdict::Good,
            ms if ms < 0.0 => Verdict::Early,
            _ => Verdict::Late,
        }
    }

    /// Wait mode: by how long the score had been waiting.
    fn of_reaction(ms: f64) -> Self {
        match ms {
            ms if ms <= WAIT_PERFECT_MS => Verdict::Perfect,
            ms if ms <= WAIT_GOOD_MS => Verdict::Good,
            _ => Verdict::Late,
        }
    }
}

/// A key that was just judged: the ring that opens and fades at the foot of its
/// column.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Spark {
    pub pitch: u8,
    pub verdict: Verdict,
    /// How far through its fade it is, from 0 to 1.
    pub age: f64,
}

#[derive(Debug, Clone, Copy, PartialEq)]
struct Judged {
    pitch: u8,
    verdict: Verdict,
    /// On the session's own clock.
    at_ms: f64,
}

/// What was played so far.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct Tally {
    pub hit: u32,
    pub wrong: u32,
    pub missed: u32,
}

impl Tally {
    /// The share of right keys among everything judged, as a percentage.
    pub fn accuracy(self) -> u32 {
        let judged = self.hit + self.wrong + self.missed;
        if judged == 0 {
            return 0;
        }
        (f64::from(self.hit) * 100.0 / f64::from(judged)).round() as u32
    }
}

#[derive(Debug, Clone, PartialEq)]
struct Key {
    pitch: u8,
    hand: Hand,
    done: bool,
}

#[derive(Debug, Clone, PartialEq)]
struct Onset {
    ms: f64,
    keys: Vec<Key>,
}

impl Onset {
    fn all_done(&self) -> bool {
        self.keys.iter().all(|key| key.done)
    }
}

/// One go at a score, for the hands its [`Score`] was made for.
#[derive(Debug, Clone, PartialEq)]
pub struct Session {
    notes: Vec<TimedKey>,
    onsets: Vec<Onset>,
    measure_start_ms: Vec<f64>,
    /// How long a beat lasts at the score's own tempo.
    beat_ms: f64,
    start_ms: f64,
    end_ms: f64,
    elapsed_ms: f64,
    countdown_ms: f64,
    playing: bool,
    wait: bool,
    speed: f64,
    /// The first onset the playhead has not passed.
    next: usize,
    blocked: bool,
    finished: bool,
    /// Keys down now, and those among them struck since the last onset passed.
    held: Vec<u8>,
    fresh: Vec<u8>,
    tally: Tally,
    /// Real time spent playing, whatever the speed: what sparks fade by.
    clock_ms: f64,
    /// How long the score has been waiting at the onset it is blocked at.
    waited_ms: f64,
    judged: Vec<Judged>,
    /// Right keys in a row.
    streak: u32,
}

/// What the playhead went over between two moments: see [`Session::passed`].
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct Passed {
    /// The keys of the notes that begin.
    pub starts: Vec<u8>,
    /// The keys of the notes that end.
    pub stops: Vec<u8>,
    /// One entry per beat, `true` for the first beat of a bar.
    pub beats: Vec<bool>,
}

impl Session {
    /// Paused at the lead-in, in wait mode, at the score's own tempo.
    pub fn new(score: &Score) -> Self {
        let hands = score.hands();
        let timeline = score.timeline();
        let notes: Vec<TimedKey> = timeline
            .notes
            .iter()
            .filter(|note| hands.takes(note.hand))
            .copied()
            .collect();
        let onsets: Vec<Onset> = score
            .steps()
            .iter()
            .map(|step| {
                let ms = f64::from(step.onset_ms);
                Onset {
                    ms,
                    keys: step
                        .pitches
                        .iter()
                        .map(|&pitch| Key {
                            pitch,
                            hand: notes
                                .iter()
                                .find(|note| {
                                    note.pitch == pitch && (note.onset_ms - ms).abs() < 1.5
                                })
                                .map_or(Hand::Right, |note| note.hand),
                            done: false,
                        })
                        .collect(),
                }
            })
            .collect();
        let first = onsets.first().map_or(0.0, |onset| onset.ms);
        let start_ms = first - LEAD_IN_MS;
        let end_ms = notes
            .iter()
            .map(|note| note.onset_ms + note.duration_ms)
            .fold(first, f64::max);
        Self {
            notes,
            onsets,
            measure_start_ms: timeline.measure_start_ms.clone(),
            beat_ms: 60_000.0 / f64::from(score.bpm().max(1)),
            start_ms,
            end_ms,
            elapsed_ms: start_ms,
            countdown_ms: 0.0,
            playing: false,
            wait: true,
            speed: 1.0,
            next: 0,
            blocked: false,
            finished: false,
            held: Vec::new(),
            fresh: Vec::new(),
            tally: Tally::default(),
            clock_ms: 0.0,
            waited_ms: 0.0,
            judged: Vec::new(),
            streak: 0,
        }
    }

    // What a shell plays from.

    /// What the playhead went over since it was at `from` (an earlier
    /// [`Session::elapsed_ms`]): the notes that begin, the notes that end, and the
    /// beats — what the score sounds like, for a shell that has a synthesizer.
    ///
    /// A note begins when the playhead *leaves* its onset, so that in wait mode it
    /// sounds once its keys are down, not while the score is still waiting for
    /// them; it ends when the playhead *reaches* its end. Nothing is passed while
    /// the playhead stands still or after it went back.
    pub fn passed(&self, from: f64) -> Passed {
        let to = self.elapsed_ms;
        let mut passed = Passed::default();
        if to <= from {
            return passed;
        }
        for note in &self.notes {
            let end = note.onset_ms + note.duration_ms;
            if from < end && end <= to {
                passed.stops.push(note.pitch);
            }
            if from <= note.onset_ms && note.onset_ms < to {
                passed.starts.push(note.pitch);
            }
        }
        let mut beat = (from / self.beat_ms).ceil();
        while beat * self.beat_ms < to {
            let at = beat * self.beat_ms;
            let accent = self
                .measure_start_ms
                .iter()
                .any(|&bar| (bar - at).abs() < 1.0);
            passed.beats.push(accent);
            beat += 1.0;
        }
        passed
    }

    // What a shell draws from.

    /// The notes of the hands being played, by onset.
    pub fn notes(&self) -> &[TimedKey] {
        &self.notes
    }

    /// Where the playhead is, in the score's own milliseconds.
    pub fn elapsed_ms(&self) -> f64 {
        self.elapsed_ms
    }

    pub fn is_playing(&self) -> bool {
        self.playing
    }

    /// Stopped at an onset, waiting for its keys.
    pub fn is_blocked(&self) -> bool {
        self.blocked
    }

    pub fn is_finished(&self) -> bool {
        self.finished
    }

    pub fn waits(&self) -> bool {
        self.wait
    }

    pub fn speed(&self) -> f64 {
        self.speed
    }

    pub fn tally(&self) -> Tally {
        self.tally
    }

    /// The keys judged a moment ago, oldest first.
    pub fn sparks(&self) -> impl Iterator<Item = Spark> + '_ {
        self.judged.iter().filter_map(|judged| {
            let age = (self.clock_ms - judged.at_ms) / SPARK_MS;
            (age < 1.0).then_some(Spark {
                pitch: judged.pitch,
                verdict: judged.verdict,
                age: age.max(0.0),
            })
        })
    }

    /// The breath of the keys the score waits for: 0 to 1 and back while it is
    /// stopped at an onset, 0 otherwise.
    pub fn pulse(&self) -> f64 {
        if !self.blocked {
            return 0.0;
        }
        0.5 - 0.5 * (std::f64::consts::TAU * self.waited_ms / PULSE_MS).cos()
    }

    /// How many right keys in a row, up to now.
    pub fn streak(&self) -> u32 {
        self.streak
    }

    fn judge(&mut self, pitch: u8, verdict: Verdict) {
        self.streak = match verdict {
            Verdict::Missed | Verdict::Wrong => 0,
            _ => self.streak + 1,
        };
        let now = self.clock_ms;
        self.judged.retain(|judged| now - judged.at_ms < SPARK_MS);
        self.judged.push(Judged {
            pitch,
            verdict,
            at_ms: now,
        });
    }

    /// The keys held down now.
    pub fn held(&self) -> &[u8] {
        &self.held
    }

    /// How far through the piece the playhead is, from 0 to 1.
    pub fn progress(&self) -> f64 {
        let length = self.end_ms - self.start_ms;
        if length <= 0.0 {
            return 0.0;
        }
        ((self.elapsed_ms - self.start_ms) / length).clamp(0.0, 1.0)
    }

    /// The step the playhead is at or heading for: an index into the score's
    /// steps, `None` once every one is passed.
    pub fn current_step(&self) -> Option<usize> {
        (self.next < self.onsets.len()).then_some(self.next)
    }

    /// The keys to strike next and still missing, with their hands, ascending.
    pub fn expected(&self) -> Vec<(u8, Hand)> {
        self.onsets.get(self.next).map_or_else(Vec::new, |onset| {
            onset
                .keys
                .iter()
                .filter(|key| !key.done)
                .map(|key| (key.pitch, key.hand))
                .collect()
        })
    }

    /// When the next step is due, in the score's milliseconds.
    pub fn next_onset_ms(&self) -> Option<f64> {
        self.onsets.get(self.next).map(|onset| onset.ms)
    }

    /// What the countdown shows, while it runs.
    pub fn countdown(&self) -> Option<&'static str> {
        match self.countdown_ms {
            ms if ms <= 0.0 => None,
            ms if ms > 2700.0 => Some("3"),
            ms if ms > 1700.0 => Some("2"),
            ms if ms > 700.0 => Some("1"),
            _ => Some("GO"),
        }
    }

    // The transport.

    /// Start, or carry on. From the top in free run, after a countdown; after the
    /// end, from the top again.
    pub fn play(&mut self) {
        if self.finished {
            self.rewind_to_start();
        }
        if !self.wait && self.elapsed_ms <= self.start_ms {
            self.countdown_ms = COUNTDOWN_MS;
        }
        self.playing = true;
    }

    pub fn pause(&mut self) {
        self.playing = false;
        self.countdown_ms = 0.0;
        self.blocked = false;
    }

    pub fn toggle(&mut self) {
        if self.playing {
            self.pause();
        } else {
            self.play();
        }
    }

    /// Back to the top, playing.
    pub fn restart(&mut self) {
        self.rewind_to_start();
        self.play();
    }

    /// Back to the start of the bar — of the one before when the playhead has
    /// hardly left it. Playing or paused stays as it is.
    pub fn rewind_bar(&mut self) {
        let here = self.elapsed_ms;
        let bar = self
            .measure_start_ms
            .iter()
            .rposition(|&start| start <= here);
        let to = match bar {
            Some(bar) if here - self.measure_start_ms[bar] <= SAME_BAR_MS && bar > 0 => {
                self.measure_start_ms[bar - 1]
            }
            Some(bar) => self.measure_start_ms[bar],
            None => self.start_ms,
        };
        // The first bar is entered through the lead-in.
        self.seek(if to <= self.start_ms + LEAD_IN_MS {
            self.start_ms
        } else {
            to
        });
    }

    /// The playhead's rate: 1 is the score's tempo.
    pub fn set_speed(&mut self, speed: f64) {
        self.speed = speed.clamp(SLOWEST, FASTEST);
    }

    pub fn faster(&mut self) {
        self.set_speed(self.speed + SPEED_STEP);
    }

    pub fn slower(&mut self) {
        self.set_speed(self.speed - SPEED_STEP);
    }

    pub fn set_wait(&mut self, wait: bool) {
        self.wait = wait;
        self.blocked = false;
    }

    fn rewind_to_start(&mut self) {
        self.seek(self.start_ms);
        self.tally = Tally::default();
        self.judged.clear();
        self.streak = 0;
    }

    fn seek(&mut self, ms: f64) {
        self.elapsed_ms = ms;
        self.next = self.onsets.partition_point(|onset| onset.ms < ms);
        for onset in &mut self.onsets[self.next..] {
            for key in &mut onset.keys {
                key.done = false;
            }
        }
        self.blocked = false;
        self.finished = false;
        self.countdown_ms = 0.0;
        self.fresh.clear();
    }

    // Time and keys.

    /// `real_ms` of wall-clock time passed.
    pub fn tick(&mut self, real_ms: f64) {
        if !self.playing || real_ms <= 0.0 {
            return;
        }
        self.clock_ms += real_ms;
        let (passed_ms, was_blocked) = (real_ms, self.blocked);
        let mut real_ms = real_ms;
        if self.countdown_ms > 0.0 {
            // The countdown is in real time, whatever the speed.
            self.countdown_ms -= real_ms;
            if self.countdown_ms > 0.0 {
                return;
            }
            real_ms = -self.countdown_ms;
            self.countdown_ms = 0.0;
        }
        let mut target = self.elapsed_ms + real_ms * self.speed;
        if self.wait {
            self.blocked = false;
            while let Some(onset) = self.onsets.get_mut(self.next) {
                if onset.ms > target {
                    break;
                }
                // Arriving: a key struck early and still down counts.
                let mut arrived = Vec::new();
                for key in onset.keys.iter_mut().filter(|key| !key.done) {
                    if let Some(at) = self.fresh.iter().position(|&pitch| pitch == key.pitch) {
                        self.fresh.swap_remove(at);
                        key.done = true;
                        self.tally.hit += 1;
                        arrived.push(key.pitch);
                    }
                }
                let (all_done, at) = (onset.all_done(), onset.ms);
                for pitch in arrived {
                    self.judge(pitch, Verdict::Perfect);
                }
                if all_done {
                    self.next += 1;
                    self.fresh.clear();
                } else {
                    target = at;
                    self.blocked = true;
                    break;
                }
            }
            self.waited_ms = if self.blocked && was_blocked {
                self.waited_ms + passed_ms
            } else {
                0.0
            };
        } else {
            while let Some(onset) = self.onsets.get(self.next) {
                if onset.ms + LATE_MS >= target {
                    break;
                }
                self.miss(self.next);
                self.pass();
            }
        }
        self.elapsed_ms = target;
        if self.elapsed_ms >= self.end_ms && !self.blocked {
            self.elapsed_ms = self.end_ms;
            // Whatever free run left unplayed at the very end.
            for onset in self.next..self.onsets.len() {
                self.miss(onset);
            }
            self.next = self.onsets.len();
            self.playing = false;
            self.finished = true;
        }
    }

    /// Nobody struck what is left of `onset`.
    fn miss(&mut self, onset: usize) {
        let left: Vec<u8> = self.onsets[onset]
            .keys
            .iter()
            .filter(|key| !key.done)
            .map(|key| key.pitch)
            .collect();
        self.tally.missed += left.len() as u32;
        for pitch in left {
            self.judge(pitch, Verdict::Missed);
        }
    }

    /// An onset is behind: attacks made for it are spent.
    fn pass(&mut self) {
        self.next += 1;
        self.fresh.clear();
    }

    /// A key went down.
    pub fn note_on(&mut self, pitch: u8) -> Struck {
        if !self.held.contains(&pitch) {
            self.held.push(pitch);
        }
        if !self.playing || self.countdown_ms > 0.0 {
            return Struck::Unjudged;
        }
        if self.wait {
            self.wait_mode_key(pitch)
        } else {
            self.free_run_key(pitch)
        }
    }

    fn wait_mode_key(&mut self, pitch: u8) -> Struck {
        let (elapsed, blocked) = (self.elapsed_ms, self.blocked);
        let Some(onset) = self.onsets.get_mut(self.next) else {
            return Struck::Unjudged;
        };
        let near = blocked || onset.ms - elapsed <= EARLY_MS;
        let asked = onset
            .keys
            .iter_mut()
            .find(|key| key.pitch == pitch && !key.done);
        match asked {
            Some(key) if near => {
                key.done = true;
                self.tally.hit += 1;
                let all_done = onset.all_done();
                let verdict = if blocked {
                    Verdict::of_reaction(self.waited_ms)
                } else {
                    Verdict::Perfect
                };
                self.judge(pitch, verdict);
                if blocked && all_done {
                    self.blocked = false;
                    self.pass();
                }
                Struck::Hit
            }
            _ if blocked => {
                self.tally.wrong += 1;
                self.judge(pitch, Verdict::Wrong);
                Struck::Wrong
            }
            _ => {
                // Too early to judge: it counts if it is still down on arrival.
                self.fresh.push(pitch);
                Struck::Unjudged
            }
        }
    }

    fn free_run_key(&mut self, pitch: u8) -> Struck {
        let elapsed = self.elapsed_ms;
        let asked = self.onsets[self.next..]
            .iter_mut()
            .take_while(|onset| onset.ms - elapsed <= LATE_MS)
            .find_map(|onset| {
                let ms = onset.ms;
                onset
                    .keys
                    .iter_mut()
                    .find(|key| key.pitch == pitch && !key.done)
                    .map(|key| (key, ms))
            });
        match asked {
            Some((key, ms)) => {
                key.done = true;
                self.tally.hit += 1;
                self.judge(pitch, Verdict::of_offset(elapsed - ms));
                Struck::Hit
            }
            None => {
                self.tally.wrong += 1;
                self.judge(pitch, Verdict::Wrong);
                Struck::Wrong
            }
        }
    }

    /// A key went up.
    pub fn note_off(&mut self, pitch: u8) {
        self.held.retain(|&held| held != pitch);
        self.fresh.retain(|&fresh| fresh != pitch);
    }
}

#[cfg(test)]
mod tests {
    use music_ui_paint::samples;

    use super::*;
    use crate::Hands;

    fn ode(hands: Hands) -> Session {
        Session::new(
            &Score::parse(samples::ODE_TO_JOY)
                .expect("the sample parses")
                .for_hands(hands),
        )
    }

    /// Run the clock in frames until `done` or five minutes have passed.
    fn run(session: &mut Session, mut done: impl FnMut(&Session) -> bool) {
        for _ in 0..18_000 {
            if done(session) {
                return;
            }
            session.tick(16.0);
        }
        panic!("the session never got there: {session:?}");
    }

    #[test]
    fn a_session_starts_paused_a_second_before_the_first_note() {
        let session = ode(Hands::Right);
        assert!(!session.is_playing());
        assert_eq!(session.elapsed_ms(), -LEAD_IN_MS);
        assert_eq!(session.expected(), vec![(64, Hand::Right)]);
        assert_eq!(session.current_step(), Some(0));
        assert_eq!(session.progress(), 0.0);
    }

    #[test]
    fn wait_mode_stops_at_each_onset_until_its_keys_are_struck() {
        let mut session = ode(Hands::Both);
        session.play();
        assert_eq!(session.countdown(), None, "wait mode has no countdown");
        run(&mut session, Session::is_blocked);
        assert_eq!(session.elapsed_ms(), 0.0);
        session.tick(5000.0);
        assert_eq!(session.elapsed_ms(), 0.0, "it waits as long as it takes");

        // A key the chord does not hold is wrong, and only counted.
        assert_eq!(session.note_on(61), Struck::Wrong);
        // The chord, in any order, without holding the keys.
        let chord: Vec<u8> = session.expected().iter().map(|key| key.0).collect();
        assert_eq!(chord, vec![48, 55, 64]);
        for &pitch in chord.iter().rev() {
            assert!(session.is_blocked());
            assert_eq!(session.note_on(pitch), Struck::Hit);
            session.note_off(pitch);
        }
        assert!(!session.is_blocked());
        assert_eq!(session.current_step(), Some(1));
        assert_eq!(
            session.tally(),
            Tally {
                hit: 3,
                wrong: 1,
                missed: 0
            }
        );

        // The playhead travels to the next note, and waits there.
        run(&mut session, Session::is_blocked);
        assert_eq!(session.expected(), vec![(64, Hand::Right)]);
    }

    #[test]
    fn a_key_struck_a_little_early_counts_and_a_repeated_note_needs_a_new_attack() {
        let mut session = ode(Hands::Right);
        session.play();
        // 100 ms before the first note: already good.
        run(&mut session, |session| session.elapsed_ms() >= -100.0);
        assert_eq!(session.note_on(64), Struck::Hit);
        // Held through the next E: the same attack does not count twice.
        run(&mut session, Session::is_blocked);
        assert_eq!(session.current_step(), Some(1));
        session.note_off(64);
        assert_eq!(session.note_on(64), Struck::Hit);
        assert!(!session.is_blocked());
    }

    #[test]
    fn a_key_struck_early_and_still_held_on_arrival_counts() {
        let mut session = ode(Hands::Right);
        session.play();
        // Far too early to be judged…
        assert_eq!(session.note_on(64), Struck::Unjudged);
        // …but still down when the playhead gets to the note: no stop.
        run(&mut session, |session| session.current_step() == Some(1));
        assert!(!session.is_blocked());
        assert_eq!(session.tally().hit, 1);
    }

    #[test]
    fn free_run_counts_down_then_never_stops() {
        let mut session = ode(Hands::Right);
        session.set_wait(false);
        session.play();
        assert_eq!(session.countdown(), Some("3"));
        // A key during the countdown is a warm-up.
        assert_eq!(session.note_on(64), Struck::Unjudged);
        session.note_off(64);
        session.tick(1100.0);
        assert_eq!(session.countdown(), Some("2"));
        session.tick(1000.0);
        assert_eq!(session.countdown(), Some("1"));
        session.tick(1000.0);
        assert_eq!(session.countdown(), Some("GO"));
        assert_eq!(session.elapsed_ms(), -LEAD_IN_MS, "the score has not moved");
        session.tick(700.0);
        assert_eq!(session.countdown(), None);

        // On the first note: a hit. Then nothing: the notes go by, missed.
        run(&mut session, |session| session.elapsed_ms() >= 0.0);
        assert_eq!(session.note_on(64), Struck::Hit);
        assert_eq!(session.note_on(30), Struck::Wrong);
        run(&mut session, Session::is_finished);
        assert!(!session.is_playing());
        let tally = session.tally();
        assert_eq!((tally.hit, tally.wrong), (1, 1));
        let asked: usize = session.onsets.iter().map(|onset| onset.keys.len()).sum();
        assert_eq!(tally.missed as usize + 1, asked);
        assert_eq!(session.progress(), 1.0);
    }

    #[test]
    fn speed_scales_the_playhead_and_is_bounded() {
        let mut session = ode(Hands::Right);
        session.set_wait(false);
        session.set_speed(9.0);
        assert_eq!(session.speed(), FASTEST);
        session.slower();
        assert_eq!(session.speed(), 1.75);
        session.set_speed(0.0);
        assert_eq!(session.speed(), SLOWEST);
        session.faster();
        assert_eq!(session.speed(), 0.5);
        session.play();
        session.tick(COUNTDOWN_MS);
        session.tick(400.0);
        assert_eq!(session.elapsed_ms(), -LEAD_IN_MS + 200.0);
    }

    #[test]
    fn restart_and_rewind_move_the_playhead_back() {
        let mut session = ode(Hands::Right);
        session.play();
        // Play five notes of the tune.
        for _ in 0..5 {
            run(&mut session, Session::is_blocked);
            let pitch = session.expected()[0].0;
            session.note_on(pitch);
            session.note_off(pitch);
        }
        assert_eq!(session.current_step(), Some(5));
        // Well into the second bar: back to its first note.
        run(&mut session, Session::is_blocked);
        session.rewind_bar();
        assert_eq!(session.current_step(), Some(4));
        assert!(session.is_playing(), "rewinding does not pause");
        // Hardly in it: back to the bar before, which is the lead-in.
        session.rewind_bar();
        assert_eq!(session.current_step(), Some(0));
        assert_eq!(session.elapsed_ms(), -LEAD_IN_MS);

        session.pause();
        session.restart();
        assert!(session.is_playing());
        assert_eq!(session.tally(), Tally::default());
        assert_eq!(session.expected(), vec![(64, Hand::Right)]);
    }

    #[test]
    fn playing_every_note_finishes_the_piece_with_a_full_score() {
        let mut session = ode(Hands::Both);
        session.set_speed(FASTEST);
        session.play();
        run(&mut session, |session| {
            session.is_finished() || session.is_blocked()
        });
        while !session.is_finished() {
            for (pitch, _) in session.expected() {
                assert_eq!(session.note_on(pitch), Struck::Hit);
                session.note_off(pitch);
            }
            run(&mut session, |session| {
                session.is_finished() || session.is_blocked()
            });
        }
        assert_eq!(session.tally().accuracy(), 100);
        assert_eq!(session.current_step(), None);
        // Play again starts from the top.
        session.play();
        assert!(session.is_playing());
        assert_eq!(session.current_step(), Some(0));
    }

    #[test]
    fn each_hand_has_its_own_notes_and_colour() {
        let left = ode(Hands::Left);
        assert!(left.notes().iter().all(|note| note.hand == Hand::Left));
        assert_eq!(left.expected(), vec![(48, Hand::Left), (55, Hand::Left)]);
        let both = ode(Hands::Both);
        assert_eq!(
            both.expected(),
            vec![(48, Hand::Left), (55, Hand::Left), (64, Hand::Right)]
        );
        assert_eq!(
            both.notes().len(),
            left.notes().len() + ode(Hands::Right).notes().len()
        );
    }

    #[test]
    fn free_run_judges_each_key_by_how_far_from_its_note_it_was_struck() {
        let verdict_at = |offset: f64| {
            let mut session = ode(Hands::Right);
            session.set_wait(false);
            session.play();
            // Through the countdown and the lead-in, to `offset` of the first note.
            session.tick(COUNTDOWN_MS + LEAD_IN_MS + offset);
            assert_eq!(session.note_on(64), Struck::Hit);
            let spark = session.sparks().next().expect("a spark");
            assert_eq!((spark.pitch, spark.age), (64, 0.0));
            spark.verdict
        };
        assert_eq!(verdict_at(0.0), Verdict::Perfect);
        assert_eq!(verdict_at(-30.0), Verdict::Perfect);
        assert_eq!(verdict_at(60.0), Verdict::Good);
        assert_eq!(verdict_at(-120.0), Verdict::Early);
        assert_eq!(verdict_at(120.0), Verdict::Late);
    }

    #[test]
    fn a_spark_fades_with_real_time_and_a_miss_ends_the_streak() {
        let mut session = ode(Hands::Right);
        session.set_wait(false);
        session.play();
        session.tick(COUNTDOWN_MS + LEAD_IN_MS);
        session.note_on(64);
        assert_eq!(session.streak(), 1);
        session.tick(SPARK_MS / 2.0);
        let spark = session.sparks().next().expect("still there");
        assert!((spark.age - 0.5).abs() < 1e-9);
        // The next E goes by unplayed.
        run(&mut session, |session| session.tally().missed == 1);
        assert_eq!(session.streak(), 0);
        let verdicts: Vec<Verdict> = session.sparks().map(|spark| spark.verdict).collect();
        assert_eq!(verdicts, [Verdict::Missed]);
        // A wrong key is judged too; and nothing outlives its fade.
        assert_eq!(session.note_on(30), Struck::Wrong);
        assert_eq!(
            session.sparks().last().map(|spark| spark.verdict),
            Some(Verdict::Wrong)
        );
        session.pause();
        session.play();
        session.restart();
        assert_eq!(session.sparks().count(), 0);
    }

    #[test]
    fn the_keys_the_score_waits_for_breathe_and_a_slow_answer_is_late() {
        let mut session = ode(Hands::Right);
        session.play();
        run(&mut session, Session::is_blocked);
        assert_eq!(session.pulse(), 0.0);
        // Half a breath later they are at their brightest.
        session.tick(PULSE_MS / 2.0);
        assert!((session.pulse() - 1.0).abs() < 1e-9);
        assert_eq!(session.note_on(64), Struck::Hit);
        assert_eq!(
            session.sparks().next().map(|spark| spark.verdict),
            Some(Verdict::Late)
        );
        assert_eq!(session.pulse(), 0.0);
        // Answered at once, the next one is perfectly timed.
        session.note_off(64);
        run(&mut session, Session::is_blocked);
        session.note_on(64);
        assert_eq!(
            session.sparks().last().map(|spark| spark.verdict),
            Some(Verdict::Perfect)
        );
    }

    #[test]
    fn accuracy_is_the_share_of_right_keys() {
        assert_eq!(Tally::default().accuracy(), 0);
        let tally = Tally {
            hit: 3,
            wrong: 1,
            missed: 0,
        };
        assert_eq!(tally.accuracy(), 75);
    }

    #[test]
    fn the_playhead_says_which_notes_and_beats_it_went_over() {
        let mut session = ode(Hands::Right);
        let first = session.expected()[0].0;
        session.play();

        // The lead-in, up to the first note: a beat goes by, no note begins —
        // the score is waiting for it.
        let from = session.elapsed_ms();
        session.tick(5_000.0);
        assert!(session.is_blocked());
        let passed = session.passed(from);
        assert_eq!(passed.starts, Vec::<u8>::new());
        assert_eq!(passed.stops, Vec::<u8>::new());
        assert_eq!(passed.beats, vec![false], "a beat of the lead-in");

        // Standing still passes nothing.
        let from = session.elapsed_ms();
        session.tick(100.0);
        assert_eq!(session.passed(from), Passed::default());

        // The key goes down: the note begins as the playhead leaves it, on the
        // first beat of the first bar.
        session.note_on(first);
        session.tick(100.0);
        let passed = session.passed(from);
        assert_eq!(passed.starts, vec![first]);
        assert_eq!(passed.beats, vec![true]);

        // It ends as the playhead reaches the next note, which does not begin yet.
        let from = session.elapsed_ms();
        session.tick(5_000.0);
        let passed = session.passed(from);
        assert_eq!(passed.stops, vec![first]);
        assert_eq!(passed.starts, Vec::<u8>::new());

        // Going back passes nothing either.
        assert_eq!(
            session.passed(session.elapsed_ms() + 10.0),
            Passed::default()
        );
    }
}
