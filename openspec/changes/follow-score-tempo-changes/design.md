## Context

Two implementations derive the timeline from a parsed score and must agree: `schedule` in
`crates/musicxml-core/src/playback.rs` (back office, audio previews) and `notationToTimedNotes` in
`apps/music/lib/state/notation_playback.dart` (the app). Both multiply divisions by a single
`ms_per_division` taken from `tempo_of` / `_tempoOf`: the first `<metronome>`, beat unit ignored,
default 90.

Several places rely on that constant without saying so:

| Place | Assumption |
|---|---|
| `metronomeBeatsCrossed`, `beatDurationMsAt` | a bar's beats are equal slices of its duration |
| `measureAt().fraction` → partition cursor | elapsed time in a bar = position in the bar |
| `staff_painter` heads, rests, second beams | a figure can be guessed from `durationMs / quarterMs` |
| `beatMs` → drum highway and cascade grids | one beat length for the piece |
| `scan_directions`, `max_tempo_bpm` | the number on a metronome mark is a quarter-note rate |

What 1,530 reviewed scores contain:

| Fact | Scores |
|---|---|
| more than one distinct tempo | 412 |
| fastest at least 1.5× the slowest | 287 |
| a tempo change after the start of a bar | 311 |
| several tempos and at least one repeat | 102 |
| more than 30 tempo marks (drawn-out ritardandi) | 103 |
| `<sound>` and `<metronome>` disagree by more than 5% on the same direction | 32 |

## Goals / Non-Goals

**Goals:** play the tempos the score gives as numbers, everywhere the timeline is used; keep one rule,
resolved once; let app versions already installed keep playing correctly.

**Non-Goals:**
- Guessing a tempo from words ("Allegro", "rit."). A score with no number keeps the default of 90.
- Engraving metronome marks on the staff (they are not drawn today).
- Showing the chip's number in the beat unit of a compound metre; it stays a quarter-note rate.
- Changing the speed setting, the scoring windows or the practice tempo ramp.

## Decisions

### D1 — The engine resolves a tempo map once, at parse time

`ScoreDocument` gains `tempo_map: Vec<TempoChange>`, each entry
`{ measure_index, position_divisions, quarter_bpm: f64 }` in written order, already normalised to quarter
notes. This follows `play_order`: the rules live in the crate, and the Rust schedule and the Dart mirror
only consume the result.
*Alternative:* let each side interpret directions — that is how the beat unit came to be ignored twice.

### D2 — `<sound tempo>` wins, then `<metronome>` with beat unit and dots

`<sound tempo>` is defined by MusicXML as quarter notes per minute and is what notation software plays.
It is read inside a `<direction>` and directly under `<measure>`. Without it, a `<metronome>` gives
`per-minute × beat-unit length × dots`, reading the first number in texts such as "c. 72". Values ≤ 0 or
above 1,000 are ignored, not clamped: the sample spans 5 to 999, the extremes being short fermata and
ornament effects that are correct as written.

### D3 — At one position, the last tempo in the file wins

Exporters write several marks at the same instant and mean the last one. The rule also lets one file
serve every app version: installed versions play the first `<metronome>`, new ones play the map (see
Migration Plan).

### D3b — An offset moves the tempo, although the standard says otherwise by default

MusicXML makes `<offset>` visual-only unless it carries `sound="yes"`. MuseScore, which wrote every shifted
tempo found in the catalogue (141 published scores, 1,279 marks), puts the true place of a tempo there and
never sets the attribute. Following the letter of the standard played a one-note hold at quarter = 5 over the
whole next bar (Beethoven, op. 77, bar 2: 48 s instead of 7). So a missing attribute counts as "yes"; only an
explicit "no" is visual-only.

### D4 — A tempo belongs to written music, not to the order of play

The tempo of a written position is the last entry at or before it in written order; before the first
entry, that first entry applies. A repeated bar therefore sounds the same on each pass, and a practice
range starting mid-piece starts at the right tempo without simulating what came before.
*Alternative:* carry the tempo through jumps — a ritardando before a repeat sign would slow the whole
second pass whenever the opening has no mark of its own.

### D5 — Time is integrated over the map

Milliseconds are the sum of the segments crossed, so a note held through a change gets its exact length.
Positions are kept in floating point and rounded once, on output, so 30 small steps do not drift. A bar
with no change inside costs what it costs today.

### D6 — Beats and position are published, not re-derived from time

The derivation publishes, per played bar, the time of each beat. The metronome and the drum grids read
that table instead of dividing a duration. The reading aid counts beats from each note's written length
(D7), which needs no beat duration at all. `measureAt` returns the musical fraction of
the bar, which the partition cursor uses. The demo and course paths, which have no score, keep their
steady beat.

### D7 — Figures come from the notation

`TimedNote` and `TimedRest` carry their length in quarter notes. The staff painter uses `note_type`
first and that length second; milliseconds no longer choose a glyph or a beam.

### D8 — One main tempo for labels and search

The main tempo is the one covering the most written music, in quarter notes; ties go to the earliest.
Tempos are grouped after rounding to a whole number. The setup modal, the catalogue facet, the
`bpm` field of the schedule and the crawler's difficulty measure use it. The first mark would label a
fast movement with the pace of its introduction, and the maximum would label it with an ornament effect.

### D9 — No feature flag

The rule is pure and fixed by shared fixtures. A flag would keep both timelines alive in every consumer.

## Risks / Trade-offs

- [The Dart and Rust timelines drift] → the same fixture files, with expected onsets, are asserted on
  both sides.
- [A file carries a wrong tempo further in, silent today] → the reviewed list is replayed before release
  and outliers are listed; the user can still change the speed.
- [Scores on the tempo leaderboard were set at another pace] → they stay valid: the board ranks accuracy
  against the note times, not absolute speed.
- [Difficulty used the fastest mark, now the main tempo] → only newly graded scores are affected; stored
  levels are not recomputed by this change.
- [The chip changes often during a drawn-out ritardando] → it shows whole numbers in a fixed-width slot.
- [Four painters change] → a piece with one tempo must produce the same timeline and goldens as before.

## Migration Plan

1. **Catalogue files first.** The stop-gap put a hidden `<metronome>` at the top of the corrected files.
   Where the file's own marks are right, D3 already makes them win. Where they are not credible (about 80
   files), scale or remove them, leaving the hidden first mark in place. Installed versions see no change.
2. **Server and back office.** Deploy, then run the facet refresh as a dry run, then for real. Regenerate
   the few audio previews that exist.
3. **App release.** Nothing is stored on the device, so rolling back is a release of the previous timeline.

This change adds the new rule as a new capability and does not edit "Derived Playback Timing" or
"Per-Measure Playback Timing": `add-repeat-unrolling`, still open, rewrites both, and whichever archived
last would erase the other.

## Open Questions

- None blocking. A default taken from tempo words, for uploads with no number, could be a later change.
