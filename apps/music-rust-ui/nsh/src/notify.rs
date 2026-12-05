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

//! Pushes: whether an app made with nsh can be told something while nobody is
//! looking at it. A trial, beside the hub's ([`crate::hub`]) and the shop's
//! ([`crate::shop`]).
//!
//! What is tried is the part that needs the device: asking the person, being
//! given the address a push service reaches this device at, a push arriving
//! while the app is open, and one pressed — which opens the score it names,
//! whether the app was in front, behind or not running. On iOS that is nsh's own
//! ([`crate::apns`]).
//!
//! What is deliberately not here: sending. In the Flutter app the address goes
//! to Firebase and from there to the backend, which is what sends; here the
//! address ends on this screen, and the pushes are a simulator's.

use std::sync::Arc;

use nsh_core::JsonValue;
use nsh_core::notifications::NotificationPermission;
use nsh_core::prelude::*;

use crate::hub::{bad, button, good, note};
use crate::inbox::Inbox;
use crate::theme::{self, c};

/// The `testID` of the section.
pub const NOTIFY_TEST_ID: &str = "notify";
/// The `testID` of the button that asks the person.
pub const ALLOW_TEST_ID: &str = "notify-allow";

/// The key of a push's payload that names the score a press opens
/// ([`crate::catalog`]'s identifiers).
pub const SCORE_KEY: &str = "score";

/// A push, as far as the app reads it.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct Push {
    pub title: String,
    pub body: String,
    /// The score a press opens ([`SCORE_KEY`]).
    pub score: Option<String>,
}

impl Push {
    /// What Apple's payload says: `aps.alert` is a sentence or a title and a
    /// body, and everything beside `aps` is the sender's own.
    pub fn of(payload: &JsonValue) -> Self {
        let text = |value: Option<&JsonValue>| {
            value
                .and_then(JsonValue::as_str)
                .unwrap_or_default()
                .to_owned()
        };
        let alert = payload.get("aps").and_then(|aps| aps.get("alert"));
        let (title, body) = match alert {
            Some(JsonValue::String(sentence)) => (String::new(), sentence.clone()),
            Some(alert) => (text(alert.get("title")), text(alert.get("body"))),
            None => Default::default(),
        };
        let score = payload
            .get(SCORE_KEY)
            .and_then(JsonValue::as_str)
            .map(str::to_owned);
        Self { title, body, score }
    }

    /// The push in a line.
    pub fn words(&self) -> String {
        match (self.title.is_empty(), self.body.is_empty()) {
            (false, false) => format!("{} — {}", self.title, self.body),
            (false, true) => self.title.clone(),
            (true, false) => self.body.clone(),
            (true, true) => "a push without words".to_owned(),
        }
    }
}

/// What the system is asked.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Ask {
    /// Whether notifications are allowed, without asking the person.
    Look,
    /// Ask the person, if they were never asked.
    Allow,
}

/// What the system says, whenever it does.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Told {
    Permission(NotificationPermission),
    /// The address a push service reaches this device at.
    Address(Vec<u8>),
    /// The system gave none, and why.
    NoAddress(String),
    /// A push arrived while the app was in front.
    Arrived(Push),
    /// The person pressed a push, which may have started the app.
    Pressed(Push),
    /// Firebase, where its library is in the build ([`crate::fcm`]).
    Firebase(Firebase),
}

/// What Firebase says of this device. Its address is the one the Flutter app
/// gives the backend: Firebase sends to Apple's on its behalf.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Firebase {
    /// The build carries the library and no project for it to speak to.
    NoProject,
    Address(String),
    /// Firebase gave none, and why.
    NoAddress(String),
}

/// A test's system: what it answers to a question.
pub type Script = dyn Fn(Ask) -> Vec<Told> + Send + Sync;

/// Where pushes come from.
#[derive(Clone)]
pub enum Pushes {
    /// Apple's, through nsh.
    Apple,
    /// None are tried here: the trial is iOS's.
    Unavailable,
    /// A test's: its answers, and the queue it pushes through later, as a
    /// system does.
    Scripted(Arc<Script>, Inbox<Told>),
}

impl Pushes {
    pub fn of_this_platform() -> Self {
        if cfg!(target_os = "ios") {
            Self::Apple
        } else {
            Self::Unavailable
        }
    }

    /// The queue the system's words arrive in.
    fn told(&self) -> Inbox<Told> {
        match self {
            #[cfg(target_os = "ios")]
            Self::Apple => crate::apns::told().clone(),
            #[cfg(not(target_os = "ios"))]
            Self::Apple => Inbox::new(),
            Self::Unavailable => Inbox::new(),
            Self::Scripted(_, told) => told.clone(),
        }
    }

    /// Put `ask` to the system; what it says arrives in `told`.
    async fn ask(&self, ask: Ask, told: &Inbox<Told>) {
        match self {
            #[cfg(target_os = "ios")]
            Self::Apple => {
                let permission = match ask {
                    Ask::Look => notification_permission().await,
                    Ask::Allow => request_notification_permission().await,
                };
                told.push(Told::Permission(permission));
                // Allowed: the address is asked for, each launch — it changes.
                if permission == NotificationPermission::Granted
                    && let Err(error) = run_on_main_thread(crate::apns::register).await
                {
                    told.push(Told::NoAddress(error.to_string()));
                }
            }
            #[cfg(not(target_os = "ios"))]
            Self::Apple => told.push(Told::Permission(NotificationPermission::Unavailable)),
            Self::Unavailable => {}
            Self::Scripted(script, _) => told.extend(script(ask)),
        }
    }
}

/// Whether the person lets the app notify them, as far as anyone looked.
#[derive(Clone, Copy, PartialEq, Debug)]
enum Standing {
    Unknown,
    Asking,
    Is(NotificationPermission),
}

/// The address a push service reaches this device at.
#[derive(Clone, PartialEq, Debug)]
enum Address {
    None,
    Known(String),
    Refused,
}

/// Firebase's address for this device, where anything was said of it.
#[derive(Clone, PartialEq, Debug)]
enum Relay {
    Silent,
    NoProject,
    Known(String),
    Refused,
}

/// The last push the app heard of.
#[derive(Clone, PartialEq, Debug)]
enum Last {
    None,
    Arrived(Push),
    Pressed(Push),
}

/// The section's state, which outlives the library screen like the hub's.
#[derive(Clone)]
pub(crate) struct Notify {
    pushes: Pushes,
    standing: Signal<Standing>,
    address: Signal<Address>,
    relay: Signal<Relay>,
    last: Signal<Last>,
    asks: Inbox<Ask>,
}

impl Notify {
    /// Call inside the app's view, for the same reason as [`crate::hub`]'s.
    /// `open` is told the score a pressed push names.
    pub(crate) fn new(pushes: Pushes, open: impl Fn(&str) + 'static) -> Self {
        let notify = Self {
            pushes,
            standing: signal(Standing::Unknown),
            address: signal(Address::None),
            relay: signal(Relay::Silent),
            last: signal(Last::None),
            asks: Inbox::new(),
        };
        let told = notify.pushes.told();
        let _asks = spawn({
            let (notify, told) = (notify.clone(), told.clone());
            async move {
                loop {
                    for ask in notify.asks.next().await {
                        if ask == Ask::Allow {
                            notify.standing.set(Standing::Asking);
                        }
                        notify.pushes.ask(ask, &told).await;
                    }
                }
            }
        });
        // The system speaks when it pleases: a push arrives, one is pressed —
        // the one that started the app first.
        let _told = spawn({
            let notify = notify.clone();
            async move {
                loop {
                    for told in told.next().await {
                        notify.hear(told, &open);
                    }
                }
            }
        });
        // Someone who allowed notifications on an earlier day is not asked
        // again, and their device has an address from the first screen on.
        if !matches!(notify.pushes, Pushes::Unavailable) {
            notify.asks.push(Ask::Look);
        }
        notify
    }

    fn hear(&self, told: Told, open: &impl Fn(&str)) {
        match told {
            Told::Permission(permission) => self.standing.set(Standing::Is(permission)),
            Told::Address(address) => self.address.set(Address::Known(short(&address))),
            Told::NoAddress(cause) => {
                log::warn!("pushes: no address: {cause}");
                self.address.set(Address::Refused);
            }
            Told::Firebase(Firebase::NoProject) => self.relay.set(Relay::NoProject),
            Told::Firebase(Firebase::Address(address)) => {
                self.relay.set(Relay::Known(short_word(&address)));
            }
            Told::Firebase(Firebase::NoAddress(cause)) => {
                log::warn!("pushes: no address from Firebase: {cause}");
                self.relay.set(Relay::Refused);
            }
            Told::Arrived(push) => self.last.set(Last::Arrived(push)),
            Told::Pressed(push) => {
                if let Some(score) = &push.score {
                    open(score);
                }
                self.last.set(Last::Pressed(push));
            }
        }
    }
}

/// An address for a person to recognise, not to copy: its start and its size.
pub fn short(address: &[u8]) -> String {
    let start: String = address
        .iter()
        .take(4)
        .map(|byte| format!("{byte:02x}"))
        .collect();
    format!("{start}… ({} bytes)", address.len())
}

/// The same for an address made of letters, as Firebase's is.
pub fn short_word(address: &str) -> String {
    let start: String = address.chars().take(8).collect();
    format!("{start}… ({} characters)", address.chars().count())
}

/// The section, under the shop's.
pub(crate) fn notify_view(notify: &Notify) -> AnyElement {
    let (standing, address, last) = (notify.standing, notify.address, notify.last);
    let relay = notify.relay;
    let section = view()
        .test_id(NOTIFY_TEST_ID)
        .flex_col()
        .px(px(16.0))
        .pt(px(20.0))
        .gap_y(px(10.0))
        .child(
            text("NOTIFICATIONS")
                .text_size(px(15.0))
                .font_weight(FontWeight::EXTRA_BOLD)
                .letter_spacing(px(0.5))
                .text_color(c(theme::PRIMARY)),
        );
    if matches!(notify.pushes, Pushes::Unavailable) {
        return section
            .child(note("Pushes are tried on iOS only."))
            .into_element();
    }
    let allow = {
        let asks = notify.asks.clone();
        move |_: &()| asks.push(Ask::Allow)
    };
    section
        .child(
            view()
                .flex_row()
                .flex_wrap()
                .items_center()
                .gap_x(px(12.0))
                .gap_y(px(8.0))
                .child(button(ALLOW_TEST_ID, "Allow notifications", false, allow))
                .child(dynamic(move || match standing.get() {
                    Standing::Unknown | Standing::Is(NotificationPermission::Default) => {
                        note("Nobody is asked until then.")
                    }
                    Standing::Asking => note("Asking…"),
                    Standing::Is(NotificationPermission::Granted) => {
                        good("Notifications are allowed.")
                    }
                    Standing::Is(NotificationPermission::Denied) => {
                        bad("Notifications are refused: only the system's settings change that.")
                    }
                    Standing::Is(NotificationPermission::Unavailable) => {
                        bad("This system shows no notifications.")
                    }
                })),
        )
        .child(dynamic(move || match address.get() {
            Address::None => view().into_element(),
            Address::Known(address) => {
                note(format!("This device's address for pushes: {address}")).into_element()
            }
            Address::Refused => {
                bad("The system gave this device no address for pushes.").into_element()
            }
        }))
        .child(dynamic(move || match relay.get() {
            Relay::Silent => view().into_element(),
            Relay::NoProject => {
                note("Firebase is in this build, with no project to speak to.").into_element()
            }
            Relay::Known(address) => {
                note(format!("Firebase's address for this device: {address}")).into_element()
            }
            Relay::Refused => bad("Firebase gave this device no address.").into_element(),
        }))
        .child(dynamic(move || match last.get() {
            Last::None => view().into_element(),
            Last::Arrived(push) => {
                note(format!("Arrived while the app was open: {}", push.words())).into_element()
            }
            Last::Pressed(push) => {
                good(format!("Opened from a notification: {}", push.words())).into_element()
            }
        }))
        .into_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn payload(json: &str) -> JsonValue {
        json.parse().expect("a payload")
    }

    #[test]
    fn a_push_is_read_as_apple_writes_it() {
        let push = Push::of(&payload(
            r#"{"aps": {"alert": {"title": "Time to practise", "body": "Ode to Joy is waiting."}, "sound": "default"}, "score": "ode-to-joy"}"#,
        ));
        assert_eq!(
            push,
            Push {
                title: "Time to practise".to_owned(),
                body: "Ode to Joy is waiting.".to_owned(),
                score: Some("ode-to-joy".to_owned()),
            }
        );
        assert_eq!(push.words(), "Time to practise — Ode to Joy is waiting.");
    }

    #[test]
    fn an_alert_that_is_one_sentence_is_the_body() {
        let push = Push::of(&payload(r#"{"aps": {"alert": "Hello"}}"#));
        assert_eq!((push.title.as_str(), push.body.as_str()), ("", "Hello"));
        assert_eq!(push.score, None);
        assert_eq!(push.words(), "Hello");
    }

    #[test]
    fn a_push_that_says_nothing_is_still_a_push() {
        // A silent one, or a payload that is not what was expected.
        for json in [
            r#"{"aps": {"content-available": 1}}"#,
            r#"{}"#,
            r#"{"aps": {"alert": 3}, "score": 7}"#,
            r#"[]"#,
        ] {
            let push = Push::of(&payload(json));
            assert_eq!(push, Push::default(), "{json}");
            assert_eq!(push.words(), "a push without words");
        }
        let titled = Push::of(&payload(r#"{"aps": {"alert": {"title": "Only this"}}}"#));
        assert_eq!(titled.words(), "Only this");
    }

    #[test]
    fn an_address_is_shown_by_its_start_and_its_size() {
        let address: Vec<u8> = (0..32).collect();
        assert_eq!(short(&address), "00010203… (32 bytes)");
        assert_eq!(short(&[0xab]), "ab… (1 bytes)");
    }

    #[test]
    fn firebases_address_is_shown_by_its_start_and_its_size() {
        assert_eq!(
            short_word("dQw4w9WgXcQ:APA91bHun4MxP5egoKMwt2KZFBaFUH"),
            "dQw4w9Wg… (42 characters)"
        );
        assert_eq!(short_word("é"), "é… (1 characters)");
    }

    #[test]
    fn pushes_are_offered_where_they_are_tried() {
        let offered = matches!(Pushes::of_this_platform(), Pushes::Apple);
        assert_eq!(offered, cfg!(target_os = "ios"));
    }
}
