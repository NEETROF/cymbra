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

//! For iOS only: the app's one Swift file (`ios/store.swift`, StoreKit 2) is
//! compiled into a static library with Xcode's own compiler and linked like a C
//! one would be. Every other target builds nothing here.

use std::env;
use std::path::{Path, PathBuf};
use std::process::Command;

const SWIFT: &str = "ios/store.swift";
/// The oldest iOS the app runs on (`ios/Info.plist`), unless the build says.
const IOS: &str = "16.0";

fn main() {
    println!("cargo:rerun-if-changed={SWIFT}");
    println!("cargo:rerun-if-env-changed=IPHONEOS_DEPLOYMENT_TARGET");
    if env::var("CARGO_CFG_TARGET_OS").as_deref() != Ok("ios") {
        return;
    }
    let simulator = env::var("CARGO_CFG_TARGET_ABI").as_deref() == Ok("sim");
    let (sdk, platform) = if simulator {
        ("iphonesimulator", "iphonesimulator")
    } else {
        ("iphoneos", "iphoneos")
    };
    let arch = match env::var("CARGO_CFG_TARGET_ARCH").as_deref() {
        Ok("aarch64") => "arm64",
        Ok(other) => panic!("no Swift target is known for {other}"),
        Err(_) => panic!("Cargo names the target's architecture"),
    };
    let ios = env::var("IPHONEOS_DEPLOYMENT_TARGET").unwrap_or_else(|_| IOS.to_owned());
    let suffix = if simulator { "-simulator" } else { "" };
    let target = format!("{arch}-apple-ios{ios}{suffix}");

    let sdk_path = xcrun(&["--sdk", sdk, "--show-sdk-path"]);
    let swiftc = xcrun(&["--find", "swiftc"]);
    let out = PathBuf::from(env::var("OUT_DIR").expect("Cargo names the output directory"));
    let library = out.join("libcymbrastore.a");
    let status = Command::new(&swiftc)
        .args(["-parse-as-library", "-emit-library", "-static", "-O"])
        .args(["-module-name", "CymbraStore", "-swift-version", "5"])
        .args(["-warnings-as-errors", "-target", &target, "-sdk", &sdk_path])
        .arg(SWIFT)
        .arg("-o")
        .arg(&library)
        .status()
        .expect("Xcode's Swift compiler runs");
    assert!(status.success(), "{SWIFT} does not compile for {target}");

    println!("cargo:rustc-link-search=native={}", out.display());
    println!("cargo:rustc-link-lib=static=cymbrastore");
    // What Swift code is itself linked against: the language's own libraries,
    // which are the system's (under the SDK), and the few the compiler keeps
    // for systems older than itself (beside the compiler).
    let toolchain = Path::new(&swiftc)
        .ancestors()
        .nth(2)
        .expect("the compiler is in a toolchain's usr/bin")
        .join("lib/swift")
        .join(platform);
    println!("cargo:rustc-link-search=native={}", toolchain.display());
    println!("cargo:rustc-link-search=native={sdk_path}/usr/lib/swift");
    println!("cargo:rustc-link-lib=framework=StoreKit");
}

/// What `xcrun` answers, in a line.
fn xcrun(arguments: &[&str]) -> String {
    let output = Command::new("xcrun")
        .args(arguments)
        .output()
        .expect("Xcode's command-line tools are installed");
    assert!(output.status.success(), "xcrun {arguments:?} failed");
    String::from_utf8(output.stdout)
        .expect("a path")
        .trim()
        .to_owned()
}
