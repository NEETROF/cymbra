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

//! Two things are read from the repository rather than copied here: the backend's
//! contract (`backend/*/proto`, what the Flutter app generates its Dart client
//! from) and the app's own environment file (`apps/music/config/prod.json`: where
//! the backend is, and which Google clients sign in).
//!
//! `CYMBRA_CONFIG=<file>` builds against another environment file (`dev.json`).
//! Needs `protoc` on the path, like the backend's own build.

use std::env;
use std::path::PathBuf;

/// The keys of the environment file this crate reads, each handed to the code as
/// a compile-time variable of the same name.
const KEYS: [&str; 5] = [
    "CYMBRA_GRPC_HOST",
    "CYMBRA_GRPC_PORT",
    "CYMBRA_GRPC_SECURE",
    "GOOGLE_CLIENT_ID",
    "GOOGLE_SERVER_CLIENT_ID",
];

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let repo = PathBuf::from(env::var("CARGO_MANIFEST_DIR")?).join("../../..");

    let protos = [
        "backend/auth-port/proto/auth.proto",
        "backend/music/proto/score.proto",
        "backend/feature-flags/proto/flags.proto",
    ]
    .map(|proto| repo.join(proto));
    let includes: Vec<PathBuf> = protos
        .iter()
        .filter_map(|proto| proto.parent().map(PathBuf::from))
        .collect();
    // The client only: this is an app, not a server.
    tonic_build::configure()
        .build_server(false)
        .compile_protos(&protos, &includes)?;

    // A desktop's Google client is not in that file: it comes from the
    // environment of the build, under the names the Flutter app is built with
    // (`Config::bundled` reads them).
    println!("cargo:rerun-if-env-changed=DESKTOP_GOOGLE_CLIENT_ID");
    println!("cargo:rerun-if-env-changed=DESKTOP_GOOGLE_CLIENT_SECRET");
    println!("cargo:rerun-if-env-changed=CYMBRA_CONFIG");
    let config = env::var_os("CYMBRA_CONFIG")
        .map_or_else(|| repo.join("apps/music/config/prod.json"), PathBuf::from);
    println!("cargo:rerun-if-changed={}", config.display());
    let values: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(&config)?)?;
    for key in KEYS {
        let value = match values.get(key) {
            Some(serde_json::Value::String(text)) => text.clone(),
            Some(other) => other.to_string(),
            None => return Err(format!("{}: no {key}", config.display()).into()),
        };
        println!("cargo:rustc-env={key}={value}");
    }
    Ok(())
}
