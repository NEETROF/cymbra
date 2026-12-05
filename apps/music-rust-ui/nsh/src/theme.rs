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

//! The app's palette (`apps/music/lib/theme/cymbra_theme.dart`): one dark theme.

use nsh_core::prelude::*;

pub(crate) const BACKGROUND: u32 = 0x0B1326;
pub(crate) const SURFACE_LOWEST: u32 = 0x060E20;
pub(crate) const SURFACE_LOW: u32 = 0x131B2E;
pub(crate) const SURFACE_HIGH: u32 = 0x222A3D;
pub(crate) const ON_SURFACE: u32 = 0xDAE2FD;
pub(crate) const ON_SURFACE_VARIANT: u32 = 0xCCC3D8;
pub(crate) const OUTLINE: u32 = 0x958DA1;
pub(crate) const OUTLINE_VARIANT: u32 = 0x4A4455;
pub(crate) const PRIMARY: u32 = 0xD2BBFF;
pub(crate) const PRIMARY_CONTAINER: u32 = 0x7C3AED;
pub(crate) const SECONDARY: u32 = 0x44E2CD;
pub(crate) const TERTIARY: u32 = 0x4EDEA3;
pub(crate) const ERROR: u32 = 0xFFB4AB;
pub(crate) const HAND_RIGHT: u32 = 0x7FB2FF;
pub(crate) const HAND_LEFT: u32 = 0xFFB454;
pub(crate) const WHITE: u32 = 0xFFFFFF;

/// A palette colour, opaque.
pub(crate) fn c(hex: u32) -> Hsla {
    rgb(hex).to_hsla()
}

/// A palette colour at an opacity.
pub(crate) fn ca(hex: u32, opacity: f32) -> Hsla {
    rgb(hex).to_hsla().opacity(opacity)
}

/// `from` moved `t` of the way to `to`, channel by channel, as a palette value.
pub(crate) fn mix(from: u32, to: u32, t: f32) -> u32 {
    let channel = |shift: u32| {
        let (a, b) = (
            ((from >> shift) & 0xFF) as f32,
            ((to >> shift) & 0xFF) as f32,
        );
        (a + (b - a) * t).round() as u32
    };
    (channel(16) << 16) | (channel(8) << 8) | channel(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mixing_moves_each_channel_on_its_own() {
        assert_eq!(mix(0x000000, 0xFFFFFF, 0.0), 0x000000);
        assert_eq!(mix(0x000000, 0xFFFFFF, 1.0), 0xFFFFFF);
        assert_eq!(mix(0x102030, 0x304050, 0.5), 0x203040);
    }
}
