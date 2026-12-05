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

//! The sound: a piano and a metronome click, on the machine's default output.
//!
//! The app's own recipe (`apps/music/rust/src/api/audio.rs`), cut down to what a
//! prototype needs: rustysynth plays the upright piano SoundFont the app ships,
//! cpal hands the samples to CoreAudio. Everything asked of it goes through
//! [`send`], a queue the audio callback empties — so the screen never waits for the
//! audio thread, and a machine with no sound at all still runs the app, silently.
//!
//! Two voices, on two MIDI channels, so that neither can cut the other's notes
//! short: the keys the player strikes, and the score playing itself.

/// Who a note belongs to.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Voice {
    /// What the player strikes on the keyboard.
    Keys,
    /// What the score plays as the playhead passes over it.
    Score,
}

impl Voice {
    #[cfg_attr(not(any(target_os = "macos", target_os = "ios")), allow(dead_code))]
    fn channel(self) -> i32 {
        match self {
            Self::Keys => 0,
            Self::Score => 1,
        }
    }
}

/// What can be asked of the sound.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Sound {
    On {
        voice: Voice,
        pitch: u8,
        /// 1 to 127, as a MIDI keyboard sends it.
        velocity: u8,
    },
    Off {
        voice: Voice,
        pitch: u8,
    },
    /// Release everything a voice is sounding.
    Silence(Voice),
    /// One tick of the metronome; `accent` on the first beat of a bar.
    Click {
        accent: bool,
    },
}

/// The velocity the score plays its own notes at.
pub const SCORE_VELOCITY: u8 = 84;

/// The metronome's tick, as the app synthesises it: a 35 ms sine burst that fades
/// in a straight line — 1 kHz, or 1.5 kHz and louder on the first beat of a bar.
// Only the Apple platforms have a sound output to mix it into, so far.
#[cfg_attr(not(any(target_os = "macos", target_os = "ios")), allow(dead_code))]
#[derive(Debug, Clone, PartialEq)]
pub(crate) struct Click {
    remaining: u32,
    total: u32,
    phase: f32,
    step: f32,
    amplitude: f32,
}

#[cfg_attr(not(any(target_os = "macos", target_os = "ios")), allow(dead_code))]
impl Click {
    const SECONDS: f32 = 0.035;

    pub(crate) fn new(accent: bool, sample_rate: f32) -> Self {
        let sample_rate = if sample_rate > 0.0 {
            sample_rate
        } else {
            44_100.0
        };
        let (frequency, amplitude) = if accent {
            (1500.0, 0.40)
        } else {
            (1000.0, 0.25)
        };
        let total = ((Self::SECONDS * sample_rate).round() as u32).max(1);
        Self {
            remaining: total,
            total,
            phase: 0.0,
            step: std::f32::consts::TAU * frequency / sample_rate,
            amplitude,
        }
    }

    /// The next sample; 0 for ever once the tick is over.
    pub(crate) fn next_sample(&mut self) -> f32 {
        if self.remaining == 0 {
            return 0.0;
        }
        let envelope = self.remaining as f32 / self.total as f32;
        let value = self.amplitude * envelope * self.phase.sin();
        self.phase = (self.phase + self.step) % std::f32::consts::TAU;
        self.remaining -= 1;
        value
    }

    pub(crate) fn is_over(&self) -> bool {
        self.remaining == 0
    }
}

/// Start the sound. Returns at once: the SoundFont is read and the output opened
/// on a thread of their own, and what is asked meanwhile is played once they are
/// ready. Calling it again does nothing.
pub fn start() {
    engine::start();
}

/// Ask for a sound. Does nothing before [`start`], or where there is no sound.
pub fn send(sound: Sound) {
    engine::send(sound);
}

#[cfg(any(target_os = "macos", target_os = "ios"))]
mod engine {
    use std::fs::File;
    use std::io::BufReader;
    use std::path::PathBuf;
    use std::sync::mpsc::{self, Receiver, Sender};
    use std::sync::{Arc, Mutex, PoisonError};

    use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
    use cpal::{FromSample, SizedSample};
    use rustysynth::{SoundFont, Synthesizer, SynthesizerSettings};

    use super::{Click, Sound};

    /// The piano the app ships (CC0), under the name the app keeps it.
    const FONT_FILE: &str = "UprightPianoKW-20220221.sf2";

    /// How long a buffer to ask the device for: the delay between a key and its
    /// sound is at least this.
    const BUFFER_MS: u32 = 6;

    /// The queue's sending end, once [`start`] has run.
    static QUEUE: Mutex<Option<Sender<Sound>>> = Mutex::new(None);

    type Events = Arc<Mutex<Receiver<Sound>>>;

    pub(super) fn start() {
        let mut queue = QUEUE.lock().unwrap_or_else(PoisonError::into_inner);
        if queue.is_some() {
            return;
        }
        let (tx, rx) = mpsc::channel();
        *queue = Some(tx);
        std::thread::spawn(move || {
            if let Err(reason) = run(Arc::new(Mutex::new(rx))) {
                log::warn!("no sound: {reason}");
            }
        });
    }

    pub(super) fn send(sound: Sound) {
        if let Some(queue) = QUEUE
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .as_ref()
        {
            // The audio thread gave up: there is nobody to play it.
            let _ = queue.send(sound);
        }
    }

    /// Where the SoundFont is: named by `CYMBRA_SF2`, beside the executable (an
    /// iOS bundle, see `ios/bundle.sh`), or — on a desktop, run from the
    /// repository — where the Flutter app keeps it.
    fn font_path() -> Option<PathBuf> {
        let named = std::env::var_os("CYMBRA_SF2").map(PathBuf::from);
        let beside = std::env::current_exe()
            .ok()
            .and_then(|exe| Some(exe.parent()?.join(FONT_FILE)));
        #[cfg(target_os = "macos")]
        let in_repository = Some(
            PathBuf::from(env!("CARGO_MANIFEST_DIR"))
                .join("../../music/assets/soundfonts")
                .join(FONT_FILE),
        );
        #[cfg(not(target_os = "macos"))]
        let in_repository = None;
        [named, beside, in_repository]
            .into_iter()
            .flatten()
            .find(|path| path.is_file())
    }

    pub(super) fn load_font(path: &std::path::Path) -> Result<Arc<SoundFont>, String> {
        let file = File::open(path).map_err(|e| format!("{}: {e}", path.display()))?;
        SoundFont::new(&mut BufReader::new(file))
            .map(Arc::new)
            .map_err(|e| format!("{} is not a SoundFont: {e}", path.display()))
    }

    /// The synthesizer and the click, mixed: what the audio callback owns.
    pub(super) struct Mixer {
        synth: Synthesizer,
        click: Option<Click>,
        sample_rate: f32,
        left: Vec<f32>,
        right: Vec<f32>,
    }

    impl Mixer {
        pub(super) fn new(font: &Arc<SoundFont>, sample_rate: u32) -> Result<Self, String> {
            let settings = SynthesizerSettings::new(sample_rate as i32);
            Ok(Self {
                synth: Synthesizer::new(font, &settings).map_err(|e| e.to_string())?,
                click: None,
                sample_rate: sample_rate as f32,
                left: Vec::new(),
                right: Vec::new(),
            })
        }

        pub(super) fn apply(&mut self, sound: Sound) {
            match sound {
                Sound::On {
                    voice,
                    pitch,
                    velocity,
                } => self.synth.note_on(
                    voice.channel(),
                    i32::from(pitch),
                    i32::from(velocity.clamp(1, 127)),
                ),
                Sound::Off { voice, pitch } => {
                    self.synth.note_off(voice.channel(), i32::from(pitch));
                }
                Sound::Silence(voice) => self.synth.note_off_all_channel(voice.channel(), false),
                Sound::Click { accent } => self.click = Some(Click::new(accent, self.sample_rate)),
            }
        }

        /// The next `frames` samples of each side.
        pub(super) fn render(&mut self, frames: usize) -> (&[f32], &[f32]) {
            self.left.resize(frames, 0.0);
            self.right.resize(frames, 0.0);
            self.synth.render(&mut self.left, &mut self.right);
            if let Some(click) = &mut self.click {
                for (left, right) in self.left.iter_mut().zip(&mut self.right) {
                    let tick = click.next_sample();
                    *left += tick;
                    *right += tick;
                }
                if click.is_over() {
                    self.click = None;
                }
            }
            (&self.left, &self.right)
        }
    }

    /// The audio thread: read the font, open the output, and keep it open —
    /// opening it again when its device goes away (headphones unplugged).
    fn run(events: Events) -> Result<(), String> {
        let path = font_path().ok_or_else(|| format!("{FONT_FILE} was not found"))?;
        let font = load_font(&path)?;
        #[cfg(target_os = "ios")]
        activate_session()?;
        let host = cpal::default_host();
        let (lost_tx, lost_rx) = mpsc::channel::<()>();
        loop {
            let stream = open(&host, &font, events.clone(), lost_tx.clone())?;
            stream.play().map_err(|e| e.to_string())?;
            // Parked here for as long as the output lives: for good, usually.
            if lost_rx.recv().is_err() {
                return Ok(());
            }
            drop(stream);
            // One device going away says so more than once.
            while lost_rx.try_recv().is_ok() {}
        }
    }

    /// iOS plays nothing until the app says what its sound is for. "Playback"
    /// also keeps it audible with the ring switch on silent — an instrument is
    /// not a ringtone.
    #[cfg(target_os = "ios")]
    fn activate_session() -> Result<(), String> {
        use objc2_avf_audio::{AVAudioSession, AVAudioSessionCategoryPlayback};

        // SAFETY: the shared session is a process-wide singleton that may be
        // configured from any thread; the category constant is a static string.
        unsafe {
            let session = AVAudioSession::sharedInstance();
            let category = AVAudioSessionCategoryPlayback
                .ok_or_else(|| "no playback audio session category".to_owned())?;
            session
                .setCategory_error(category)
                .map_err(|e| format!("audio session category: {e:?}"))?;
            session
                .setActive_error(true)
                .map_err(|e| format!("audio session: {e:?}"))
        }
    }

    fn open(
        host: &cpal::Host,
        font: &Arc<SoundFont>,
        events: Events,
        lost: Sender<()>,
    ) -> Result<cpal::Stream, String> {
        let device = host
            .default_output_device()
            .ok_or_else(|| "no output device".to_owned())?;
        let supported = device.default_output_config().map_err(|e| e.to_string())?;
        let format = supported.sample_format();
        let mut config: cpal::StreamConfig = supported.config();
        // A short buffer is asked for, never demanded: a device that refuses it
        // gets its own default rather than no sound.
        let short = match supported.buffer_size() {
            cpal::SupportedBufferSize::Range { min, max } if min <= max => {
                Some((config.sample_rate * BUFFER_MS / 1000).clamp(*min, *max))
            }
            _ => None,
        };
        if let Some(frames) = short {
            config.buffer_size = cpal::BufferSize::Fixed(frames);
        }
        let build = |config: &cpal::StreamConfig| match format {
            cpal::SampleFormat::F32 => stream::<f32>(&device, config, font, &events, &lost),
            cpal::SampleFormat::I16 => stream::<i16>(&device, config, font, &events, &lost),
            cpal::SampleFormat::U16 => stream::<u16>(&device, config, font, &events, &lost),
            other => Err(format!("unsupported sample format {other:?}")),
        };
        let stream = match build(&config) {
            Err(_) if short.is_some() => {
                config.buffer_size = cpal::BufferSize::Default;
                build(&config)?
            }
            built => built?,
        };
        log::info!(
            "sound: {} Hz, {} channels, buffer {:?}",
            config.sample_rate,
            config.channels,
            config.buffer_size
        );
        Ok(stream)
    }

    fn stream<T>(
        device: &cpal::Device,
        config: &cpal::StreamConfig,
        font: &Arc<SoundFont>,
        events: &Events,
        lost: &Sender<()>,
    ) -> Result<cpal::Stream, String>
    where
        T: SizedSample + FromSample<f32>,
    {
        let channels = usize::from(config.channels).max(1);
        let mut mixer = Mixer::new(font, config.sample_rate)?;
        let (events, lost) = (events.clone(), lost.clone());
        device
            .build_output_stream(
                *config,
                move |output: &mut [T], _: &cpal::OutputCallbackInfo| {
                    // Only this callback locks the queue: it never waits.
                    if let Ok(queue) = events.try_lock() {
                        while let Ok(sound) = queue.try_recv() {
                            mixer.apply(sound);
                        }
                    }
                    let (left, right) = mixer.render(output.len() / channels);
                    // A mono device gets the left side; more than two repeat the pair.
                    for (frame, out) in output.chunks_mut(channels).enumerate() {
                        for (channel, sample) in out.iter_mut().enumerate() {
                            let side = if channel % 2 == 1 { right } else { left };
                            *sample = T::from_sample(side[frame]);
                        }
                    }
                },
                move |error| {
                    log::warn!("sound: {error}");
                    if matches!(
                        error.kind(),
                        cpal::ErrorKind::DeviceNotAvailable | cpal::ErrorKind::StreamInvalidated
                    ) {
                        let _ = lost.send(());
                    }
                },
                None,
            )
            .map_err(|e| e.to_string())
    }

    #[cfg(test)]
    mod tests {
        use super::super::Voice;
        use super::*;

        /// The font, where the repository keeps it.
        fn font() -> Arc<SoundFont> {
            let path = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
                .join("../../music/assets/soundfonts")
                .join(FONT_FILE);
            load_font(&path).expect("the app's piano loads")
        }

        fn peak(samples: &[f32]) -> f32 {
            samples.iter().fold(0.0, |peak, s| peak.max(s.abs()))
        }

        #[test]
        fn a_note_sounds_on_both_sides_and_a_release_lets_it_die() {
            let mut mixer = Mixer::new(&font(), 44_100).expect("a synthesizer");
            let (left, right) = mixer.render(4_410);
            assert_eq!((peak(left), peak(right)), (0.0, 0.0), "silent at rest");

            mixer.apply(Sound::On {
                voice: Voice::Keys,
                pitch: 60,
                velocity: 100,
            });
            let (left, right) = mixer.render(22_050);
            assert!(peak(left) > 0.01 && peak(right) > 0.01, "middle C sounds");

            mixer.apply(Sound::Off {
                voice: Voice::Keys,
                pitch: 60,
            });
            mixer.render(88_200);
            let (left, _) = mixer.render(4_410);
            assert!(
                peak(left) < 0.001,
                "two seconds after its release it is gone"
            );
        }

        #[test]
        fn silencing_one_voice_leaves_the_other_ringing() {
            let mut mixer = Mixer::new(&font(), 44_100).expect("a synthesizer");
            for voice in [Voice::Keys, Voice::Score] {
                mixer.apply(Sound::On {
                    voice,
                    pitch: 64,
                    velocity: 100,
                });
            }
            mixer.apply(Sound::Silence(Voice::Score));
            // The same key released on the score's channel does not stop the
            // player's own.
            mixer.apply(Sound::Off {
                voice: Voice::Score,
                pitch: 64,
            });
            mixer.render(22_050);
            let (left, _) = mixer.render(4_410);
            assert!(peak(left) > 0.005, "the player's note is still held");
        }

        #[test]
        fn a_click_is_mixed_in_and_then_forgotten() {
            let mut mixer = Mixer::new(&font(), 48_000).expect("a synthesizer");
            mixer.apply(Sound::Click { accent: true });
            let (left, right) = mixer.render(480);
            assert!(peak(left) > 0.1);
            assert_eq!(left, right, "the click is in the middle");
            mixer.render(4_800);
            let (left, _) = mixer.render(480);
            assert_eq!(peak(left), 0.0);
            assert!(mixer.click.is_none());
        }
    }
}

/// Where there is no audio back end wired (anything but macOS and iOS), the app is
/// silent.
#[cfg(not(any(target_os = "macos", target_os = "ios")))]
mod engine {
    pub(super) fn start() {}

    pub(super) fn send(_: super::Sound) {}
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_click_is_a_short_fading_burst_louder_on_the_first_beat() {
        let mut plain = Click::new(false, 48_000.0);
        let mut accent = Click::new(true, 48_000.0);
        let samples =
            |click: &mut Click| -> Vec<f32> { (0..2_000).map(|_| click.next_sample()).collect() };
        let (plain, accent) = (samples(&mut plain), samples(&mut accent));
        let peak = |s: &[f32]| s.iter().fold(0.0_f32, |peak, v| peak.max(v.abs()));
        assert!(peak(&plain) > 0.2 && peak(&plain) <= 0.25);
        assert!(peak(&accent) > 0.3 && peak(&accent) <= 0.40);
        // 35 ms at 48 kHz, then nothing.
        assert!(plain[1_679] != 0.0 || plain[1_678] != 0.0);
        assert!(plain[1_680..].iter().all(|&s| s == 0.0));
        // It fades: the second half is quieter than the first.
        assert!(peak(&plain[840..1_680]) < peak(&plain[..840]));
    }

    #[test]
    fn a_click_at_a_senseless_rate_is_still_a_click() {
        let mut click = Click::new(false, 0.0);
        assert!(!click.is_over());
        for _ in 0..2_000 {
            click.next_sample();
        }
        assert!(click.is_over());
    }

    #[test]
    fn each_voice_has_its_own_channel() {
        assert_ne!(Voice::Keys.channel(), Voice::Score.channel());
    }
}
