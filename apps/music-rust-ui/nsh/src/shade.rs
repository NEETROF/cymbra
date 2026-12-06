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

//! The cascade drawn by a shader view: a trial of nsh's other way to the
//! graphics processor, the one its Android backend has (`CYMBRA_SHADER`).
//!
//! A shader view is one function the graphics processor runs for every pixel
//! of the view's box, with a few numbers the app sets. So the whole picture is
//! that one function: it is handed the parts of the cascade
//! ([`crate::stage::Part`]: the notes, the glows of the lit keys, the rings)
//! as a list of numbers, and works out, for its pixel, what each part lays
//! there — a note's halo, the hairline around it, its bar and its bright
//! edge — in the order a canvas lays them down ([`crate::stage::Part::marks`]).
//!
//! What nsh allows shapes it: the numbers fit in 4096 bytes, so the list holds
//! [`ROOM`] parts and the picture leaves out what comes after; and a part far
//! from the pixel is passed over at once, since every pixel goes through the
//! list.

use nsh_core::shader::{Shader, UniformValue};

use crate::stage::{GLOW_DEPTH, GLOW_HALO, NOTE_HALO, Part};

/// How many parts the shader's list holds: two vectors each, after one that
/// says how many there are, in the 4096 bytes a shader's numbers may take.
pub(crate) const ROOM: usize = 126;

/// The picture, for one pixel. Points throughout; `nsh.scale` is the pixels in
/// one, for the single pixel of soft edge every shape gets.
const SOURCE: &str = r"
struct Uniforms {
    // The ground the notes fall over, and the line they fall to.
    ground: vec4f,
    rule: vec4f,
    // `parts[0].x` parts follow, two vectors each: where it is, then its
    // colour and, in `a`, what it is (0 a note, 1 a glow, 2 a ring, 3 a ring
    // with its disc). `parts[0].y` is how many times smaller than the picture
    // the view is, when it is shown enlarged.
    parts: array<vec4f, 253>,
}

// The error function, to a thousandth (Abramowitz and Stegun, 7.1.27).
fn erf(x: f32) -> f32 {
    let a = abs(x);
    var t = 1.0 + (0.278393 + (0.230389 + 0.078108 * (a * a)) * a) * a;
    t = t * t;
    return sign(x) * (1.0 - 1.0 / (t * t));
}

// What a blur `sigma` soft leaves of a rectangle, at `at` from its centre:
// the blur of its width times the blur of its height. Its corners, far
// smaller than the blur, are left square.
fn blurred(at: vec2f, semi: vec2f, sigma: f32) -> f32 {
    let k = 0.70710678 / sigma;
    let wide = erf((at.x + semi.x) * k) - erf((at.x - semi.x) * k);
    let high = erf((at.y + semi.y) * k) - erf((at.y - semi.y) * k);
    return 0.25 * wide * high;
}

// How far `at` is outside a box rounded by `corners` (top left, top right,
// bottom right, bottom left); negative inside.
fn outside(at: vec2f, semi: vec2f, corners: vec4f) -> f32 {
    let above = select(corners.x, corners.y, at.x > 0.0);
    let below = select(corners.w, corners.z, at.x > 0.0);
    let radius = select(above, below, at.y > 0.0);
    let q = abs(at) - semi + vec2f(radius);
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2f(0.0))) - radius;
}

// How much of a pixel a shape covers, `away` outside its edge.
fn covered(away: f32) -> f32 {
    return clamp(0.5 - away * nsh.scale / uniforms.parts[0].y, 0.0, 1.0);
}

fn shade(uv: vec2f) -> vec4f {
    let whole = nsh.size * uniforms.parts[0].y;
    let at = uv * whole;
    var colour = uniforms.ground.rgb;
    let on_rule = covered(abs(at.y - (whole.y - 1.0)) - 0.5);
    colour = mix(colour, uniforms.rule.rgb, uniforms.rule.a * on_rule);
    let listed = i32(uniforms.parts[0].x);
    for (var i = 0; i < listed; i++) {
        let place = uniforms.parts[1 + 2 * i];
        let ink = uniforms.parts[2 + 2 * i];
        if (ink.a < 0.5) {
            // A note: `place` is its bar's left, top, width and length.
            let semi = place.zw * 0.5;
            let off = at - (place.xy + semi);
            if (abs(off.x) > semi.x + NOTE_REACH || abs(off.y) > semi.y + NOTE_REACH) {
                continue;
            }
            colour = mix(colour, ink.rgb, 0.55 * blurred(off, semi, NOTE_HALO));
            let away = outside(off, semi, vec4f(min(4.0, min(semi.x, semi.y))));
            // A hairline of ground around the bar, then the bar, lighter at
            // its top.
            colour = mix(colour, uniforms.ground.rgb, covered(abs(away - 0.75) - 0.75));
            let down = clamp((off.y + semi.y) / max(place.w, 0.0001), 0.0, 1.0);
            colour = mix(colour, ink.rgb, mix(0.85, 1.0, down) * covered(away));
            // The edge that strikes the key, brighter.
            let cap = vec2f(semi.x, min(4.0, place.w * 0.3) * 0.5);
            let turn = min(4.0, min(cap.x, cap.y));
            let at_cap = off - vec2f(0.0, semi.y - cap.y);
            let struck = covered(outside(at_cap, cap, vec4f(0.0, 0.0, turn, turn)));
            colour = mix(colour, mix(ink.rgb, vec3f(1.0), 0.45), struck);
        } else if (ink.a < 1.5) {
            // A lit key's glow: `place` is its left, top, width and depth.
            let semi = place.zw * 0.5;
            let off = at - (place.xy + semi);
            if (abs(off.x) > semi.x + GLOW_REACH || abs(off.y) > semi.y + GLOW_REACH) {
                continue;
            }
            colour = mix(colour, ink.rgb, blurred(off, semi, GLOW_HALO));
        } else {
            // A ring: `place` is its centre, its radius and what is left of it.
            let out = length(at - place.xy);
            if (out > place.z + 2.0) {
                continue;
            }
            colour = mix(colour, ink.rgb, place.w * covered(abs(out - place.z) - 1.0));
            if (ink.a > 2.5) {
                colour = mix(colour, ink.rgb, place.w * 0.35 * covered(out - place.z * 0.5));
            }
        }
    }
    return vec4f(colour, 1.0);
}
";

/// The program, with the halos' sizes written in: `None` where this build has
/// no shader compiler, or refuses the source (said once, in the log).
pub(crate) fn program() -> Option<Shader> {
    // Beyond three sigmas a blur has left nothing to see.
    let source = format!(
        "const NOTE_HALO: f32 = {NOTE_HALO:.1};\nconst NOTE_REACH: f32 = {:.1};\n\
         const GLOW_HALO: f32 = {GLOW_HALO:.1};\nconst GLOW_REACH: f32 = {:.1};\n{SOURCE}",
        NOTE_HALO * 3.0 + 2.0,
        GLOW_HALO * 3.0 + 2.0,
    );
    match Shader::compile(&source) {
        Ok(program) => Some(program),
        Err(error) => {
            log::warn!("the cascade's shader: {error}");
            None
        }
    }
}

/// A colour as a shader takes one: red, green and blue from 0 to 1, as sRGB.
pub(crate) fn rgb(hex: u32) -> [f32; 3] {
    [16, 8, 0].map(|shift| ((hex >> shift) & 0xff) as f32 / 255.0)
}

/// A part as the shader reads it: where it is, then its colour and what it is.
fn numbers(part: Part) -> [[f32; 4]; 2] {
    match part {
        Part::Note {
            x,
            top,
            w,
            length,
            colour,
        } => {
            let [r, g, b] = rgb(colour);
            [[x, top, w, length], [r, g, b, 0.0]]
        }
        Part::Glow { x, y, w, colour } => {
            let [r, g, b] = rgb(colour);
            [[x, y, w, GLOW_DEPTH], [r, g, b, 1.0]]
        }
        Part::Ring {
            x,
            y,
            radius,
            colour,
            fade,
            filled,
        } => {
            let [r, g, b] = rgb(colour);
            [
                [x, y, radius, 1.0 - fade],
                [r, g, b, if filled { 3.0 } else { 2.0 }],
            ]
        }
    }
}

/// The shader's `parts`: how many and at what `zoom` (1: the view is the
/// picture's size), then each one's numbers. What does not fit ([`ROOM`]) is
/// left out — the last of the list, which are the rings and the glows, then
/// the notes furthest up.
pub(crate) fn listed(parts: &[Part], zoom: f32) -> UniformValue {
    let vector = |numbers: [f32; 4]| UniformValue::List(numbers.map(UniformValue::Number).into());
    let kept = &parts[..parts.len().min(ROOM)];
    let mut list = Vec::with_capacity(1 + 2 * kept.len());
    list.push(vector([kept.len() as f32, zoom, 0.0, 0.0]));
    for part in kept {
        list.extend(numbers(*part).map(vector));
    }
    UniformValue::List(list)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn note(x: f32) -> Part {
        Part::Note {
            x,
            top: 10.0,
            w: 12.0,
            length: 40.0,
            colour: 0x3366cc,
        }
    }

    fn vectors(value: &UniformValue) -> Vec<Vec<f32>> {
        let UniformValue::List(list) = value else {
            panic!("a list of vectors, not {value:?}");
        };
        list.iter()
            .map(|vector| match vector {
                UniformValue::List(numbers) => numbers
                    .iter()
                    .map(|number| match number {
                        UniformValue::Number(n) => *n,
                        other => panic!("a number, not {other:?}"),
                    })
                    .collect(),
                other => panic!("a vector, not {other:?}"),
            })
            .collect()
    }

    #[test]
    fn the_list_says_how_many_parts_follow_and_gives_each_two_vectors() {
        let ring = Part::Ring {
            x: 5.0,
            y: 6.0,
            radius: 7.0,
            colour: 0xff0000,
            fade: 0.25,
            filled: true,
        };
        let glow = Part::Glow {
            x: 1.0,
            y: 2.0,
            w: 3.0,
            colour: 0x00ff00,
        };
        let list = vectors(&listed(&[note(100.0), glow, ring], 2.0));
        assert_eq!(list.len(), 7);
        assert_eq!(list[0], [3.0, 2.0, 0.0, 0.0]);
        assert_eq!(list[1], [100.0, 10.0, 12.0, 40.0]);
        assert_eq!(list[2], [0.2, 0.4, 0.8, 0.0]);
        assert_eq!(list[3], [1.0, 2.0, 3.0, GLOW_DEPTH]);
        assert_eq!(list[4], [0.0, 1.0, 0.0, 1.0]);
        assert_eq!(list[5], [5.0, 6.0, 7.0, 0.75]);
        assert_eq!(list[6], [1.0, 0.0, 0.0, 3.0]);
    }

    #[test]
    fn what_does_not_fit_is_left_out() {
        let parts: Vec<Part> = (0..ROOM + 9).map(|at| note(at as f32)).collect();
        let list = vectors(&listed(&parts, 1.0));
        assert_eq!(list.len(), 1 + 2 * ROOM);
        assert_eq!(list[0][0], ROOM as f32);
    }

    #[test]
    fn the_shader_fits_what_nsh_allows_and_compiles() {
        // Where this build has a compiler (the platform's `shader` feature):
        // the desktop ones all do.
        let Some(program) = program() else {
            if cfg!(any(target_os = "macos", target_os = "linux")) {
                panic!("a desktop build compiles the cascade's shader");
            }
            return;
        };
        assert!(program.uniform_size() <= nsh_core::shader::MAX_UNIFORM_BYTES);
        assert!(!program.animated());
    }
}
