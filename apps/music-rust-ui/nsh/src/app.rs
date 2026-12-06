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

//! The app: the library, and the player it opens — the two screens the Flutter app
//! is to someone who has no account — and, above the library's shelves, the hub
//! ([`crate::hub`]): what the backend gives someone who has one. Under it, two
//! more trials: the shop ([`crate::shop`]) and pushes ([`crate::notify`]).

use std::cell::RefCell;
use std::rc::Rc;
use std::time::Duration;

use music_ui_play::KeyEvent;
use nsh_core::element::desktop::window as app_window;
use nsh_core::prelude::*;

use crate::catalog::{self, Instrument};
use crate::hub::{Backend, Hub};
use crate::inbox::{Inbox, Message};
use crate::library::{Sections, library_view};
use crate::measure;
use crate::midi;
use crate::notify::{Notify, Pushes};
use crate::play::{Keyboards, Keys};
use crate::player::{Clock, Input, KeySink, player_view};
use crate::settings::Settings;
use crate::shop::{Shop, Store};
use crate::sound;

/// What of the world outside the app is in it: each is a trial, and absent
/// from an app a test plays unless the test brings its own.
#[derive(Clone, Default)]
pub struct Outside {
    pub backend: Option<Backend>,
    pub store: Option<Store>,
    pub pushes: Option<Pushes>,
}

/// The window, as an app declares it. Played by a test, the app has no hub, no
/// shop and no pushes: nothing of a test's reaches a server, a store or the
/// system (see [`cymbra_window_with`], [`cymbra_window_selling`] and
/// [`cymbra_window_notified`]).
pub fn cymbra_window(keys: Keys) -> impl IntoElement {
    let outside = match keys {
        Keys::From(_) => Outside::default(),
        Keys::Midi | Keys::Demo if measure::alone() => Outside::default(),
        Keys::Midi | Keys::Demo => Outside {
            backend: Backend::bundled(),
            store: Some(Store::of_this_platform()),
            pushes: Some(Pushes::of_this_platform()),
        },
    };
    window(keys, outside)
}

/// The window, over a backend of the caller's — or none, and no hub.
pub fn cymbra_window_with(keys: Keys, backend: Option<Backend>) -> impl IntoElement {
    let outside = Outside {
        backend,
        ..Outside::default()
    };
    window(keys, outside)
}

/// The window, over a store of the caller's.
pub fn cymbra_window_selling(keys: Keys, store: Store) -> impl IntoElement {
    let outside = Outside {
        store: Some(store),
        ..Outside::default()
    };
    window(keys, outside)
}

/// The window, over pushes of the caller's.
pub fn cymbra_window_notified(keys: Keys, pushes: Pushes) -> impl IntoElement {
    let outside = Outside {
        pushes: Some(pushes),
        ..Outside::default()
    };
    window(keys, outside)
}

fn window(keys: Keys, outside: Outside) -> impl IntoElement {
    app_window()
        .id("main")
        .content(move || cymbra_view(keys.clone(), outside.clone()))
}

/// The app's one view: the library until a score is opened, then that score's
/// player until it is left.
///
/// The keyboards are listened to here, once, for as long as the app runs — a
/// player comes and goes, the MIDI client does not — and each key goes to the
/// player on screen, if there is one.
pub fn cymbra_view(keys: Keys, outside: Outside) -> AnyElement {
    // Android runs no `main` of ours: a measurement begins here (elsewhere it
    // already has, and this says nothing twice).
    measure::begin();
    // A measurement may start on a score (`CYMBRA_MEASURE`, see `measure`).
    let open = signal(measure::asked().map(|(entry, _)| entry.id));
    if measure::on() {
        let _first = spawn(async {
            // The first frame mounts the screen; by the second it is on screen.
            next_frame().await;
            next_frame().await;
            measure::say("first-frame");
            if measure::asked().is_none() {
                measure::say("screen library");
                // Left alone on the library, once start-up is over.
                timer(Duration::from_secs(8)).await;
                let (cpu, span) = (measure::cpu_seconds(), Duration::from_secs(5));
                timer(span).await;
                measure::say(&format!("idle {}", measure::usage(cpu, span)));
                measure::done();
            }
        });
    }
    // Like the keyboards, the session is the app's, not the library's — and so
    // is what the store said, and what the system did. A pressed push opens the
    // score it names, whatever is on screen.
    let sections = Sections {
        hub: outside.backend.map(Hub::new),
        shop: outside.store.map(Shop::new),
        notify: outside.pushes.map(|pushes| {
            Notify::new(pushes, move |score| {
                if let Some(entry) = catalog::entry(score) {
                    open.set(Some(entry.id));
                }
            })
        }),
    };
    let instrument = signal(Instrument::default());
    let settings = signal(Settings::default());
    let keyboards = signal(Keyboards::Searching);
    let sink: KeySink = Rc::new(RefCell::new(None));

    let (inbox, clock) = match keys {
        Keys::From(inbox) => (inbox, Clock::Manual),
        Keys::Midi | Keys::Demo => {
            let inbox = Inbox::new();
            midi::listen(inbox.clone());
            // Like the keyboards, the sound is the app's, not a screen's: the
            // piano is read once, while the library is being looked at.
            sound::start();
            let demo = matches!(keys, Keys::Demo);
            (inbox, Clock::Frames { demo })
        }
    };
    let _keys = spawn({
        let sink = sink.clone();
        async move {
            loop {
                for message in inbox.next().await {
                    let input = match message {
                        Message::Keyboards(names) => {
                            keyboards.set(Keyboards::Listening(names));
                            continue;
                        }
                        Message::Unavailable(reason) => {
                            keyboards.set(Keyboards::Unavailable(reason));
                            continue;
                        }
                        Message::Key(KeyEvent::Down { pitch, velocity }) => {
                            Input::Down { pitch, velocity }
                        }
                        Message::Key(KeyEvent::Up { pitch }) => Input::Up { pitch },
                        Message::Tick(ms) => Input::Tick(f64::from(ms)),
                    };
                    // A key played at the library goes nowhere. The player is
                    // looked up for each message: one of them may close it.
                    let player = sink.borrow().clone();
                    if let Some(player) = player {
                        player(input);
                    }
                }
            }
        }
    });

    view()
        .flex_1()
        .child(dynamic(move || match open.get().and_then(catalog::entry) {
            None => library_view(instrument, sections.clone(), move |entry| {
                open.set(Some(entry.id));
            }),
            Some(entry) => {
                player_view(entry, settings, keyboards, sink.clone(), clock, move || {
                    open.set(None);
                })
            }
        }))
        .into_element()
}
