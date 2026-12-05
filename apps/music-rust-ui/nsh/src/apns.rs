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

//! Apple's pushes, as an app made with nsh hears of them. All of it is nsh's
//! own: its iOS backend owns the application delegate and the notification
//! centre's, and hands an app's crate what they are told.
//!
//! - the address a push service reaches the device at, or why there is none
//!   (`on_application_event`);
//! - a push that arrives while the app is in front, and a push the person
//!   pressed — the one that started the app included
//!   (`set_foreign_handler`: "foreign" is nsh's word for a notification it did
//!   not show itself).
//!
//! The one call that is not nsh's is the request for the address
//! ([`register`]): nsh leaves it to the app, so that an app that wants no pushes
//! never looks to the system as if it handled them.

use std::sync::{Once, OnceLock};

use nsh_platform_apple::notifications::{
    ForeignNotification, ForeignNotificationHandler, Presentation, set_foreign_handler,
};
use nsh_platform_ios::{ApplicationEvent, on_application_event};
use objc2::MainThreadMarker;
use objc2_ui_kit::UIApplication;

use crate::inbox::Inbox;
use crate::notify::{Push, Told};

/// What the system said, for the screen to read ([`crate::notify`]). It is the
/// app's, not a screen's: a press can come before there is a screen.
pub(crate) fn told() -> &'static Inbox<Told> {
    static TOLD: OnceLock<Inbox<Told>> = OnceLock::new();
    TOLD.get_or_init(Inbox::new)
}

/// Listen to the system. On the main thread, before the app runs: nsh decides
/// then whether its delegate hears of pushes at all. Once, however it is
/// called — each call would otherwise add a listener.
pub fn install() {
    static ONCE: Once = Once::new();
    ONCE.call_once(|| {
        on_application_event(|event| match event {
            // Firebase, where a build carries it, is given its project as an
            // app delegate would give it: once the app has launched.
            ApplicationEvent::Launched { .. } => {
                if let Some(said) = crate::fcm::configure() {
                    told().push(Told::Firebase(said));
                }
            }
            ApplicationEvent::RegisteredForRemoteNotifications { device_token, .. } => {
                told().push(Told::Address(device_token.to_vec()));
                // Apple's address is what Firebase makes its own from.
                crate::fcm::address(device_token, told());
            }
            ApplicationEvent::FailedToRegisterForRemoteNotifications { error, .. } => {
                told().push(Told::NoAddress((*error).to_owned()));
            }
            // What a push says without showing anything (a "silent" one), or
            // says as well as showing: heard, and nothing done with it here.
            ApplicationEvent::RemoteNotification { user_info, .. } => {
                log::warn!("pushes: delivered to the app: {}", user_info.to_json());
            }
            _ => {}
        });
        set_foreign_handler(Handler);
    });
}

struct Handler;

impl ForeignNotificationHandler for Handler {
    /// In front, a push shows as it does behind, and the screen says so too.
    fn presentation(&self, notification: &ForeignNotification) -> Presentation {
        told().push(Told::Arrived(Push::of(&notification.user_info)));
        Presentation::default()
    }

    fn pressed(&self, notification: &ForeignNotification) {
        told().push(Told::Pressed(Push::of(&notification.user_info)));
    }
}

/// On the main thread: ask the system for this device's address. The answer
/// comes to [`install`]'s listener.
pub(crate) fn register() {
    let main = MainThreadMarker::new().expect("the address is asked for on the main thread");
    UIApplication::sharedApplication(main).registerForRemoteNotifications();
}
