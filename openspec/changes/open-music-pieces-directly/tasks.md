# Tasks

## 1. Opening

- [ ] 1.1 Persist "set up" per instrument, seeded from an existing settings record for the piano; unit tests for the four opening cases
- [ ] 1.2 Show the settings on entry only when the instrument is not set up; validate and close both mark it
- [ ] 1.3 Replace the tests that expect the modal on every opening

## 2. Start

- [ ] 2.1 Arm the piece at its effective start; the first expected press starts and is judged, for keyboard, drums, microphone and on-screen input
- [ ] 2.2 Limit the countdown to the play control and loop laps with Wait Mode off
- [ ] 2.3 Tests: wrong key while armed, first chord, leading rests, restart, one hand only
- [ ] 2.4 Unplugged notice, cleared on connection

## 3. Settings panel

- [ ] 3.1 List every setting of today's modal and assign each to a tab before moving anything
- [ ] 3.2 Three tabs as titles, for piano and drums, phone / tablet / desktop
- [ ] 3.2a Choice of the input, as drawn (piano drawing 124, drawing 218 and the keyboard, kit and audio output windows)
- [ ] 3.3 Copy in the four app languages

## 4. Verification

- [ ] 4.1 Format, analyze, custom_lint, tests with coverage at or above 80 %
- [ ] 4.2 On a device: MIDI keyboard, drum kit and microphone each start a piece on the first note
