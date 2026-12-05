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

//! The bytes a MIDI keyboard sends, reduced to what the game needs: a key went
//! down, a key went up. Pure, so it is tested with no instrument and no CoreMIDI.

/// A key of the keyboard changing state. `pitch` is the MIDI note number (60 = C4).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum KeyEvent {
    Down { pitch: u8, velocity: u8 },
    Up { pitch: u8 },
}

/// A MIDI 1.0 byte-stream reader. It keeps the state the wire format needs between
/// two deliveries: the running status, and a message split across them.
#[derive(Debug, Default, Clone)]
pub struct Parser {
    /// The status the next data bytes belong to, if a channel message is open.
    status: Option<u8>,
    /// The first data byte of a two-byte message, waiting for the second.
    first: Option<u8>,
    in_sysex: bool,
}

impl Parser {
    pub fn new() -> Self {
        Self::default()
    }

    /// Read `bytes`, calling `on_key` for every key event in them, in order.
    /// Everything else — pedals, pitch bend, clock, active sensing, SysEx — is
    /// read past.
    pub fn feed(&mut self, bytes: &[u8], mut on_key: impl FnMut(KeyEvent)) {
        for &byte in bytes {
            match byte {
                // Real-time bytes may fall anywhere, even inside another message,
                // and change nothing about it.
                0xF8..=0xFF => {}
                0xF0 => {
                    self.in_sysex = true;
                    self.status = None;
                    self.first = None;
                }
                // End of SysEx and the other system common messages: they cancel
                // the running status.
                0xF1..=0xF7 => {
                    self.in_sysex = false;
                    self.status = None;
                    self.first = None;
                }
                0x80..=0xEF => {
                    self.in_sysex = false;
                    self.status = Some(byte);
                    self.first = None;
                }
                data => {
                    if self.in_sysex {
                        continue;
                    }
                    let Some(status) = self.status else {
                        continue;
                    };
                    // Program change and channel pressure carry one data byte.
                    if matches!(status & 0xF0, 0xC0 | 0xD0) {
                        continue;
                    }
                    let Some(first) = self.first.take() else {
                        self.first = Some(data);
                        continue;
                    };
                    match status & 0xF0 {
                        // A note-on at velocity 0 is how many keyboards say
                        // "released" (it keeps the running status going).
                        0x90 if data > 0 => on_key(KeyEvent::Down {
                            pitch: first,
                            velocity: data,
                        }),
                        0x80 | 0x90 => on_key(KeyEvent::Up { pitch: first }),
                        _ => {}
                    }
                }
            }
        }
    }

    /// Every key event in `bytes`, for a reader with no state to carry over.
    pub fn keys(bytes: &[u8]) -> Vec<KeyEvent> {
        let mut keys = Vec::new();
        Self::new().feed(bytes, |key| keys.push(key));
        keys
    }
}

/// The name of a MIDI note number, in scientific pitch notation with sharps:
/// 60 is `C4`, 61 is `C♯4`.
pub fn note_name(pitch: u8) -> String {
    const NAMES: [&str; 12] = [
        "C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B",
    ];
    let octave = i32::from(pitch / 12) - 1;
    format!("{}{octave}", NAMES[usize::from(pitch % 12)])
}

#[cfg(test)]
mod tests {
    use super::KeyEvent::{Down, Up};
    use super::*;

    #[test]
    fn a_note_on_and_a_note_off_are_a_key_down_and_a_key_up() {
        assert_eq!(
            Parser::keys(&[0x90, 60, 100, 0x80, 60, 64]),
            [
                Down {
                    pitch: 60,
                    velocity: 100
                },
                Up { pitch: 60 }
            ]
        );
    }

    #[test]
    fn any_channel_counts() {
        assert_eq!(
            Parser::keys(&[0x93, 64, 1, 0x8F, 64, 0]),
            [
                Down {
                    pitch: 64,
                    velocity: 1
                },
                Up { pitch: 64 }
            ]
        );
    }

    #[test]
    fn a_note_on_at_velocity_zero_is_a_key_up() {
        assert_eq!(Parser::keys(&[0x90, 60, 0]), [Up { pitch: 60 }]);
    }

    /// One status byte, then pairs of data bytes: what a keyboard sends for a chord.
    #[test]
    fn running_status_carries_over_the_following_pairs() {
        assert_eq!(
            Parser::keys(&[0x90, 48, 90, 55, 80, 64, 0]),
            [
                Down {
                    pitch: 48,
                    velocity: 90
                },
                Down {
                    pitch: 55,
                    velocity: 80
                },
                Up { pitch: 64 }
            ]
        );
    }

    #[test]
    fn a_message_split_across_two_deliveries_is_read_whole() {
        let mut parser = Parser::new();
        let mut keys = Vec::new();
        parser.feed(&[0x90, 60], |key| keys.push(key));
        assert!(keys.is_empty());
        parser.feed(&[100, 62, 90], |key| keys.push(key));
        assert_eq!(
            keys,
            [
                Down {
                    pitch: 60,
                    velocity: 100
                },
                Down {
                    pitch: 62,
                    velocity: 90
                }
            ]
        );
    }

    /// Active sensing (0xFE) and clock (0xF8) arrive between — and inside — the
    /// messages of a real instrument.
    #[test]
    fn real_time_bytes_are_read_past_even_inside_a_message() {
        assert_eq!(
            Parser::keys(&[0xFE, 0x90, 0xF8, 60, 0xFE, 100, 0xFE]),
            [Down {
                pitch: 60,
                velocity: 100
            }]
        );
    }

    #[test]
    fn pedals_bends_programs_and_sysex_are_not_keys() {
        let bytes = [
            0xB0, 64, 127, // sustain pedal down
            0xE0, 0, 64, // pitch bend
            0xC0, 5, // program change
            0xD0, 40, // channel pressure
            0xA0, 60, 50, // key pressure
            0xF0, 0x7E, 60, 100, 0xF7, // SysEx whose payload looks like a note
            60, 100, // data with no status: nothing
            0x90, 61, 70,
        ];
        assert_eq!(
            Parser::keys(&bytes),
            [Down {
                pitch: 61,
                velocity: 70
            }]
        );
    }

    #[test]
    fn note_names() {
        assert_eq!(note_name(60), "C4");
        assert_eq!(note_name(61), "C♯4");
        assert_eq!(note_name(48), "C3");
        assert_eq!(note_name(21), "A0");
        assert_eq!(note_name(108), "C8");
        assert_eq!(note_name(0), "C-1");
    }
}
