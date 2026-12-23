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

//! The player: the app's `player_screen.dart` for a piano score.
//!
//! A top bar (back, what is playing, the MIDI status, the tempo, the settings, the
//! view), the view itself — notes falling onto a keyboard, a staff the music
//! scrolls along, or the engraved page — a progress line, and the transport on
//! the right. The settings dialog opens by itself when a score is opened, as in
//! the app.
//!
//! Two aids for who is learning to read: while the score waits, the awaited keys
//! carry their note's name and a card says its figure; and pressing and holding
//! any symbol of the written music explains it.

use std::cell::RefCell;
use std::collections::HashMap;
use std::rc::Rc;
use std::time::{Duration, Instant};

use music_ui_paint::font::Metrics;
use music_ui_paint::{FONT_FAMILY, Tone};
use music_ui_paint::{MeasureRect, STAFF_SPACE};
use music_ui_play::roll::Frame;
use music_ui_play::{
    Engraving, Hand, Hands, Piano, Playhead, Rhythm, Roll, Score, Session, Symbol, TimedKey,
    explain,
};
use nsh_core::canvas::{CanvasTextAlign, CanvasTextBaseline};
use nsh_core::platform::Lifecycle;
use nsh_core::prelude::*;

use crate::catalog::Entry;
use crate::measure;
use crate::play::{Keyboards, Parts};
use crate::settings::{Mode, NotationTheme, PHONE_BELOW, Settings};
use crate::setup::{Facts, setup_dialog};
use crate::sound::{self, SCORE_VELOCITY, Sound, Voice};
#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
use crate::stage::cascade_marks;
use crate::stage::{Icon, cascade, cascade_parts, icon, keyboard, staff};
use crate::theme::{self, c, ca};
use crate::{FontState, GlyphMode, Inks, bravura, draw_in};

/// The `testID` of the screen.
pub const PLAYER_TEST_ID: &str = "player";
pub const BACK_TEST_ID: &str = "player-back";
pub const PLAY_TEST_ID: &str = "player-play";
pub const REWIND_TEST_ID: &str = "player-rewind";
pub const RESTART_TEST_ID: &str = "player-restart";
pub const FASTER_TEST_ID: &str = "player-faster";
pub const SLOWER_TEST_ID: &str = "player-slower";
pub const WAIT_TEST_ID: &str = "player-wait";
pub const SETTINGS_TEST_ID: &str = "player-settings";
/// The speaker: whether the app plays the notes it asks for.
pub const MUTE_TEST_ID: &str = "player-mute";
pub const TEMPO_TEST_ID: &str = "player-tempo";
pub const MIDI_TEST_ID: &str = "player-midi";
/// The pill that says how the run is going.
pub const SCORE_TEST_ID: &str = "player-score";
/// The canvas the notes fall on, and the one the keyboard is drawn on.
pub const CASCADE_TEST_ID: &str = "player-cascade";
pub const KEYBOARD_TEST_ID: &str = "player-keyboard";
/// The staff the music scrolls along.
pub const STAFF_TEST_ID: &str = "player-staff";
/// The card that says the figure of the awaited notes.
pub const RHYTHM_TEST_ID: &str = "player-rhythm";
/// The card a long press on a symbol opens, and its close button.
pub const HELP_TEST_ID: &str = "player-help";
pub const HELP_CLOSE_TEST_ID: &str = "player-help-close";
/// The tip that says a long press explains a symbol.
pub const TIP_TEST_ID: &str = "player-help-tip";
/// The engraved page and the cursor over it, and the sheet that holds both:
/// what a long press on the page lands on.
pub const SHEET_TEST_ID: &str = "player-sheet";
pub const PAGE_TEST_ID: &str = "player-page";
pub const CURSOR_TEST_ID: &str = "player-cursor";
/// The line that glides along the music.
pub const PLAYHEAD_TEST_ID: &str = "player-playhead";
/// The filled part of the progress line.
pub const PROGRESS_TEST_ID: &str = "player-progress";
/// The dialog a finished piece ends on, and its Retry button.
pub const SUMMARY_TEST_ID: &str = "player-summary";
pub const RETRY_TEST_ID: &str = "player-retry";

/// The `testID` of a view's segment in the top bar.
pub fn mode_test_id(mode: Mode) -> &'static str {
    match mode {
        Mode::Cascade => "player-mode-cascade",
        Mode::Staff => "player-mode-staff",
        Mode::Partition => "player-mode-partition",
    }
}

/// What makes time pass.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Clock {
    /// The display's frames. With `demo`, the score also plays itself.
    Frames { demo: bool },
    /// Whoever sends `Message::Tick`: a test.
    Manual,
}

/// What reaches the player from outside the screen.
#[derive(Clone, Copy, PartialEq, Debug)]
pub(crate) enum Input {
    /// A key of the keyboard went down, that hard (1 to 127).
    Down {
        pitch: u8,
        velocity: u8,
    },
    Up {
        pitch: u8,
    },
    /// That many milliseconds passed, on a clock that is not the display's.
    Tick(f64),
}

/// Where the app sends what it receives: to the player on screen, if there is one.
pub(crate) type KeySink = Rc<RefCell<Option<Rc<dyn Fn(Input)>>>>;

/// Which dialog is over the player.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Dialog {
    None,
    /// The settings; `resume` if the piece was playing when they were opened.
    Setup {
        in_game: bool,
        resume: bool,
    },
}

/// Under this width the top bar no longer fits on one row.
const COMPACT_BELOW: f32 = 720.0;

/// The step the score is at, and the keys it asks for there.
type Lit = (Option<usize>, Vec<(u8, Hand)>);

/// A symbol that was pressed and held, and where the finger was in the window.
#[derive(Clone, Copy, PartialEq, Debug)]
struct Asked {
    symbol: Symbol,
    at: (f32, f32),
}

/// The Staff view of each choice of hands.
struct Rolls {
    both: Roll,
    right: Roll,
    left: Roll,
}

impl Rolls {
    fn of(parts: &Parts) -> Self {
        Self {
            both: parts.played_by(Hands::Both).roll(),
            right: parts.played_by(Hands::Right).roll(),
            left: parts.played_by(Hands::Left).roll(),
        }
    }

    fn played_by(&self, hands: Hands) -> &Roll {
        match hands {
            Hands::Both => &self.both,
            Hands::Right => &self.right,
            Hands::Left => &self.left,
        }
    }
}

/// The frame of the Staff view to draw now.
fn frame<'a>((width, height): (f32, f32), session: &'a Session, settings: Settings) -> Frame<'a> {
    Frame {
        width: f64::from(width),
        height: f64::from(height),
        elapsed_ms: session.elapsed_ms(),
        held: session.held(),
        scale: f64::from(settings.score_size.factor()),
    }
}

/// What the main area holds in Partition view.
#[derive(Clone, PartialEq)]
enum Page {
    Waiting,
    Ready(Rc<Engraving>),
    Message(String),
}

fn new_session(parts: &Parts, settings: Settings) -> Session {
    let mut session = Session::new(parts.played_by(settings.hands));
    session.set_speed(settings.speed);
    session.set_wait(settings.wait);
    session
}

/// The major key of a signature in fifths.
fn key_name(fifths: i32) -> &'static str {
    const KEYS: [&str; 15] = [
        "C♭", "G♭", "D♭", "A♭", "E♭", "B♭", "F", "C", "G", "D", "A", "E", "B", "F♯", "C♯",
    ];
    KEYS[(fifths.clamp(-7, 7) + 7) as usize]
}

/// The screen for `entry`. `leave` goes back to the library.
pub(crate) fn player_view(
    entry: &'static Entry,
    settings: Signal<Settings>,
    keyboards: Signal<Keyboards>,
    sink: KeySink,
    clock: Clock,
    leave: impl Fn() + 'static,
) -> AnyElement {
    let leave: Rc<dyn Fn()> = {
        let sink = sink.clone();
        Rc::new(move || {
            sink.borrow_mut().take();
            sound::send(Sound::Silence(Voice::Keys));
            sound::send(Sound::Silence(Voice::Score));
            leave();
        })
    };
    let parts = match Score::parse(entry.musicxml) {
        Ok(score) => Rc::new(Parts::of(score)),
        Err(reason) => return unplayable(entry, &reason.to_string(), leave),
    };
    let rolls = Rc::new(Rolls::of(&parts));
    let whole = parts.played_by(Hands::Both);
    let bpm = whole.bpm();
    let (fifths, (beats, beat_type)) = whole.signature();
    let facts = Facts {
        key: key_name(fifths),
        time: format!("{beats}/{beat_type}"),
        bpm,
        two_hands: whole.has_two_hands(),
    };

    // A measurement starts the piece itself, as the Flutter app's twin script
    // leaves it: both hands, not waiting for a keyboard, in the view asked for.
    let measured = measure::asked()
        .filter(|(asked, _)| asked.id == entry.id)
        .map(|(_, mode)| mode);
    if let Some(mode) = measured {
        settings.update(|settings| {
            settings.mode = mode;
            settings.hands = Hands::Both;
            settings.wait = false;
        });
    }
    let session = signal(new_session(&parts, settings.get_untracked()));
    // The keys the player strikes sound at once, unless the instrument does it
    // itself; then the game hears them.
    *sink.borrow_mut() = Some(Rc::new(move |input| match input {
        Input::Down { pitch, velocity } => {
            if !settings.get_untracked().instrument_sounds_itself {
                sound::send(Sound::On {
                    voice: Voice::Keys,
                    pitch,
                    velocity,
                });
            }
            session.update(|session| {
                session.note_on(pitch);
            });
        }
        Input::Up { pitch } => {
            sound::send(Sound::Off {
                voice: Voice::Keys,
                pitch,
            });
            session.update(|session| session.note_off(pitch));
        }
        Input::Tick(ms) => {
            let settings = settings.get_untracked();
            session.update(|session| advance(session, ms, settings, false));
        }
    }));
    let dialog = signal(match measured {
        Some(_) => Dialog::None,
        None => Dialog::Setup {
            in_game: false,
            resume: false,
        },
    });
    if measured.is_some() {
        session.update(Session::play);
    }
    let draft = signal(settings.get_untracked());
    let window = signal((0.0_f32, 0.0_f32));
    let stage = signal((0.0_f32, 0.0_f32));
    let font = bravura(GlyphMode::Text);
    let help = signal(None::<Asked>);

    // New settings: another hand is another list of notes, so the piece starts
    // again; anything else is taken on the fly.
    let apply = {
        let parts = parts.clone();
        move |new: Settings| {
            let old = settings.get_untracked();
            settings.set(new);
            if new.hands == old.hands {
                session.update(|session| {
                    session.set_speed(new.speed);
                    session.set_wait(new.wait);
                });
            } else {
                session.set(new_session(&parts, new));
            }
        }
    };
    let apply: Rc<dyn Fn(Settings)> = Rc::new(apply);

    // Out of sight, time stops (see `passes`).
    let away = computed(|| lifecycle() == Lifecycle::Background);

    if let Clock::Frames { demo } = clock {
        let _clock = spawn(async move {
            let mut last = None::<Instant>;
            loop {
                if !passes(
                    session.with_untracked(Session::is_playing),
                    away.get_untracked(),
                ) {
                    last = None;
                    timer(Duration::from_millis(50)).await;
                    continue;
                }
                let now = next_frame().await;
                if let Some(mode) = measured {
                    measure::frame(now, mode.label());
                }
                let passed = last.map_or(0.0, |before| {
                    now.saturating_duration_since(before).as_secs_f64() * 1000.0
                });
                last = Some(now);
                // A stalled frame is not a leap in the music.
                let passed = passed.min(100.0);
                let settings = settings.get_untracked();
                session.update(|session| advance(session, passed, settings, demo));
            }
        });
    }

    // What changes at most a few times a second, apart from the playhead, so
    // that what draws from it is not redrawn sixty times a second.
    let playing = computed(move || session.with(Session::is_playing));
    // A playhead that stops leaves no note of the score hanging; an app that
    // leaves the screen, none at all.
    effect(move || {
        if !playing.get() || away.get() {
            sound::send(Sound::Silence(Voice::Score));
        }
        if away.get() {
            sound::send(Sound::Silence(Voice::Keys));
        }
    });
    let finished = computed(move || session.with(Session::is_finished));
    let countdown = computed(move || session.with(Session::countdown));
    let progress = computed(move || session.with(|session| (session.progress() * 500.0).round()));
    let lit =
        computed(move || session.with(|session| (session.current_step(), session.expected())));
    let on_beat = computed(move || {
        let beat = 60_000.0 / f64::from(bpm.max(1));
        settings.get().metronome
            && session.with(|session| {
                session.is_playing()
                    && !session.is_blocked()
                    && session.elapsed_ms() >= 0.0
                    && session.elapsed_ms() % beat < 120.0
            })
    });

    // A phone held upright: the top bar takes two rows.
    let compact = computed(move || window.get().0 < COMPACT_BELOW);
    // A phone, however it is held: no room for a page.
    let phone = computed(move || {
        let (width, height) = window.get();
        width > 0.0 && width.min(height) < PHONE_BELOW
    });
    let shown = computed(move || settings.get().mode.shown(phone.get()));
    let with_keys = computed(move || match shown.get() {
        Mode::Cascade => true,
        Mode::Staff => settings.get().keyboard_visible,
        Mode::Partition => false,
    });

    // The reading aid speaks only while the score waits: the one moment nothing
    // moves, so nothing it shows competes with the music.
    let blocked = computed(move || session.with(Session::is_blocked));
    let hint = computed({
        let parts = parts.clone();
        move || {
            let settings = settings.get();
            if !blocked.get() {
                return None;
            }
            let (step, _) = lit.get();
            parts.played_by(settings.hands).hint(step?, settings.aid)
        }
    });

    let piano = computed({
        let parts = parts.clone();
        move || {
            let (settings, (width, _)) = (settings.get(), stage.get());
            let notes: Vec<TimedKey> = parts
                .played_by(Hands::Both)
                .timeline()
                .notes
                .iter()
                .filter(|note| settings.hands.takes(note.hand))
                .copied()
                .collect();
            Piano::new(settings.keyboard.range(&notes), f64::from(width.max(1.0)))
        }
    });

    let page = computed({
        let parts = parts.clone();
        move || {
            let (settings, (width, _)) = (settings.get(), stage.get());
            if shown.get() != Mode::Partition || width <= 0.0 {
                return Page::Waiting;
            }
            match font.get() {
                FontState::Pending => return Page::Waiting,
                FontState::Failed(reason) => {
                    return Page::Message(format!("Bravura could not be registered: {reason}"));
                }
                FontState::NotNeeded | FontState::Ready => {}
            }
            let width = f64::from(width / settings.score_size.factor());
            match parts.played_by(settings.hands).engrave(width) {
                Ok(engraving) => Page::Ready(Rc::new(engraving)),
                Err(reason) => Page::Message(format!("This score cannot be drawn: {reason}.")),
            }
        }
    });

    // Partition view: keep the system being played a third of the way down.
    let scroller = element_ref();
    let target = computed(move || {
        let Page::Ready(engraving) = page.get() else {
            return None;
        };
        let (step, _) = lit.get();
        let mark = engraving.marks.get(step?)?;
        let factor = settings.get().score_size.factor();
        let (viewport, height) = (stage.get().1, engraving.painted.height as f32 * factor);
        if viewport <= 0.0 || height <= viewport {
            return None;
        }
        let (top, bottom) = (mark.top as f32 * factor, mark.bottom as f32 * factor);
        let above = ((viewport - (bottom - top)) / 3.0).max(0.0);
        Some((top - above).clamp(0.0, height - viewport))
    });
    effect(move || {
        if let Some(y) = target.get() {
            scroller.scroll_to(point(px(0.0), px(y)), true);
        }
    });

    // Where the line is on the page: every frame while the piece plays.
    let playhead = computed(move || {
        let Page::Ready(engraving) = page.get() else {
            return None;
        };
        engraving.playhead(session.with(Session::elapsed_ms))
    });

    let open_settings = move || {
        let resume = session.with_untracked(Session::is_playing);
        session.update(Session::pause);
        draft.set(settings.get_untracked());
        dialog.set(Dialog::Setup {
            in_game: true,
            resume,
        });
    };
    let close_settings = {
        let apply = apply.clone();
        move |keep: bool| {
            let Dialog::Setup { resume, .. } = dialog.get_untracked() else {
                return;
            };
            dialog.set(Dialog::None);
            if keep {
                apply(draft.get_untracked());
            }
            if resume {
                session.update(Session::play);
            }
        }
    };
    let close_settings: Rc<dyn Fn(bool)> = Rc::new(close_settings);

    let main_area = view()
        .flex_1()
        .flex_col()
        .child(
            view()
                .flex_1()
                .flex_col()
                .on_layout(move |frame: &Bounds<Points>| {
                    stage.set((frame.size.width.0, frame.size.height.0));
                })
                .child(dynamic(move || match shown.get() {
                    #[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
                    Mode::Cascade if measure::on_gpu() => {
                        use nsh_gpu::GpuViewExt;
                        let board = crate::gpu::Board::default();
                        let listed = board.clone();
                        gpu_view()
                            .renderer(move || crate::gpu::Cascade::new(board.clone()))
                            // Each frame's marks are left on the board; the number
                            // that comes back differs every time, which is what
                            // asks the view for a picture.
                            .prop("frame", move || {
                                let (size, piano) = (stage.get(), piano.get());
                                let turn = session.with(|session| {
                                    listed.show(&cascade_marks(&piano, size, session))
                                });
                                nsh_core::JsonValue::from(turn)
                            })
                            .test_id(CASCADE_TEST_ID)
                            .flex_1()
                            .into_element()
                    }
                    // On Android nsh drew nothing for a GPU view before 0.10.0:
                    // the same marks can go to a surface of the app's own, a
                    // native component the Android crate registers.
                    #[cfg(target_os = "android")]
                    Mode::Cascade if measure::on_surface() => {
                        let listed = crate::gpu::Board::shared();
                        let demo = clock == (Clock::Frames { demo: true });
                        native(crate::gpu::SURFACE)
                            // As for the GPU view: the marks are left on the
                            // board, and the number is what wakes the surface.
                            // While the music plays the board is left the game
                            // itself, which the surface moves on at every
                            // refresh of the screen: a frame nsh is late for
                            // is then not a frame the picture misses.
                            .prop("frame", move || {
                                let (size, piano) = (stage.get(), piano.get());
                                let turn = session.with(|session| {
                                    if passes(session.is_playing(), away.get())
                                        && !measure::surface_follows()
                                    {
                                        let left = session.clone();
                                        listed.play(move |since| {
                                            let mut session = left.clone();
                                            ahead(&mut session, since, demo);
                                            cascade_marks(&piano, size, &session)
                                        })
                                    } else {
                                        listed.show(&cascade_marks(&piano, size, session))
                                    }
                                });
                                nsh_core::JsonValue::from(turn)
                            })
                            .test_id(CASCADE_TEST_ID)
                            .flex_1()
                            .into_element()
                    }
                    Mode::Cascade if measure::shader_zoom().is_some() => {
                        let zoom = measure::shader_zoom().unwrap_or(1.0);
                        let draws = crate::shade::program().map(|program| {
                            let [r, g, b] = crate::shade::rgb(theme::BACKGROUND);
                            let [lr, lg, lb] = crate::shade::rgb(theme::OUTLINE_VARIANT);
                            shader()
                                .source(program)
                                .uniform("ground", [r, g, b, 1.0])
                                .uniform("rule", [lr, lg, lb, 0.6])
                                // Listed again whenever the session moves,
                                // which is what asks the view for a picture.
                                .uniform("parts", move || {
                                    let (size, piano) = (stage.get(), piano.get());
                                    session.with(|session| {
                                        crate::shade::listed(
                                            &cascade_parts(&piano, size.1, session),
                                            zoom,
                                        )
                                    })
                                })
                                .test_id(CASCADE_TEST_ID)
                        });
                        // A view of fewer pixels, enlarged to the picture's
                        // size, when asked for.
                        let draws = draws.map(|picture| {
                            if zoom > 1.0 {
                                let small = picture
                                    .absolute()
                                    .top(px(0.0))
                                    .left(px(0.0))
                                    .size(relative(1.0 / zoom))
                                    .scale(zoom)
                                    .origin_top_left();
                                view().flex_1().child(small).into_element()
                            } else {
                                picture.flex_1().into_element()
                            }
                        });
                        // Without a shader compiler, the canvas.
                        draws.unwrap_or_else(|| {
                            canvas(move || {
                                let (size, piano) = (stage.get(), piano.get());
                                session.with(|session| cascade(&piano, size, session))
                            })
                            .test_id(CASCADE_TEST_ID)
                            .flex_1()
                            .into_element()
                        })
                    }
                    Mode::Cascade => canvas(move || {
                        let (size, piano) = (stage.get(), piano.get());
                        session.with(|session| cascade(&piano, size, session))
                    })
                    .test_id(CASCADE_TEST_ID)
                    .flex_1()
                    .into_element(),
                    Mode::Staff => {
                        let (drawn, pressed) = (rolls.clone(), rolls.clone());
                        canvas(move || {
                            // Drawn again once Bravura is there.
                            let _ = font.get();
                            let (settings, size) = (settings.get(), stage.get());
                            let piano = with_keys.get().then(|| piano.get());
                            session.with(|session| {
                                let picture = drawn
                                    .played_by(settings.hands)
                                    .draw(&frame(size, session, settings));
                                let keys = piano.as_ref().map(|piano| (piano, session));
                                staff(&picture, size, settings.theme, keys)
                            })
                        })
                        .test_id(STAFF_TEST_ID)
                        .flex_1()
                        .on_long_press(move |press: &PressEvent| {
                            let (now, size) = (settings.get_untracked(), stage.get_untracked());
                            let symbol = session.with_untracked(|session| {
                                pressed
                                    .played_by(now.hands)
                                    .draw(&frame(size, session, now))
                                    .spots
                                    .at(
                                        f64::from(press.position.x.0),
                                        f64::from(press.position.y.0),
                                    )
                            });
                            ask(help, settings, symbol, press);
                        })
                        .into_element()
                    }
                    Mode::Partition => partition(page, lit, playhead, settings, &scroller, help),
                }))
                .child(dynamic(move || {
                    hint.get().and_then(|hint| hint.rhythm).map(rhythm_card)
                }))
                .child(dynamic(move || {
                    let tip = shown.get().is_notation() && !settings.get().help_tip_read;
                    tip.then(|| help_tip(settings))
                })),
        )
        .child(
            view()
                .h(px(5.0))
                .bg(c(theme::SURFACE_HIGH))
                .child(dynamic(move || {
                    let width = stage.get().0 * progress.get() as f32 / 500.0;
                    view()
                        .test_id(PROGRESS_TEST_ID)
                        .h(px(5.0))
                        .w(px(width))
                        .bg(c(theme::SECONDARY))
                })),
        )
        .child(dynamic(move || {
            if !with_keys.get() {
                return view().into_element();
            }
            // The app's rule: a third of the height, between 96 and 150 points.
            let height = (window.get().1 * 0.34).clamp(96.0, 150.0);
            canvas(move || {
                let ((width, _), piano, hint) = (stage.get(), piano.get(), hint.get());
                session.with(|session| keyboard(&piano, (width, height), session, hint.as_ref()))
            })
            .test_id(KEYBOARD_TEST_ID)
            .h(px(height))
            .into_element()
        }));

    view()
        .test_id(PLAYER_TEST_ID)
        .flex_1()
        .flex_col()
        // The strip beside the camera is the top bar's, so it has its colour.
        .bg(c(theme::SURFACE_LOWEST))
        .pt_safe_area()
        .on_layout(move |frame: &Bounds<Points>| {
            window.set((frame.size.width.0, frame.size.height.0));
            if measured.is_some() {
                measure::window_is(frame.size.width.0, frame.size.height.0);
            }
        })
        .child(top_bar(
            entry,
            bpm,
            settings,
            keyboards,
            session,
            on_beat,
            clock,
            (compact, phone, shown),
            leave.clone(),
            open_settings,
        ))
        .child(
            view()
                .flex_1()
                .flex_row()
                .bg(c(theme::BACKGROUND))
                .pl_safe_area()
                .pr_safe_area()
                .pb_safe_area()
                .child(main_area)
                .child(transport(session, settings, playing, apply.clone())),
        )
        .child(dynamic(move || match countdown.get() {
            None => view().into_element(),
            Some(count) => view()
                .absolute()
                .inset(px(0.0))
                .items_center()
                .justify_center()
                .child(
                    text(count)
                        .text_size(px(if count == "GO" { 96.0 } else { 120.0 }))
                        .font_weight(FontWeight::MEDIUM)
                        .text_color(c(if count == "GO" {
                            theme::TERTIARY
                        } else {
                            theme::PRIMARY
                        })),
                )
                .into_element(),
        }))
        .child(dynamic(move || {
            help.get()
                .map(|asked| help_bubble(asked, window.get(), move || help.set(None)))
        }))
        .child(dynamic({
            let leave = leave.clone();
            move || {
                if !finished.get() {
                    return view().into_element();
                }
                summary(entry, session, settings, leave.clone())
            }
        }))
        .child(dynamic(move || match dialog.get() {
            Dialog::None => view().into_element(),
            Dialog::Setup { in_game, .. } => {
                let (keep, discard) = (close_settings.clone(), close_settings.clone());
                setup_dialog(
                    entry,
                    facts.clone(),
                    draft,
                    keyboards,
                    in_game,
                    shown.get(),
                    window.get().1,
                    move || keep(true),
                    move || discard(false),
                )
            }
        }))
        .into_element()
}

/// One step of the clock, heard.
fn advance(session: &mut Session, real_ms: f64, settings: Settings, demo: bool) {
    for cue in step(session, real_ms, settings, demo) {
        sound::send(cue);
    }
}

/// One step of the clock, and the sound it makes: the notes of the score the
/// playhead goes over, unless they are muted, and the metronome's clicks.
fn step(session: &mut Session, real_ms: f64, settings: Settings, demo: bool) -> Vec<Sound> {
    let mut cues = Vec::new();
    let (from, count) = (session.elapsed_ms(), session.countdown());
    if demo {
        play_itself(session);
    }
    session.tick(real_ms);
    let passed = session.passed(from);
    if !settings.score_muted {
        for &pitch in &passed.stops {
            cues.push(Sound::Off {
                voice: Voice::Score,
                pitch,
            });
        }
        for &pitch in &passed.starts {
            cues.push(Sound::On {
                voice: Voice::Score,
                pitch,
                velocity: SCORE_VELOCITY,
            });
        }
    }
    if settings.metronome {
        // The count-in clicks as its number changes; after it, every beat does.
        if session.countdown().is_some_and(|now| Some(now) != count) {
            cues.push(Sound::Click { accent: false });
        }
        cues.extend(passed.beats.iter().map(|&accent| Sound::Click { accent }));
    }
    cues
}

/// Demo: strike what the score asks for, when it asks for it.
fn play_itself(session: &mut Session) {
    if session.countdown().is_some() {
        return;
    }
    let due = session
        .next_onset_ms()
        .is_some_and(|onset| session.is_blocked() || onset <= session.elapsed_ms() + 8.0);
    if due {
        for (pitch, _) in session.expected() {
            session.note_on(pitch);
            session.note_off(pitch);
        }
    }
}

/// Whether time passes for the game: while the music plays, and the app is
/// somewhere on the screen. nsh's frames go on in the background, on Android
/// at least; the piece is not played on to nobody, on the battery.
fn passes(playing: bool, away: bool) -> bool {
    playing && !away
}

/// `session` as it will be `since` from now if no key is touched meanwhile:
/// what a surface that draws between two of nsh's frames shows. No sound is
/// made of it, and nothing of it is kept: the next frame lists the game again.
#[cfg(any(target_os = "android", test))]
fn ahead(session: &mut Session, since: Duration, demo: bool) {
    // As the clock does: a stall is not a leap in the music, and the demo
    // strikes its keys a step at a time.
    let mut left = (since.as_secs_f64() * 1000.0).min(100.0);
    while left > 0.0 {
        let step = left.min(8.0);
        if demo {
            play_itself(session);
        }
        session.tick(step);
        left -= step;
    }
}

/// A score this prototype does not play: say so, and offer the way back.
fn unplayable(entry: &'static Entry, reason: &str, leave: Rc<dyn Fn()>) -> AnyElement {
    view()
        .test_id(PLAYER_TEST_ID)
        .flex_1()
        .flex_col()
        .bg(c(theme::BACKGROUND))
        .pt_safe_area()
        .child(
            view()
                .flex_row()
                .items_center()
                .gap_x(px(12.0))
                .pl_safe_area_plus(px(16.0))
                .pr_safe_area_plus(px(16.0))
                .py(px(12.0))
                .bg(c(theme::SURFACE_LOWEST))
                .child(
                    view()
                        .test_id(BACK_TEST_ID)
                        .p(px(6.0))
                        .cursor_pointer()
                        .on_press(move |_: &()| leave())
                        .child(icon(Icon::Back, 22.0, c(theme::ON_SURFACE))),
                )
                .child(
                    text(entry.title)
                        .text_size(px(18.0))
                        .font_weight(FontWeight::BOLD)
                        .text_color(c(theme::ON_SURFACE)),
                ),
        )
        .child(
            view()
                .flex_1()
                .items_center()
                .justify_center()
                .p(px(24.0))
                .child(
                text(format!(
                    "This prototype plays piano scores only — {} cannot be played here ({reason}).",
                    entry.title
                ))
                .text_size(px(15.0))
                .text_color(c(theme::ON_SURFACE_VARIANT)),
            ),
        )
        .into_element()
}

/// A round press target around a small picture.
fn icon_button(picture: Icon, test_id: &'static str, colour: u32) -> View {
    view()
        .test_id(test_id)
        .p(px(8.0))
        .rounded_full()
        .cursor_pointer()
        .child(icon(picture, 22.0, c(colour)))
}

#[allow(clippy::too_many_arguments)]
fn top_bar(
    entry: &'static Entry,
    bpm: u16,
    settings: Signal<Settings>,
    keyboards: Signal<Keyboards>,
    session: Signal<Session>,
    on_beat: Memo<bool>,
    clock: Clock,
    (compact, phone, shown): (Memo<bool>, Memo<bool>, Memo<Mode>),
    leave: Rc<dyn Fn()>,
    open_settings: impl Fn() + 'static,
) -> impl IntoElement {
    let speed = computed(move || session.with(Session::speed));
    let modes = move || {
        view()
            .flex_row()
            .rounded_full()
            .overflow_hidden()
            .border(px(1.0))
            .border_color(c(theme::OUTLINE))
            .child(mode_segment(settings, shown, Mode::Cascade))
            .child(mode_segment(settings, shown, Mode::Staff))
            // A page needs room: not on a phone.
            .child(dynamic(move || {
                Mode::Partition
                    .offered(phone.get())
                    .then(|| mode_segment(settings, shown, Mode::Partition))
            }))
    };
    let row = view()
        .flex_row()
        .items_center()
        .gap_x(px(12.0))
        .pl_safe_area_plus(px(16.0))
        .pr_safe_area_plus(px(16.0))
        .py(px(10.0))
        .child(
            icon_button(Icon::Back, BACK_TEST_ID, theme::ON_SURFACE)
                .on_press(move |_: &()| leave()),
        )
        .child(
            view()
                .flex_1()
                .min_w(px(0.0))
                .overflow_hidden()
                .flex_col()
                .child(
                    text("Cymbra Music")
                        .text_size(px(18.0))
                        .font_weight(FontWeight::EXTRA_BOLD)
                        .number_of_lines(1)
                        .text_color(c(theme::PRIMARY)),
                )
                .child(
                    text(format!("Now Playing: {}", entry.title))
                        .text_size(px(12.0))
                        .number_of_lines(1)
                        .text_color(c(theme::ON_SURFACE_VARIANT)),
                ),
        )
        .child(score_chip(session, compact))
        .child(dynamic(move || {
            let (label, colour) = match (clock, keyboards.get()) {
                (Clock::Frames { demo: true }, _) => ("Demo", theme::SECONDARY),
                (_, Keyboards::Searching) => ("Connecting…", theme::SECONDARY),
                (_, Keyboards::Listening(names)) if !names.is_empty() => {
                    ("Connected", theme::TERTIARY)
                }
                _ => ("No MIDI device", theme::OUTLINE),
            };
            // Upright on a phone there is room for the light, not for the words.
            let words =
                (!compact.get()).then(|| text(label).text_size(px(13.0)).text_color(c(colour)));
            chip()
                .test_id(MIDI_TEST_ID)
                .child(view().w(px(8.0)).h(px(8.0)).rounded_full().bg(c(colour)))
                .child(dynamic(move || words.clone()))
        }))
        .child(
            view()
                .test_id(TEMPO_TEST_ID)
                .cursor_pointer()
                .on_press(move |_: &()| settings.update(|s| s.metronome = !s.metronome))
                .child(dynamic(move || {
                    let on = settings.get().metronome;
                    chip()
                        .border_color(c(if on {
                            theme::PRIMARY
                        } else {
                            theme::OUTLINE_VARIANT
                        }))
                        .bg(if on_beat.get() {
                            ca(theme::PRIMARY, 0.35)
                        } else {
                            c(theme::SURFACE_HIGH)
                        })
                        .child(
                            text(format!("Tempo: {}", (f64::from(bpm) * speed.get()).round()))
                                .text_size(px(13.0))
                                .text_color(c(theme::ON_SURFACE)),
                        )
                })),
        )
        .child(
            view()
                .test_id(MUTE_TEST_ID)
                .p(px(8.0))
                .rounded_full()
                .cursor_pointer()
                .on_press(move |_: &()| {
                    settings.update(|s| s.score_muted = !s.score_muted);
                    sound::send(Sound::Silence(Voice::Score));
                })
                .child(dynamic(move || {
                    if settings.get().score_muted {
                        icon(Icon::SpeakerOff, 22.0, c(theme::OUTLINE))
                    } else {
                        icon(Icon::Speaker, 22.0, c(theme::ON_SURFACE))
                    }
                })),
        )
        .child(
            icon_button(Icon::Tune, SETTINGS_TEST_ID, theme::ON_SURFACE)
                .on_press(move |_: &()| open_settings()),
        )
        .child(dynamic(move || (!compact.get()).then(modes)));
    view()
        .flex_col()
        .bg(c(theme::SURFACE_LOWEST))
        .border_b_1()
        .border_color(c(theme::OUTLINE_VARIANT))
        .child(row)
        .child(dynamic(move || {
            compact.get().then(|| {
                view()
                    .flex_row()
                    .justify_center()
                    .pb(px(10.0))
                    .child(modes())
            })
        }))
}

/// How the run is going: the share of right keys, as a pill that fills from
/// the left in the colour of its fifth of the way, and the keys right in a row.
/// Nothing before a piece is started: there is no run to speak of.
fn score_chip(session: Signal<Session>, compact: Memo<bool>) -> impl IntoElement {
    let run = computed(move || {
        session.with(|session| {
            if !session.is_playing() && session.progress() <= 0.0 {
                return None;
            }
            let tally = session.tally();
            let judged = tally.hit + tally.wrong + tally.missed;
            // Before the first key there is nothing to hold against the player.
            let share = if judged == 0 { 100 } else { tally.accuracy() };
            Some((share, session.streak()))
        })
    });
    dynamic(move || {
        let (share, streak) = run.get()?;
        let colour = match share / 20 {
            0 => theme::ERROR,
            1 => theme::HAND_LEFT,
            2 => theme::SECONDARY,
            3 => theme::TERTIARY,
            _ => theme::PRIMARY,
        };
        // Fixed widths: a pill that twitched with its digits would pull the
        // eye off the score. Upright on a phone it keeps its light and its
        // share, tighter, and drops the keys in a row.
        let (pad, gap, text_width, streak_width) = if compact.get() {
            (7.0, 3.0, 36.0, 0.0)
        } else {
            (10.0, 6.0, 44.0, 38.0)
        };
        let width = pad + 8.0 + gap + text_width + streak_width + pad;
        let pill = view()
            .test_id(SCORE_TEST_ID)
            .w(px(width))
            .h(px(32.0))
            .rounded_full()
            .overflow_hidden()
            .bg(c(theme::SURFACE_LOW))
            .border(px(1.5))
            .border_color(c(colour))
            .child(
                view()
                    .absolute()
                    .top(px(0.0))
                    .left(px(0.0))
                    .h(px(32.0))
                    .w(px(width * share as f32 / 100.0))
                    .bg(ca(colour, 0.26)),
            )
            .child(
                view()
                    .flex_1()
                    .flex_row()
                    .items_center()
                    .px(px(pad))
                    .gap_x(px(gap))
                    .child(view().w(px(8.0)).h(px(8.0)).rounded_full().bg(c(colour)))
                    .child(
                        view().w(px(text_width)).items_center().child(
                            text(format!("{share}%"))
                                .text_size(px(14.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .number_of_lines(1)
                                .text_color(c(theme::ON_SURFACE)),
                        ),
                    )
                    .child(dynamic(move || {
                        (streak > 0 && streak_width > 0.0).then(|| {
                            text(format!("×{streak}"))
                                .text_size(px(12.0))
                                .number_of_lines(1)
                                .text_color(c(colour))
                        })
                    })),
            );
        Some(pill)
    })
}

/// A pill in the top bar.
fn chip() -> View {
    view()
        .flex_row()
        .items_center()
        .gap_x(px(6.0))
        .px(px(10.0))
        .py(px(6.0))
        .rounded_full()
        .bg(c(theme::SURFACE_HIGH))
        .border(px(1.0))
        .border_color(c(theme::OUTLINE_VARIANT))
}

fn mode_segment(settings: Signal<Settings>, shown: Memo<Mode>, mode: Mode) -> impl IntoElement {
    view()
        .test_id(mode_test_id(mode))
        .cursor_pointer()
        .on_press(move |_: &()| settings.update(|s| s.mode = mode))
        .child(dynamic(move || {
            let on = shown.get() == mode;
            view()
                .px(px(14.0))
                .py(px(7.0))
                .bg(c(if on {
                    theme::PRIMARY_CONTAINER
                } else {
                    theme::SURFACE_HIGH
                }))
                .child(text(mode.label()).text_size(px(13.0)).text_color(c(if on {
                    theme::ON_SURFACE
                } else {
                    theme::ON_SURFACE_VARIANT
                })))
        }))
}

/// The rail on the right: play, back a bar, back to the top, the speed, wait mode.
fn transport(
    session: Signal<Session>,
    settings: Signal<Settings>,
    playing: Memo<bool>,
    apply: Rc<dyn Fn(Settings)>,
) -> impl IntoElement {
    let change = move |edit: fn(&mut Settings)| {
        let apply = apply.clone();
        move |_: &()| {
            let mut next = settings.get_untracked();
            edit(&mut next);
            apply(next);
        }
    };
    view().justify_center().px(px(8.0)).child(
        view()
            .flex_col()
            .items_center()
            .gap_y(px(6.0))
            .px(px(6.0))
            .py(px(12.0))
            .rounded_full()
            .bg(ca(theme::SURFACE_HIGH, 0.9))
            .border(px(1.0))
            .border_color(c(theme::OUTLINE_VARIANT))
            .child(
                view()
                    .test_id(PLAY_TEST_ID)
                    .w(px(52.0))
                    .h(px(52.0))
                    .rounded_full()
                    .items_center()
                    .justify_center()
                    .bg(c(theme::PRIMARY_CONTAINER))
                    .cursor_pointer()
                    .on_press(move |_: &()| session.update(Session::toggle))
                    .child(dynamic(move || {
                        icon(
                            if playing.get() {
                                Icon::Pause
                            } else {
                                Icon::Play
                            },
                            26.0,
                            c(theme::WHITE),
                        )
                    })),
            )
            .child(
                icon_button(Icon::Rewind, REWIND_TEST_ID, theme::ON_SURFACE).on_press(
                    move |_: &()| {
                        sound::send(Sound::Silence(Voice::Score));
                        session.update(Session::rewind_bar);
                    },
                ),
            )
            .child(
                icon_button(Icon::Restart, RESTART_TEST_ID, theme::ON_SURFACE)
                    .on_press(move |_: &()| session.update(Session::restart)),
            )
            .child(
                icon_button(Icon::Plus, FASTER_TEST_ID, theme::ON_SURFACE).on_press(change(|s| {
                    s.speed = (s.speed + music_ui_play::session::SPEED_STEP)
                        .min(music_ui_play::session::FASTEST);
                })),
            )
            .child(
                text(move || format!("{}% SPD", (settings.get().speed * 100.0).round()))
                    .text_size(px(12.0))
                    .font_weight(FontWeight::SEMIBOLD)
                    .text_color(c(theme::ON_SURFACE)),
            )
            .child(
                icon_button(Icon::Minus, SLOWER_TEST_ID, theme::ON_SURFACE).on_press(change(|s| {
                    s.speed = (s.speed - music_ui_play::session::SPEED_STEP)
                        .max(music_ui_play::session::SLOWEST);
                })),
            )
            .child(
                view()
                    .test_id(WAIT_TEST_ID)
                    .items_center()
                    .p(px(6.0))
                    .cursor_pointer()
                    .on_press(change(|s| s.wait = !s.wait))
                    .child(dynamic(move || {
                        let colour = if settings.get().wait {
                            theme::SECONDARY
                        } else {
                            theme::OUTLINE
                        };
                        view()
                            .items_center()
                            .child(icon(Icon::Hourglass, 22.0, c(colour)))
                            .child(text("Wait").text_size(px(11.0)).text_color(c(colour)))
                    })),
            ),
    )
}

/// The engraved page in a scroll view, what is lit over it, and the line that
/// glides along the music.
fn partition(
    page: Memo<Page>,
    lit: Memo<Lit>,
    playhead: Memo<Option<Playhead>>,
    settings: Signal<Settings>,
    scroller: &ElementRef,
    help: Signal<Option<Asked>>,
) -> AnyElement {
    // What moves a few times a second, apart from the line itself: the
    // measure it is in, and where the music already played ends.
    let place = computed(move || {
        playhead
            .get()
            .map(|playhead| (playhead.measure, playhead.played_above))
    });
    scroll()
        .element_ref(scroller)
        .flex_1()
        .bg(move || c(settings.get().theme.page()))
        .child(dynamic(move || {
            let settings_signal = settings;
            let settings = settings.get();
            match page.get() {
                Page::Waiting => view().into_element(),
                Page::Message(message) => view()
                    .p(px(16.0))
                    .child(text(message).text_color(c(theme::ON_SURFACE)))
                    .into_element(),
                Page::Ready(engraving) => {
                    let factor = settings.score_size.factor();
                    let (w, h) = (
                        px(engraving.painted.width as f32 * factor),
                        px(engraving.painted.height as f32 * factor),
                    );
                    let look = settings.theme;
                    let sheet = canvas(sheet_art(&engraving, factor, look))
                        .test_id(PAGE_TEST_ID)
                        .w(w)
                        .h(h);
                    let spots = engraving.clone();
                    let cursor = canvas(move || {
                        let (step, expected) = lit.get();
                        cursor_art(&engraving, step, &expected, place.get(), factor, look)
                    })
                    .test_id(CURSOR_TEST_ID)
                    .absolute()
                    .top(px(0.0))
                    .left(px(0.0))
                    .w(w)
                    .h(h);
                    // The line: a view of its own, moved every frame, so that
                    // nothing else is drawn again for it.
                    let thick = (STAFF_SPACE * 0.18) as f32 * factor;
                    let line = dynamic(move || {
                        let (measure, _) = place.get()?;
                        let (top, bottom) = (measure.top as f32, measure.bottom as f32);
                        Some(
                            view()
                                .test_id(PLAYHEAD_TEST_ID)
                                .absolute()
                                .left(px(0.0))
                                .top(px(top * factor))
                                .w(px(thick))
                                .h(px((bottom - top) * factor))
                                .rounded_full()
                                .bg(c(look.inks().accent))
                                .translate_x(move || {
                                    let x = playhead.get().map_or(0.0, |playhead| playhead.x);
                                    px(x as f32 * factor - thick / 2.0)
                                }),
                        )
                    });
                    view()
                        .test_id(SHEET_TEST_ID)
                        .w(w)
                        .h(h)
                        .on_long_press(move |press: &PressEvent| {
                            let at = (press.position.x.0, press.position.y.0);
                            let symbol = symbol_on_page(&spots, factor, at);
                            ask(help, settings_signal, symbol, press);
                        })
                        .child(sheet)
                        .child(cursor)
                        .child(line)
                        .into_element()
                }
            }
        }))
        .into_element()
}

/// The page: the engraving, its note heads in the colour of their hand.
fn sheet_art(engraving: &Engraving, factor: f32, look: NotationTheme) -> Painter {
    let (inks, (right, left)) = (look.inks(), look.hands());
    let hands: HashMap<usize, Hand> = engraving.hands().collect();
    let mut p = Painter::new()
        .scale(factor, factor)
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    for (at, op) in engraving.painted.ops.iter().enumerate() {
        p = match hands.get(&at) {
            Some(hand) => {
                let accent = match hand {
                    Hand::Right => right,
                    Hand::Left => left,
                };
                draw_in(p, op, Tone::Accent, Inks { accent, ..inks })
            }
            None => draw_in(p, op, Tone::Ink, inks),
        };
    }
    p
}

/// The symbol of the page under a finger at `(x, y)` of the sheet, which is
/// drawn `factor` times the engraving's own size.
fn symbol_on_page(engraving: &Engraving, factor: f32, (x, y): (f32, f32)) -> Option<Symbol> {
    engraving
        .spots
        .at(f64::from(x / factor), f64::from(y / factor))
}

/// What is lit over the page: the systems already played, dimmed; a wash over
/// the measure being played (`place`); and the heads of the step to play,
/// each in its hand's colour, lifted.
fn cursor_art(
    engraving: &Engraving,
    step: Option<usize>,
    expected: &[(u8, Hand)],
    place: Option<(MeasureRect, f64)>,
    factor: f32,
    look: NotationTheme,
) -> Painter {
    let (inks, (right, left)) = (look.inks(), look.hands());
    let mut p = Painter::new()
        .scale(factor, factor)
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Alphabetic);
    if let Some((measure, played_above)) = place {
        let space = STAFF_SPACE as f32;
        let (top, bottom) = (measure.top as f32, measure.bottom as f32);
        p = p
            .fill_color(ca(look.page(), 0.55))
            .fill_rect(
                0.0,
                0.0,
                engraving.painted.width as f32,
                played_above as f32,
            )
            .fill_color(inks.of(Tone::Accent, 0.08))
            .fill_rect(
                measure.x as f32,
                top - space,
                measure.width as f32,
                bottom - top + 2.0 * space,
            );
    }
    let Some(step) = step else {
        return p;
    };
    for (hand, colour) in [(Hand::Right, right), (Hand::Left, left)] {
        let pitches: Vec<u8> = expected
            .iter()
            .filter(|(_, of)| *of == hand)
            .map(|&(pitch, _)| pitch)
            .collect();
        let inks = Inks {
            accent: theme::mix(colour, look.emphasis(), 0.55),
            ..inks
        };
        for op in engraving.highlight(step, &pitches) {
            p = draw_in(p, &op, Tone::Accent, inks);
        }
    }
    p
}

/// Open the card of a symbol that was pressed and held. Whoever found the
/// gesture no longer needs the tip about it.
fn ask(
    help: Signal<Option<Asked>>,
    settings: Signal<Settings>,
    symbol: Option<Symbol>,
    press: &PressEvent,
) {
    let Some(symbol) = symbol else {
        return;
    };
    help.set(Some(Asked {
        symbol,
        at: (press.page_position.x.0, press.page_position.y.0),
    }));
    if !settings.with_untracked(|settings| settings.help_tip_read) {
        settings.update(|settings| settings.help_tip_read = true);
    }
}

/// The widest a help card gets, what it keeps from the window's edges, and how
/// far it stays from the finger: the app's numbers.
const HELP_WIDTH: f32 = 300.0;
const HELP_MARGIN: f32 = 10.0;
const HELP_GAP: f32 = 16.0;

/// Where a help card goes in a window `(w, h)`: its width, its left edge, and
/// its bottom edge if it sits above the finger or its top edge if below. Above
/// when it fits — the finger does not hide it there —, below otherwise, and
/// never out of the window.
fn help_place(at: (f32, f32), (w, h): (f32, f32), body: &str) -> (f32, f32, Result<f32, f32>) {
    let width = HELP_WIDTH.min((w - 2.0 * HELP_MARGIN).max(120.0));
    let left = (at.0 - width / 2.0).clamp(HELP_MARGIN, (w - HELP_MARGIN - width).max(HELP_MARGIN));
    // No text is measured: about one line of 13-point text per 6.5 points a
    // letter, under a title and inside the card's padding.
    let per_line = ((width - 28.0) / 6.5).max(10.0);
    let lines = (body.chars().count() as f32 / per_line).ceil().max(1.0);
    let tall = 64.0 + lines * 18.0;
    // Room is kept above for a status bar or a camera.
    let above = at.1 - HELP_GAP - tall >= 64.0;
    let edge = if above {
        Ok(h - (at.1 - HELP_GAP))
    } else {
        Err((at.1 + HELP_GAP).min((h - tall - HELP_MARGIN).max(HELP_MARGIN)))
    };
    (width, left, edge)
}

/// The card that explains a symbol, near the finger. A press anywhere closes it.
fn help_bubble(asked: Asked, window: (f32, f32), close: impl Fn() + Clone + 'static) -> AnyElement {
    let card = explain(asked.symbol);
    let (width, left, edge) = help_place(asked.at, window, &card.body);
    let bubble = view()
        .test_id(HELP_TEST_ID)
        .absolute()
        .left(px(left))
        .w(px(width))
        .flex_col()
        .gap_y(px(6.0))
        .px(px(14.0))
        .py(px(12.0))
        .rounded(px(12.0))
        .bg(c(theme::SURFACE_HIGH))
        .border(px(1.0))
        .border_color(ca(theme::ON_SURFACE_VARIANT, 0.2));
    let bubble = match edge {
        Ok(bottom) => bubble.bottom(px(bottom)),
        Err(top) => bubble.top(px(top)),
    };
    let outside = close.clone();
    view()
        .absolute()
        .inset(px(0.0))
        .on_press(move |_: &()| outside())
        .child(
            bubble
                .child(
                    view()
                        .flex_row()
                        .items_center()
                        .gap_x(px(8.0))
                        .child(
                            view().flex_1().child(
                                text(card.title)
                                    .text_size(px(15.0))
                                    .font_weight(FontWeight::EXTRA_BOLD)
                                    .text_color(c(theme::ON_SURFACE)),
                            ),
                        )
                        .child(
                            view()
                                .test_id(HELP_CLOSE_TEST_ID)
                                .p(px(4.0))
                                .cursor_pointer()
                                .on_press(move |_: &()| close())
                                .child(icon(Icon::Close, 18.0, c(theme::ON_SURFACE_VARIANT))),
                        ),
                )
                .child(
                    text(card.body)
                        .text_size(px(13.0))
                        .text_color(c(theme::ON_SURFACE)),
                ),
        )
        .into_element()
}

/// The tip shown over written music until it is read: the gesture is invisible.
fn help_tip(settings: Signal<Settings>) -> AnyElement {
    view()
        .absolute()
        .top(px(8.0))
        .left(px(8.0))
        .right(px(8.0))
        .items_center()
        .child(
            view()
                .test_id(TIP_TEST_ID)
                .max_w(px(420.0))
                .flex_row()
                .items_center()
                .gap_x(px(10.0))
                .px(px(14.0))
                .py(px(10.0))
                .rounded(px(12.0))
                .bg(c(theme::SURFACE_HIGH))
                .border(px(1.0))
                .border_color(ca(theme::ON_SURFACE_VARIANT, 0.2))
                .cursor_pointer()
                .on_press(move |_: &()| settings.update(|settings| settings.help_tip_read = true))
                .child(
                    view()
                        .flex_1()
                        .flex_col()
                        .gap_y(px(2.0))
                        .child(
                            text("Tap and hold a symbol for help")
                                .text_size(px(14.0))
                                .font_weight(FontWeight::BOLD)
                                .text_color(c(theme::ON_SURFACE)),
                        )
                        .child(
                            text(
                                "See a note, a sharp or a clef you don't recognise? Press and \
                                 hold it on the staff to learn what it means. It works any time.",
                            )
                            .text_size(px(12.0))
                            .text_color(c(theme::ON_SURFACE_VARIANT)),
                        ),
                )
                .child(icon(Icon::Close, 18.0, c(theme::ON_SURFACE_VARIANT))),
        )
        .into_element()
}

/// The figure of the awaited notes, in music type: Bravura draws a whole note
/// with its stem, flags and dots as one line of text.
fn figure_art(glyphs: &str, size: f32) -> (Painter, f32) {
    let metrics = Metrics::bravura();
    let width: f32 = glyphs
        .chars()
        .map(|ch| (metrics.advance_em(ch) as f32).max(0.25) * size)
        .sum();
    let painter = Painter::new()
        .text_align(CanvasTextAlign::Left)
        .text_baseline(CanvasTextBaseline::Alphabetic)
        .fill_color(c(theme::ON_SURFACE))
        .font(&format!("{size}px {FONT_FAMILY}"))
        // The baseline is the note head's line: the stem rises from it.
        .fill_text(glyphs, 0.0, size * 1.05);
    (painter, width.ceil() + 2.0)
}

/// The card at the bottom of the view: the figure the score waits for, its name,
/// and how many beats to hold it.
fn rhythm_card(rhythm: Rhythm) -> AnyElement {
    const SIZE: f32 = 22.0;
    let (art, width) = figure_art(&rhythm.glyphs(), SIZE);
    let hold = rhythm.hold().map(|hold| {
        text(hold)
            .text_size(px(13.0))
            .text_color(c(theme::ON_SURFACE_VARIANT))
    });
    view()
        .absolute()
        .left(px(0.0))
        .right(px(0.0))
        .bottom(px(8.0))
        .items_center()
        .child(
            view()
                .test_id(RHYTHM_TEST_ID)
                .flex_row()
                .items_center()
                .gap_x(px(8.0))
                .px(px(12.0))
                .py(px(6.0))
                .rounded(px(10.0))
                .bg(ca(theme::SURFACE_HIGH, 0.7))
                .child(canvas(art).w(px(width)).h(px(SIZE * 1.3)))
                .child(
                    text(rhythm.prose())
                        .text_size(px(14.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(c(theme::ON_SURFACE)),
                )
                .child(dynamic(move || hold.clone())),
        )
        .into_element()
}

/// What a finished piece ends on: how it went, and what next.
fn summary(
    entry: &'static Entry,
    session: Signal<Session>,
    settings: Signal<Settings>,
    leave: Rc<dyn Fn()>,
) -> AnyElement {
    let tally = session.with_untracked(Session::tally);
    let accuracy = tally.accuracy();
    // The app's tiers: one colour per fifth.
    let tier = [
        theme::ERROR,
        theme::HAND_LEFT,
        theme::SECONDARY,
        theme::TERTIARY,
        theme::PRIMARY,
    ][(accuracy / 20).min(4) as usize];
    let button = |label: &'static str, filled: bool| {
        view()
            .flex_1()
            .h(px(44.0))
            .items_center()
            .justify_center()
            .rounded_full()
            .cursor_pointer()
            .bg(c(if filled {
                theme::PRIMARY_CONTAINER
            } else {
                theme::SURFACE_HIGH
            }))
            .child(
                text(label)
                    .text_size(px(14.0))
                    .font_weight(FontWeight::SEMIBOLD)
                    .text_color(c(theme::ON_SURFACE)),
            )
    };
    view()
        .absolute()
        .inset(px(0.0))
        .items_center()
        .justify_center()
        .pt_safe_area_plus(px(16.0))
        .pr_safe_area_plus(px(16.0))
        .pb_safe_area_plus(px(16.0))
        .pl_safe_area_plus(px(16.0))
        .bg(ca(0x000000, 0.55))
        .child(
            view()
                .test_id(SUMMARY_TEST_ID)
                .w_full()
                .max_w(px(420.0))
                .flex_col()
                .items_center()
                .gap_y(px(8.0))
                .p(px(24.0))
                .rounded(px(16.0))
                .bg(c(theme::SURFACE_LOW))
                .child(
                    text(format!(
                        "{} · {}",
                        entry.title,
                        settings.get_untracked().hands.label()
                    ))
                    .text_size(px(14.0))
                    .text_color(c(theme::ON_SURFACE_VARIANT)),
                )
                .child(
                    text(format!("{accuracy}%"))
                        .text_size(px(64.0))
                        .font_weight(FontWeight::EXTRA_BOLD)
                        .text_color(c(tier)),
                )
                .child(
                    text(format!(
                        "{} right · {} wrong · {} missed",
                        tally.hit, tally.wrong, tally.missed
                    ))
                    .text_size(px(14.0))
                    .text_color(c(theme::ON_SURFACE)),
                )
                .child(
                    view()
                        .w_full()
                        .flex_row()
                        .gap_x(px(12.0))
                        .pt(px(12.0))
                        .child(button("Library", false).on_press(move |_: &()| leave()))
                        .child(
                            button("Retry", true)
                                .test_id(RETRY_TEST_ID)
                                .on_press(move |_: &()| session.update(Session::restart)),
                        ),
                ),
        )
        .into_element()
}

#[cfg(test)]
mod tests {
    use music_ui_paint::samples;
    use nsh_core::canvas::CanvasOp;

    use super::*;
    use crate::settings::NotationTheme;

    #[test]
    fn keys_are_named_by_their_signature() {
        assert_eq!(key_name(0), "C");
        assert_eq!(key_name(4), "E");
        assert_eq!(key_name(-3), "E♭");
        assert_eq!(key_name(40), "C♯");
    }

    #[test]
    fn the_demo_plays_a_piece_to_the_end_without_a_wrong_note() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let mut session = Session::new(&score.for_hands(Hands::Both));
        session.set_speed(2.0);
        session.play();
        for _ in 0..40_000 {
            if session.is_finished() {
                break;
            }
            play_itself(&mut session);
            session.tick(16.0);
        }
        assert!(session.is_finished());
        let tally = session.tally();
        assert_eq!((tally.wrong, tally.missed), (0, 0));
        assert_eq!(tally.accuracy(), 100);
    }

    #[test]
    fn time_passes_only_while_the_music_plays_in_sight() {
        assert!(passes(true, false));
        assert!(!passes(true, true));
        assert!(!passes(false, false));
        assert!(!passes(false, true));
    }

    #[test]
    fn looking_ahead_brings_the_game_where_frames_would_and_keeps_nothing() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let mut session = Session::new(&score.for_hands(Hands::Both));
        session.play();
        // Past the count-in, into the music.
        for _ in 0..600 {
            play_itself(&mut session);
            session.tick(8.0);
        }
        assert!(session.elapsed_ms() > 0.0);

        let mut by_frames = session.clone();
        for _ in 0..4 {
            play_itself(&mut by_frames);
            by_frames.tick(8.0);
        }
        let mut looked = session.clone();
        ahead(&mut looked, Duration::from_millis(32), true);
        assert!((looked.elapsed_ms() - by_frames.elapsed_ms()).abs() < 1e-6);
        assert_eq!(looked.tally().wrong, 0);

        // A stall does not leap: a tenth of a second at most.
        let mut stalled = session.clone();
        ahead(&mut stalled, Duration::from_secs(5), true);
        assert!(stalled.elapsed_ms() - session.elapsed_ms() <= 100.0 + 1e-6);

        // No time, no change.
        let mut still = session.clone();
        ahead(&mut still, Duration::ZERO, true);
        assert_eq!(still, session);
    }

    /// Everything a piece makes heard when the demo plays it through.
    fn heard(settings: Settings) -> Vec<Sound> {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let mut session = Session::new(&score.for_hands(settings.hands));
        session.set_wait(settings.wait);
        session.play();
        let mut cues = Vec::new();
        for _ in 0..40_000 {
            if session.is_finished() {
                break;
            }
            cues.extend(step(&mut session, 16.0, settings, true));
        }
        assert!(session.is_finished());
        cues
    }

    fn score_notes(cues: &[Sound], on: bool) -> usize {
        cues.iter()
            .filter(|cue| match cue {
                Sound::On { voice, .. } => on && *voice == Voice::Score,
                Sound::Off { voice, .. } => !on && *voice == Voice::Score,
                _ => false,
            })
            .count()
    }

    #[test]
    fn the_playhead_sounds_every_note_of_the_score_and_lets_each_go() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let notes = Session::new(&score.for_hands(Hands::Right)).notes().len();
        for wait in [true, false] {
            let cues = heard(Settings {
                wait,
                ..Settings::default()
            });
            assert_eq!(score_notes(&cues, true), notes, "wait: {wait}");
            assert_eq!(score_notes(&cues, false), notes, "wait: {wait}");
            // No click was asked for.
            assert!(!cues.iter().any(|cue| matches!(cue, Sound::Click { .. })));
        }
    }

    #[test]
    fn a_muted_score_is_silent_and_the_metronome_clicks_on_its_own() {
        let cues = heard(Settings {
            score_muted: true,
            metronome: true,
            wait: false,
            ..Settings::default()
        });
        assert_eq!(score_notes(&cues, true), 0);
        let clicks = |accent| {
            cues.iter()
                .filter(|cue| **cue == Sound::Click { accent })
                .count()
        };
        // The first beat of every bar is accented, the others — and the
        // count-in — are not.
        assert!(clicks(true) >= 4, "{} accents", clicks(true));
        assert!(clicks(false) > clicks(true));
    }

    #[test]
    fn a_place_of_the_page_gives_its_symbol_whatever_the_score_s_size() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let engraving = score.engrave(900.0).expect("engraves");
        for factor in [0.85, 1.0, 1.2] {
            for mark in &engraving.marks {
                for head in &mark.heads {
                    let drawn = engraving
                        .painted
                        .heads
                        .iter()
                        .find(|drawn| drawn.op == head.op)
                        .expect("the head is drawn");
                    let at = (drawn.x as f32 * factor, drawn.y as f32 * factor);
                    assert!(matches!(
                        symbol_on_page(&engraving, factor, at),
                        Some(Symbol::Note { pitch, .. }) if pitch == head.pitch
                    ));
                }
            }
        }
        // The corner of the page is its margin: nothing to explain.
        assert_eq!(symbol_on_page(&engraving, 1.0, (0.0, 0.0)), None);
    }

    #[test]
    fn a_help_card_stays_in_the_window_and_out_from_under_the_finger() {
        let window = (1180.0, 820.0);
        let body = "A note. ".repeat(20);
        // In the middle: above the finger, centred on it.
        let (width, left, edge) = help_place((600.0, 500.0), window, &body);
        assert_eq!((width, left), (HELP_WIDTH, 450.0));
        assert_eq!(edge, Ok(820.0 - (500.0 - HELP_GAP)));
        // Near the top there is no room above: below the finger.
        let (_, _, edge) = help_place((600.0, 90.0), window, &body);
        assert_eq!(edge, Err(90.0 + HELP_GAP));
        // Against a side: kept in, a margin from the edge.
        assert_eq!(help_place((2.0, 500.0), window, &body).1, HELP_MARGIN);
        assert_eq!(
            help_place((1178.0, 500.0), window, &body).1,
            1180.0 - HELP_MARGIN - HELP_WIDTH
        );
        // On a phone the card is as wide as the screen allows.
        let (width, left, _) = help_place((200.0, 500.0), (320.0, 700.0), &body);
        assert_eq!((width, left), (300.0, HELP_MARGIN));
        let (width, _, _) = help_place((100.0, 300.0), (280.0, 500.0), &body);
        assert_eq!(width, 260.0);
    }

    #[test]
    fn the_figure_of_the_rhythm_card_is_one_line_of_music_type() {
        let dotted = Rhythm::of(Some("quarter"), 1, 4).expect("a dotted quarter");
        let (art, width) = figure_art(&dotted.glyphs(), 22.0);
        let plain = Rhythm::of(Some("quarter"), 0, 4).expect("a quarter");
        assert!(width > figure_art(&plain.glyphs(), 22.0).1);
        let ops = art.finish().ops;
        assert_eq!(
            ops.iter()
                .filter(|op| matches!(op, CanvasOp::FillText { .. }))
                .count(),
            1
        );
    }

    #[test]
    fn each_choice_of_hands_has_its_staff_view() {
        let parts = Parts::of(Score::parse(samples::ODE_TO_JOY).expect("the sample parses"));
        let rolls = Rolls::of(&parts);
        let session = Session::new(parts.played_by(Hands::Both));
        let staves = |hands| {
            let picture =
                rolls
                    .played_by(hands)
                    .draw(&frame((1000.0, 420.0), &session, Settings::default()));
            picture
                .fixed
                .iter()
                .filter(|op| {
                    matches!(op, music_ui_play::roll::Op::Glyph { ch, .. }
                        if [music_ui_paint::smufl::G_CLEF, music_ui_paint::smufl::F_CLEF].contains(ch))
                })
                .count()
        };
        assert_eq!(
            [Hands::Both, Hands::Right, Hands::Left].map(staves),
            [2, 1, 1]
        );
    }

    #[test]
    fn the_cursor_colours_each_hand_s_heads() {
        let score = Score::parse(samples::ODE_TO_JOY).expect("the sample parses");
        let engraving = score.engrave(900.0).expect("engraves");
        let session = Session::new(&score);
        let theme = NotationTheme::Dark;
        let heads = |ops: &[CanvasOp]| {
            ops.iter()
                .filter(|op| matches!(op, CanvasOp::FillText { .. }))
                .count()
        };
        let rects = |ops: &[CanvasOp]| {
            ops.iter()
                .filter(|op| matches!(op, CanvasOp::FillRect { .. }))
                .count()
        };
        // Before the first note: the first chord's three heads, and nothing else.
        let before = engraving.playhead(session.elapsed_ms());
        assert_eq!(before, None);
        let ops = cursor_art(
            &engraving,
            session.current_step(),
            &session.expected(),
            None,
            1.0,
            theme,
        )
        .finish()
        .ops;
        assert_eq!((heads(&ops), rects(&ops)), (3, 0));
        // Once it plays: what was played is dimmed, and its measure washed.
        let place = engraving
            .playhead(0.0)
            .map(|playhead| (playhead.measure, playhead.played_above));
        assert!(place.is_some());
        let ops = cursor_art(
            &engraving,
            session.current_step(),
            &session.expected(),
            place,
            1.0,
            theme,
        )
        .finish()
        .ops;
        assert_eq!((heads(&ops), rects(&ops)), (3, 2));
        // No head once the piece is over.
        let done = cursor_art(&engraving, None, &[], None, 1.0, theme)
            .finish()
            .ops;
        assert_eq!((heads(&done), rects(&done)), (0, 0));
        // The page itself colours every head of the steps by its hand.
        let page = sheet_art(&engraving, 1.0, theme).finish().ops;
        assert!(heads(&page) > engraving.hands().count());
    }
}
