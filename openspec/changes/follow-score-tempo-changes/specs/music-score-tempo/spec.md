## ADDED Requirements

### Requirement: Tempos read from the score

The parser SHALL extract every numeric tempo of a score as a quarter-note rate with its written measure
and position. A `sound` element's `tempo` SHALL be read both inside a `direction` and directly under a
`measure`. A `metronome` mark SHALL be converted using its beat unit and dots, and SHALL be used only when
its direction carries no `sound` tempo. A value that is not a number, not positive, or above 1,000 SHALL be
ignored without failing the parse.

#### Scenario: The beat unit is honoured
- **WHEN** a score is marked half note = 84 with no `sound` tempo
- **THEN** its tempo is 168 quarter notes per minute

#### Scenario: A dotted beat unit is honoured
- **WHEN** a score is marked dotted quarter = 60 with no `sound` tempo
- **THEN** its tempo is 90 quarter notes per minute

#### Scenario: The sound tempo wins over the mark
- **WHEN** one direction carries a metronome mark of quarter = 40 and a `sound` tempo of 120
- **THEN** its tempo is 120

#### Scenario: A tempo written only as sound
- **WHEN** a score carries a `sound` tempo of 132 and no metronome mark
- **THEN** its tempo is 132, not the default

#### Scenario: An unusable value is ignored
- **WHEN** a tempo of 0 follows a tempo of 100
- **THEN** the score parses and stays at 100

### Requirement: An offset moves a tempo

A direction's `offset` SHALL move its tempo by that many divisions, never before the start of its bar,
unless the offset is marked `sound="no"`. What the direction prints SHALL stay where it is written.

#### Scenario: A one-note hold written after the bar
- **WHEN** a direction at the end of a bar carries a tempo of 5 and an offset back to the last note of a run,
  and an earlier-written tempo of 35 sits after that note
- **THEN** only that note is played at 5, and the next bar is played at 35

#### Scenario: An offset that is only visual
- **WHEN** the offset is marked `sound="no"`
- **THEN** the tempo applies where the direction is written

### Requirement: Playback follows the written tempos

The playback timeline SHALL apply each tempo from the position where it is written, including inside a
bar and during a sounding note. When several tempos share a position, the last one in the file SHALL
apply. Music before the first tempo SHALL use that first tempo, and a score with no usable tempo SHALL use
the default of 90. Onsets, durations, measure starts and the end of the piece SHALL all come from this
timeline, and the player's speed setting SHALL scale it as a whole.

#### Scenario: A slow introduction and a fast movement
- **WHEN** a score is marked 40 for its first bar and 160 from the second
- **THEN** a quarter note lasts 1,500 ms in the first bar and 375 ms in the second

#### Scenario: A change inside a bar
- **WHEN** a 4/4 bar starts at 120 and changes to 60 on its third beat
- **THEN** the bar lasts 3,000 ms and the note on the fourth beat starts 2,000 ms after the bar does

#### Scenario: A change during a held note
- **WHEN** a whole note starts at 120 and the tempo becomes 60 halfway through it
- **THEN** the note lasts 3,000 ms

#### Scenario: Two tempos at the same place
- **WHEN** a score opens with a tempo of 80 followed at the same position by a tempo of 120
- **THEN** it plays at 120

#### Scenario: A score with one tempo is unchanged
- **WHEN** a score carries a single quarter-note metronome mark at its start
- **THEN** its timeline is the same as before this change

### Requirement: Tempo is stable across repeats and practice ranges

The tempo at a written position SHALL depend only on what is written at or before it in written order, so
a passage has the same tempo on every pass and when practice starts inside the piece.

#### Scenario: A ritardando before a repeat sign
- **WHEN** a section slows down in its last bar and is then repeated
- **THEN** the second pass starts at the tempo of the first pass, not at the slowed one

#### Scenario: Practice starts mid-piece
- **WHEN** a practice range starts after a tempo change
- **THEN** it plays at the tempo in force at its first bar

### Requirement: Main tempo of a score

The system SHALL derive one main tempo per score: the tempo, rounded to a whole number, that covers the
largest share of the written music, the earliest one winning a tie. It SHALL be unknown when the score
carries no usable tempo.

#### Scenario: The introduction does not name the piece
- **WHEN** a score has 10 bars at 40 and 200 bars at 160
- **THEN** its main tempo is 160

#### Scenario: No tempo in the score
- **WHEN** a score carries no usable tempo
- **THEN** its main tempo is unknown, although playback uses the default

### Requirement: One timeline across app, back office and previews

The app, the back-office player and the server audio previews SHALL give the same onset and duration to
every note of a score, tempo changes and repeats included. Automated tests SHALL check both
implementations of the timeline against the same fixtures.

#### Scenario: Shared fixtures
- **WHEN** a fixture combining a change inside a bar, a repeat and a held note is timed by the app and by
  the shared engine
- **THEN** both match the same expected times

### Requirement: Written figures do not depend on tempo

The scrolling staff SHALL choose note heads, rests and beams from the written value of the note, never
from its duration in milliseconds.

#### Scenario: Eighth notes at two tempos
- **WHEN** a passage of eighth notes continues after the tempo doubles
- **THEN** both halves are drawn with the same heads and beams
