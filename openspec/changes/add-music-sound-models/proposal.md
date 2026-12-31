# Proposal

## Why

Nineteen sounds went online, and in the app they all look alike: the default picture, under an
English name. The app already draws a picture and holds a translated name for each kind of
sound, but the server does not say which kind a catalogue sound is.

## What Changes

- **The server says what a sound is**: an optional model on each catalogue sound, sent with the
  listing. The sounds already online receive theirs.
- **Ten more kinds of sounds**, each with a picture drawn by the app and a name in four
  languages: honky-tonk piano, clavinet, soft electric piano, eighties piano, drawbar,
  percussive and rock organs, brush kit, power kit and synthesizer kit. The chapel organ is
  now named church organ.
- **The back office chooses it**: a list in the window that adds or edits a sound.

## Capabilities

### New Capabilities
- `music-sound-models`: which models exist, who gives one to a sound, and how it reaches the app.

### Modified Capabilities

None. How a sound is pictured and titled is in `music-sound-pictures`, still in
`restyle-music-app`; this change completes its task 4.1b.

## Impact

- `music.soundfonts` gains a nullable column (migration 0045). `SoundFont`, `AdminSoundFont`
  and `UpdateSoundFontRequest` gain a field: installed apps and an older back office keep
  working, and neither erases a model.
- The back office goes online after the server.

## Drawings

`Refonte-sons-modeles` and `Refonte-batterie-sons-modeles`, in three formats and both themes.
