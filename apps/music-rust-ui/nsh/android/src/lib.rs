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

//! The app as Android loads it: nsh's Java runtime (`AppActivity`) loads this
//! library as `libnsh.so` and asks it to run its root, the same
//! `music_ui_nsh::App` as on every other platform. `android/bundle.sh` wraps it
//! in an APK.

#![cfg(target_os = "android")]

mod surface;

// The cascade on a surface of the app's own, a trial behind `CYMBRA_SURFACE`.
nsh_platform_android::components!(surface::register);

nsh_platform_android::main!(
    // The app is dark whatever the system is: light clock and icons over it.
    nsh_platform_android::Root::of::<music_ui_nsh::App>()
        .status_bar(nsh_core::StatusBarStyle::Light.into())
        // The address a sign-in comes back to (the manifest's second filter):
        // nsh hands the app only the links of schemes its root claims.
        .url_schemes([music_ui_nsh::hub::SIGN_IN_SCHEME])
);
