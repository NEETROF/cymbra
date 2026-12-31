import type { SoundFontFamily } from "@/lib/audio/family";

// What a catalogue sound is (change: add-music-sound-models). The Music app draws the
// picture and holds the translated name of each key; the server refuses any other
// (`backend/music/src/soundfont_model.rs`). Names shown here: `soundfonts.models.*`.
export const SOUND_MODELS: Record<SoundFontFamily, readonly string[]> = {
  keyboard: [
    "upright",
    "felt",
    "grand",
    "honky_tonk",
    "harpsichord",
    "clavinet",
    "electric",
    "soft_electric",
    "eighties_electric",
    "organ",
    "drawbar_organ",
    "percussive_organ",
    "rock_organ",
  ],
  percussion: ["standard", "studio", "jazz", "brushes", "rock", "power", "electronic", "synthesizer", "drum_machine"],
};
