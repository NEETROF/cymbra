# Spec Delta

## ADDED Requirements

### Requirement: A passage may start on a tied note

A note held over the first bar line of a selective run SHALL be a note to play from there, for the rest of its
length: nothing before the passage was struck.

#### Scenario: Tied notes on the first beat
- **WHEN** the range starts on a bar whose first notes are tied to the bar before
- **THEN** those notes are awaited, heard and shown as notes to play, until the end of their tie

#### Scenario: Tie inside the passage
- **WHEN** a note is tied over a later bar line of the range
- **THEN** it stays held, and is not awaited again

### Requirement: A lap of a passage waits for its first note

With Wait Mode off, a passage the player just played SHALL come back to its start and wait for its first note,
with no countdown. When nothing was struck during the lap, or when the first note was struck just before the
end, the next lap SHALL begin at once, with no countdown either.

#### Scenario: Played
- **WHEN** a passage reaches its end and the player struck a note during the lap
- **THEN** the playhead rests on the first note of the passage, which starts the next lap

#### Scenario: Listened to
- **WHEN** a passage reaches its end and nothing was struck during the lap
- **THEN** it starts again at once

## MODIFIED Requirements

### Requirement: In-game transport measure rewind
Holding down the control that goes back to the start SHALL move the playhead to the start of the measure
containing it when the playhead is meaningfully past that start, and otherwise to the start of the
previous measure, so repeated presses stack one measure at a time. The rewind SHALL be clamped at the
run's **effective start** (the active range's first measure on a selective run, else the top of the
piece). Each rewind SHALL silence held voices, reset Wait-Mode gate state, and discard any in-flight
scored run; a run that was rewound SHALL NOT produce a score, summary, or upload. The playing/paused state
SHALL be preserved across a rewind. Holding SHALL do nothing when the piece has no measure table.

#### Scenario: Tap mid-measure returns to the top of that measure
- **WHEN** the playhead is meaningfully inside measure `m` and the user holds the control
- **THEN** the playhead moves to the start of measure `m` and playback state is unchanged

#### Scenario: Taps stack back one measure at a time
- **WHEN** the playhead sits at the start of measure `m` and the user holds the control
- **THEN** the playhead moves to the start of measure `m − 1`

#### Scenario: Rewind clamps at the effective start
- **WHEN** the playhead is at the run's effective start and the user holds the control
- **THEN** the playhead stays at the effective start

#### Scenario: A rewound run is never scored
- **WHEN** a scored full run is in flight and the user holds the control
- **THEN** the in-flight scored run is discarded and playback continues unscored

#### Scenario: Wait-Mode gate state resets on rewind
- **WHEN** Wait Mode is blocked on an onset and the user holds the control
- **THEN** held-note and gate latches are cleared and the cascade resumes from the rewound position

#### Scenario: A tap still goes back to the start
- **WHEN** the user taps the control
- **THEN** the piece goes back to its start, waiting for the first note

#### Scenario: Disabled without a measure table
- **WHEN** the piece has no measure table and the user holds the control
- **THEN** nothing happens

### Requirement: Dedicated in-game measure-selection mode

The player SHALL offer a full-screen choice of the passage to practise: the
engraved score scrolling **vertically**, with **no keyboard displayed**, under a
title of its own and over a line saying what will be played (the measures, the
number of notes and the hands), with the speed. Entering it SHALL pause playback
and SHALL otherwise leave the play session untouched. It SHALL be available in every
render mode. A first tap SHALL draft a passage of that one measure and a second tap
SHALL extend it (order-normalized); tapping again SHALL begin a new draft. Each end
of the draft SHALL carry a handle that can be dragged to another measure, never past
the other end. Neither the draft nor the speed SHALL affect the play session until
confirmed. The choice SHALL be unavailable when the piece has no engraved notation
or no measure table. When the run is already selective, the draft SHALL pre-fill
from the active range; otherwise it SHALL pre-fill from the score's saved practice
settings when present.

#### Scenario: Long-press opens the selection mode paused
- **WHEN** the user touches or slides along the measures of the piece, or opens the choice of a
  passage from the player, while a piece with notation is loaded
- **THEN** playback pauses and a full-screen vertical score view opens with a title
  and no keyboard, the session otherwise unchanged

#### Scenario: Two taps draft a highlighted range
- **WHEN** the user taps a first measure then a second measure
- **THEN** the draft spans those measures (normalized so start ≤ end), is
  highlighted on the score and named under it, and the play session is not yet
  affected

#### Scenario: One measure is enough
- **WHEN** the user taps one measure
- **THEN** that measure alone is a passage that can be confirmed

#### Scenario: Dragging a handle
- **WHEN** the user drags the handle at the end of the draft to an earlier measure,
  past its start
- **THEN** the draft ends on its first measure, and its start does not move

#### Scenario: Re-tapping restarts the draft
- **WHEN** a complete draft exists and the user taps another measure
- **THEN** a new draft begins from the tapped measure

#### Scenario: Confirm applies the range as a selective run
- **WHEN** a draft exists and the user confirms
- **THEN** the screen closes and the draft becomes the active measure range at the
  chosen speed, with all existing selective-run semantics (unscored practice,
  playhead at the range start, per-score persistence)

#### Scenario: Cancel leaves the session untouched
- **WHEN** the user navigates back
- **THEN** the screen closes and the play session is exactly as on entry (still
  paused, same playhead, same range, same speed)

#### Scenario: Whole-piece action clears the range
- **WHEN** the user chooses the whole-piece action
- **THEN** the screen closes, the active range clears back to a full run, and the
  playhead returns to the piece's effective start

#### Scenario: Saved settings pre-fill the draft
- **WHEN** the run is a full run, the score has per-score saved practice settings,
  and the user opens the choice of a passage
- **THEN** the draft pre-fills from the saved range (clamped to the current measure
  count), and nothing applies until confirmed

#### Scenario: Unavailable without notation or measure table
- **WHEN** the loaded piece has no engraved notation or no measure table
- **THEN** the choice of a passage does not open
