## MODIFIED Requirements

### Requirement: The grid is the score's own metre

Both play surfaces SHALL draw their reference lines from the score's **measure
table and beat times**, never from round millisecond intervals. A grid on
arbitrary spacing lands on no real tempo, so a correctly-placed note reads as
displaced against it — the surface then teaches an error the score does not
contain.

A bar line and a beat line SHALL be distinguishable by **length first** — the bar
line spanning the surface, the beat a shorter stroke inside it — and only then by
brightness, which is the hierarchy an engraved staff already uses. Each bar line
SHALL carry its **written** measure number, so an unrolled repeat numbers its bars
the way the paper does.

The metre SHALL be drawn **after** the full-width kick bars: a downbeat almost
always carries a kick, and a reference line hidden under a note is not a
reference.

#### Scenario: The grid falls on the beats

- **WHEN** a score at any tempo is played on either surface
- **THEN** the reference lines fall on that score's bars and beats, and a
  correctly-placed note sits on the line it belongs to

#### Scenario: A downbeat carrying a kick still shows its bar line

- **WHEN** a measure begins on a kick
- **THEN** the bar line is visible across the kick's bar, and both remain legible

#### Scenario: Bars are numbered as written

- **WHEN** a repeated passage is played a second time
- **THEN** its bar lines carry the same numbers they carried the first time

#### Scenario: The grid follows a tempo change

- **WHEN** the tempo changes inside a bar
- **THEN** the beat lines after the change use the new spacing, and notes on those beats
  still sit on them
