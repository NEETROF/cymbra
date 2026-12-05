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

//! The keyboards plugged into the machine, through CoreMIDI (macOS and iOS).
//!
//! Three things CoreMIDI wants, each learned the hard way in the Flutter app:
//!
//! - **The client is created on the main thread.** Its notifications — a keyboard
//!   plugged in, unplugged — are delivered on the run loop of the thread that
//!   created it, and only the main thread's run loop is sure to be running. A
//!   client made on a background thread enumerates once and never hears again.
//! - **The client is never dropped.** It lives in a main-thread slot for as long as
//!   the process does.
//! - **Every source is connected, not "the" keyboard.** There is no picker in this
//!   prototype: whatever is plugged in plays.
//!
//! Key presses arrive on a CoreMIDI thread and leave through the [`Inbox`].

use crate::inbox::Inbox;
#[cfg(not(any(target_os = "macos", target_os = "ios")))]
use crate::inbox::Message;

/// Start listening to every MIDI source, now and as they come and go, and report
/// through `inbox`. Call from the engine thread, inside a view.
pub fn listen(inbox: Inbox) {
    #[cfg(any(target_os = "macos", target_os = "ios"))]
    apple::listen(inbox);
    #[cfg(not(any(target_os = "macos", target_os = "ios")))]
    inbox.push(Message::Unavailable(
        "this prototype reads MIDI keyboards on macOS and iOS only".into(),
    ));
}

#[cfg(any(target_os = "macos", target_os = "ios"))]
mod apple {
    use std::cell::RefCell;

    use coremidi::{Client, InputPort, Notification, PacketList, Sources};
    use music_ui_play::midi::Parser;
    use nsh_core::prelude::*;

    use crate::inbox::{Inbox, Message};

    const CLIENT_NAME: &str = "Cymbra play prototype";

    struct Connection {
        /// Kept alive: dropping the client would end the notifications.
        _client: Client,
        port: InputPort,
        /// The sources the port is connected to, as `(unique id, name)`.
        connected: Vec<(Option<u32>, String)>,
        inbox: Inbox,
    }

    thread_local! {
        /// The one connection, on the main thread: where it is made and where
        /// CoreMIDI's notifications find it again.
        static CONNECTION: RefCell<Option<Connection>> = const { RefCell::new(None) };
    }

    pub fn listen(inbox: Inbox) {
        let failures = inbox.clone();
        let _start = spawn(async move {
            let failure = match run_on_main_thread(move || start(inbox)).await {
                Ok(Ok(())) => return,
                Ok(Err(reason)) => reason,
                Err(error) => error.to_string(),
            };
            failures.push(Message::Unavailable(failure));
        });
    }

    /// On the main thread: make the client and its port, connect what is there.
    fn start(inbox: Inbox) -> Result<(), String> {
        if CONNECTION.with(|slot| slot.borrow().is_some()) {
            return Err("MIDI is already being listened to".into());
        }
        let client = Client::new_with_notifications(CLIENT_NAME, |notification: &Notification| {
            if matches!(
                notification,
                Notification::ObjectAdded(_)
                    | Notification::ObjectRemoved(_)
                    | Notification::SetupChanged
            ) {
                rescan();
            }
        })
        .map_err(|status| format!("CoreMIDI refused a client (status {status})"))?;

        let keys = inbox.clone();
        let mut parser = Parser::new();
        let port = client
            .input_port("keys", move |packets: &PacketList| {
                let mut batch = Vec::new();
                for packet in packets.iter() {
                    parser.feed(packet.data(), |key| batch.push(Message::Key(key)));
                }
                if !batch.is_empty() {
                    keys.extend(batch);
                }
            })
            .map_err(|status| format!("CoreMIDI refused an input port (status {status})"))?;

        CONNECTION.with(|slot| {
            *slot.borrow_mut() = Some(Connection {
                _client: client,
                port,
                connected: Vec::new(),
                inbox,
            });
        });
        rescan();
        Ok(())
    }

    /// Connect the sources that appeared, forget those that left, and say which
    /// keyboards are listened to now.
    fn rescan() {
        CONNECTION.with(|slot| {
            // A notification delivered while a rescan is running is answered by
            // that rescan.
            let Ok(mut slot) = slot.try_borrow_mut() else {
                return;
            };
            let Some(connection) = slot.as_mut() else {
                return;
            };
            let mut now = Vec::new();
            for source in Sources {
                let name = source
                    .display_name()
                    .unwrap_or_else(|| "MIDI keyboard".to_owned());
                let key = (source.unique_id(), name);
                if !connection.connected.contains(&key)
                    && let Err(status) = connection.port.connect_source(&source)
                {
                    eprintln!("could not listen to {:?} (status {status})", key.1);
                    continue;
                }
                now.push(key);
            }
            let names = now.iter().map(|(_, name)| name.clone()).collect();
            connection.connected = now;
            connection.inbox.push(Message::Keyboards(names));
        });
    }
}
