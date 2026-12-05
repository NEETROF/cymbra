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

//! `cargo run -p music-ui-online --example reach` — ask the backend the app is
//! built for whether it is there, without signing in: the one question anyone
//! may ask it (how many feature flags it holds for the app).

use music_ui_online::{Config, Online};

fn main() -> std::process::ExitCode {
    let config = Config::bundled();
    let asked = Online::open(config.clone()).and_then(|online| {
        tokio::runtime::Builder::new_current_thread()
            .build()
            .expect("a thread to wait on")
            .block_on(online.reach())
    });
    match asked {
        Ok(flags) => {
            println!("{} answered: {flags} feature flags", config.host());
            std::process::ExitCode::SUCCESS
        }
        Err(failure) => {
            eprintln!("{}: {failure}", config.host());
            std::process::ExitCode::FAILURE
        }
    }
}
