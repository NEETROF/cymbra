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

//! The app's own bundled scores, embedded from where they live (design D6) so both
//! shells draw byte-identical input and no copy is committed.

macro_rules! score {
    ($path:literal) => {
        include_bytes!(concat!(
            env!("CARGO_MANIFEST_DIR"),
            "/../../music/assets/scores/",
            $path
        ))
    };
}

/// The spike's deliverable: one part, grand staff, 16 measures.
pub const ODE_TO_JOY: &[u8] = score!("beginner/ode_to_joy.musicxml");

/// Stress observation: 32 measures, beamed throughout.
pub const MINUET_IN_G: &[u8] = score!("intermediate/minuet_in_g.musicxml");

/// Stress observation: a dense, long piece.
pub const ARABESQUE: &[u8] = score!("intermediate/arabesque-l-66-no-1-in-e-major.musicxml");

/// A drum score, to prove percussion is refused rather than mis-drawn.
pub const ROCK_BASIQUE: &[u8] = score!("beginner/rock_basique.musicxml");

/// The rest of the app's bundled library, for the shell that recreates its
/// library screen.
pub const TWINKLE: &[u8] = score!("beginner/twinkle.musicxml");
pub const PRELUDE_E_MINOR: &[u8] = score!("advanced/prelude_e_minor.musicxml");
pub const PREMIERS_PAS: &[u8] = score!("beginner/premiers_pas_batterie.musicxml");
pub const GROOVE_OUVERT: &[u8] = score!("intermediate/groove_ouvert.musicxml");
pub const AUTOUR_DES_FUTS: &[u8] = score!("advanced/autour_des_futs.musicxml");
