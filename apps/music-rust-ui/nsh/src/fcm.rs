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

//! Firebase's own library for iOS, called from Rust: the one the Flutter app's
//! `firebase_messaging` plugin wraps. It turns Apple's address for this device
//! ([`crate::apns`]) into Firebase's, which is the one the backend keeps and
//! sends to.
//!
//! The library is Objective-C (and a little Swift), built apart
//! (`ios/firebase/build.sh`) and linked into the binary only when a build asks
//! for it (`IOS_FIREBASE=1 ios/bundle.sh simulator`). Nothing here names one of
//! its symbols: its classes are looked up by name when the app runs, so the
//! same code builds, and says so, where the library is not.
//!
//! Firebase would rather find things out by replacing the app's delegate with
//! one of its own. That delegate is nsh's here, so Firebase is told to leave it
//! alone (`FirebaseAppDelegateProxyEnabled`, in Info.plist) and is handed
//! Apple's address by this module instead.

use std::ffi::CStr;
use std::panic::AssertUnwindSafe;
use std::sync::atomic::{AtomicBool, Ordering};

use block2::RcBlock;
use objc2::rc::{Allocated, Retained};
use objc2::runtime::{AnyClass, AnyObject};
use objc2::{exception, msg_send};
use objc2_foundation::{NSBundle, NSData, NSError, NSString, ns_string};

use crate::inbox::Inbox;
use crate::notify::{Firebase, Told};

/// Whether Firebase was given a project to speak to ([`configure`]).
static READY: AtomicBool = AtomicBool::new(false);

/// `FIRMessagingAPNSTokenType`: which of Apple's two push services an address
/// belongs to. Left to itself Firebase takes a simulator for a production
/// device — written when a simulator had no address at all — and the pushes it
/// sends then go to the service that does not know the address.
#[cfg(target_abi = "sim")]
const KIND: isize = 1; // sandbox
#[cfg(not(target_abi = "sim"))]
const KIND: isize = 0; // unknown: Firebase reads it from the app's signature

fn class(name: &CStr) -> Option<&'static AnyClass> {
    AnyClass::get(name)
}

/// On the main thread, once the app has launched: give Firebase the project
/// the build carries (`GoogleService-Info.plist`, beside the executable).
/// `None` where the library is not in the build: there is nothing to say.
pub(crate) fn configure() -> Option<Firebase> {
    let (app, options) = (class(c"FIRApp")?, class(c"FIROptions")?);
    let Some(path) = NSBundle::mainBundle().pathForResource_ofType(
        Some(ns_string!("GoogleService-Info")),
        Some(ns_string!("plist")),
    ) else {
        return Some(Firebase::NoProject);
    };
    // SAFETY: `+[FIROptions alloc]`, `-[FIROptions initWithContentsOfFile:]`
    // (nil for a file it cannot read) and `+[FIRApp configureWithOptions:]`,
    // as Firebase's headers declare them.
    let options: Option<Retained<AnyObject>> = unsafe {
        let options: Allocated<AnyObject> = msg_send![options, alloc];
        msg_send![options, initWithContentsOfFile: &*path]
    };
    let Some(options) = options else {
        return Some(Firebase::NoAddress(
            "GoogleService-Info.plist is not a Firebase project's".to_owned(),
        ));
    };
    // Firebase raises an exception for a project it finds malformed.
    let configured = exception::catch(AssertUnwindSafe(|| unsafe {
        let _: () = msg_send![app, configureWithOptions: &*options];
    }));
    match configured {
        Ok(()) => {
            READY.store(true, Ordering::SeqCst);
            None
        }
        Err(raised) => Some(Firebase::NoAddress(format!(
            "Firebase refused the project: {raised:?}"
        ))),
    }
}

/// Hand Firebase Apple's address for this device and ask it for its own, which
/// arrives in `told` — from Firebase's servers, so not at once.
pub(crate) fn address(apns: &[u8], told: &'static Inbox<Told>) {
    if !READY.load(Ordering::SeqCst) {
        return;
    }
    let Some(messaging) = class(c"FIRMessaging") else {
        return;
    };
    // SAFETY: `+[FIRMessaging messaging]` (nil without a configured app).
    let messaging: Option<Retained<AnyObject>> = unsafe { msg_send![messaging, messaging] };
    let Some(messaging) = messaging else {
        told.push(Told::Firebase(Firebase::NoAddress(
            "Firebase has no messaging for this app".to_owned(),
        )));
        return;
    };
    let apns = NSData::with_bytes(apns);
    let answer = RcBlock::new(move |token: *mut NSString, error: *mut NSError| {
        // SAFETY: Firebase passes a string or nil, and an error or nil, both
        // alive for the call.
        let (token, error) = unsafe { (token.as_ref(), error.as_ref()) };
        told.push(Told::Firebase(match (token, error) {
            (Some(token), _) => Firebase::Address(token.to_string()),
            (None, Some(error)) => Firebase::NoAddress(error.localizedDescription().to_string()),
            (None, None) => Firebase::NoAddress("Firebase said nothing".to_owned()),
        }));
    });
    // SAFETY: `-[FIRMessaging setAPNSToken:type:]` and
    // `-[FIRMessaging tokenWithCompletion:]`, as Firebase's headers declare
    // them; the block is copied by Firebase.
    unsafe {
        let _: () = msg_send![&*messaging, setAPNSToken: &*apns, type: KIND];
        let _: () = msg_send![&*messaging, tokenWithCompletion: &*answer];
    }
}
