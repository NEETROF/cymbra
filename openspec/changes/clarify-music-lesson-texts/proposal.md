# Proposal

## Why

Every lesson of the piano path was read again next to its notes. In sixteen of them a sentence
says something the notes do not show, uses a word that was never explained, or asks for several
things at once. A beginner cannot tell a wrong sentence from a mistake of their own.

## What Changes

- **Texts that match the notes**: "one half note" where there is one, the two sharps of the Hymn
  to Joy where they are (left hand), the notes really covered by unit 3.
- **Rhythms told as taps**: "tap on 1, between 2 and 3" instead of syllables to decode.
- **Everyday words**: length instead of value, notes instead of degrees, "at the start of the
  staff" instead of "at the clef", major chords instead of triads.
- **One name per tune**, the one the app uses: "Ah ! vous dirai-je, maman", "Hymne à la joie".

The exercises, their notes and their answers do not change.

## Capabilities

### New Capabilities
- `music-lesson-texts`: how the texts of a lesson are written.

### Modified Capabilities

None.

## Impact

- `backend/content/courses` in four languages, and the generated `seed_courses.sql`. The lessons
  change for the players when that file is run on the server, a separate and agreed step.
- No screen changes: same blocks, same layout.
