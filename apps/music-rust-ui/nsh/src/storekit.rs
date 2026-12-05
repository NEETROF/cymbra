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

//! The App Store, as an app made with nsh reaches it: Apple's StoreKit 2, which
//! is Swift's alone. The app's one Swift file (`ios/store.swift`) asks it, and
//! this module is that file's caller: two C functions, each answered once,
//! later, with a line of JSON ([`crate::shop::heard`] reads it). `build.rs`
//! compiles the Swift; nsh has no module for a store, and nothing of nsh is in
//! here but the queue the answers come back through ([`crate::inbox`]).
//!
//! An earlier version went through StoreKit's original interface instead, the
//! one Objective-C bindings can call, all of it marked deprecated by Apple
//! (SHOP.md tells both).
//!
//! **The local test store.** In a simulator, Apple's own test framework can
//! stand in for the App Store: it reads what is for sale from a file of the app
//! (`Cymbra.storekit`, which `ios/bundle.sh` puts in a simulator build only),
//! asks for no account and charges nothing. Xcode normally sets it up when it
//! launches an app; a session made by the app itself does the same without
//! Xcode. A device build has no such file, and talks to the real App Store.
//!
//! Two things that session needs, each found the hard way:
//!
//! - the test framework is linked against XCTest, which is in Xcode and not in
//!   the simulator: `ios/bundle.sh` tells a simulator binary where;
//! - the file must not name a country. With `"_storefront": "FRA"` in its
//!   settings, in a simulator whose own store is the United States', StoreKit
//!   and its daemon told each other that the store had changed without end —
//!   some two thousand times a second, and the purchase sheet ten seconds late.

use std::ffi::{CStr, CString, c_char, c_void};
use std::sync::OnceLock;

use crate::inbox::Inbox;
use crate::shop::{Ask, Told, heard};

/// Where Swift answers: the pointer it was given, and JSON alive for the call.
type Reply = extern "C" fn(*mut c_void, *const c_char);

// `ios/store.swift`, by the names it gives a C caller.
unsafe extern "C" {
    fn cymbra_store_offers(ids: *const c_char, context: *mut c_void, reply: Reply);
    fn cymbra_store_buy(id: *const c_char, context: *mut c_void, reply: Reply);
}

/// What one question leaves with Swift until its answer.
struct Asked {
    told: Inbox<Told>,
    /// Whether the local test store answers.
    local: bool,
}

/// Swift's answer to one question, on a thread of Swift's.
extern "C" fn answered(context: *mut c_void, answer: *const c_char) {
    // SAFETY: `context` is the box `ask` left for this one answer, and Swift
    // answers each question once; `answer` is a C string alive for the call.
    let (asked, answer) = unsafe {
        (
            Box::from_raw(context.cast::<Asked>()),
            CStr::from_ptr(answer).to_string_lossy(),
        )
    };
    asked.told.push(heard(&answer, asked.local));
}

/// Apple's local test store. A simulator's only: a device build has none of
/// this code, whatever is in its bundle.
#[cfg(target_abi = "sim")]
mod local {
    use objc2::msg_send;
    use objc2::rc::{Allocated, Retained};
    use objc2::runtime::{AnyClass, AnyObject};
    use objc2_foundation::{NSBundle, NSError, NSString, NSURL};

    /// What is for sale in the local test store, beside the executable.
    const CATALOGUE: &str = "Cymbra.storekit";
    /// Where a simulator keeps Apple's test framework, under its own root: a
    /// simulator's files are a directory of the Mac's (`SIMULATOR_ROOT`).
    const TEST_FRAMEWORK: &str = "/Developer/Library/Frameworks/StoreKitTest.framework";

    /// The local test store, if this build carries its catalogue: whether it
    /// now stands in for the App Store.
    pub(super) fn open() -> bool {
        let Some(catalogue) = std::env::current_exe()
            .ok()
            .and_then(|executable| Some(executable.parent()?.join(CATALOGUE)))
            .filter(|catalogue| catalogue.exists())
        else {
            return false;
        };
        let root = std::env::var("SIMULATOR_ROOT").unwrap_or_default();
        let framework =
            NSBundle::bundleWithPath(&NSString::from_str(&format!("{root}{TEST_FRAMEWORK}")));
        let Some(framework) = framework else {
            log::warn!("the local test store: no test framework in this system");
            return false;
        };
        // SAFETY: loading a framework of the system's, once, on the main thread.
        if let Err(error) = unsafe { framework.loadAndReturnError() } {
            log::warn!(
                "the local test store: its framework does not load: {} {}",
                error.localizedDescription(),
                error
                    .localizedFailureReason()
                    .map(|reason| reason.to_string())
                    .unwrap_or_default()
            );
            return false;
        }
        let Some(class) = AnyClass::get(c"SKTestSession") else {
            log::warn!("the local test store: the test framework has no session");
            return false;
        };
        let url = NSURL::fileURLWithPath(&NSString::from_str(&catalogue.to_string_lossy()));
        // SAFETY: `SKTestSession` is declared in StoreKitTest's headers with this
        // initialiser and these two methods; the session is never released.
        let session: Result<Retained<AnyObject>, Retained<NSError>> = unsafe {
            let session: Allocated<AnyObject> = msg_send![class, alloc];
            msg_send![session, initWithContentsOfURL: &*url, error: _]
        };
        match session {
            Ok(session) => {
                // SAFETY: as above. Every launch starts with nothing bought, and
                // the store's own confirmation sheet shown.
                unsafe {
                    let () = msg_send![&*session, clearTransactions];
                    let () = msg_send![&*session, setDisableDialogs: false];
                }
                // The store is local for as long as the session lives: for good.
                std::mem::forget(session);
                true
            }
            Err(error) => {
                log::warn!("the local test store: {}", error.localizedDescription());
                false
            }
        }
    }
}

/// A device has the App Store and no other.
#[cfg(not(target_abi = "sim"))]
mod local {
    pub(super) fn open() -> bool {
        false
    }
}

/// On the main thread: put `ask` to the store. The answer comes through `told`.
pub(crate) fn ask(ask: Ask, told: &Inbox<Told>) {
    static LOCAL: OnceLock<bool> = OnceLock::new();
    let local = *LOCAL.get_or_init(local::open);
    let (question, put): (_, unsafe extern "C" fn(_, _, _)) = match &ask {
        Ask::Offers(ids) => (CString::new(ids.join("\n")), cymbra_store_offers),
        Ask::Buy(id) => (CString::new(id.as_str()), cymbra_store_buy),
    };
    let Ok(question) = question else {
        told.push(Told::Failed(format!("not a product's name: {ask:?}")));
        return;
    };
    let asked = Box::new(Asked {
        told: told.clone(),
        local,
    });
    // SAFETY: Swift copies the question before it returns, and gives the box
    // back to `answered`, once.
    unsafe { put(question.as_ptr(), Box::into_raw(asked).cast(), answered) };
}
