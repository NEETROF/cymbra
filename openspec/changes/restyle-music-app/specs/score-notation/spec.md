# Spec Delta

## MODIFIED Requirements

### Requirement: Partition Auto-Scroll Per Line

While playing, and while paused until the user scrolls, the Partition view SHALL
show a page of whole lines (systems) that never move. A line that has been played
SHALL be replaced, in its place, by the line that follows the last one shown, so
the reader always sees what comes next. The replacement happens **once per staff
line**, never per measure. A line shown ahead of its turn SHALL be tinted, and the
first of them SHALL be labelled as the continuation. After the last line of the
piece nothing replaces a played line. When paused, scrolling SHALL give the whole
score, one line under the other; playing again SHALL return to the page.

#### Scenario: View follows the cursor per line
- **WHEN** the playhead moves to a measure on a new system
- **THEN** the line just played is replaced in its place by the line after the
  last one shown, and the other lines do not move

#### Scenario: Next line visible below the current line
- **WHEN** the playhead is on a system that is not the last and the viewport is
  tall enough for more than one system
- **THEN** the following system is visible on the page, at full size: below the
  current one, or at the top of the page, tinted and labelled as the continuation

#### Scenario: No scroll within a line
- **WHEN** the cursor crosses measures within the same system
- **THEN** no line moves or changes

#### Scenario: No scroll when it all fits
- **WHEN** every system fits within the viewport
- **THEN** no line moves or changes

#### Scenario: The score can be read while paused
- **WHEN** the piece is paused and the user scrolls the score
- **THEN** the whole score scrolls under the finger, and playing again returns to
  the page holding the playhead

### Requirement: Played-System Dimming

In Partition mode every line on the page SHALL render at full opacity: a played
line leaves its place to a line to come instead of being dimmed.

#### Scenario: Fully played lines are dimmed
- **WHEN** the playhead is on system N during playback
- **THEN** the systems before N that are still on the page (the last page of the
  piece) render at full opacity, like the systems from N on

#### Scenario: No dimming without a playhead
- **WHEN** no playback position exists (score stopped or untimed)
- **THEN** every system renders at full opacity

### Requirement: Partition Note Highlighting

In Partition mode every note sounding under the playhead SHALL be emphasised for as
long as it lasts, including the notes tied to it and when other notes start
meanwhile: bright pink while its key is not held, "correct" (green) while it is.
Any other note SHALL keep the colour of its hand (hand-colour-coding capability).

#### Scenario: Current note emphasised as correct when held
- **WHEN** a note's time window contains the playhead and its key is held
- **THEN** that note head is drawn in the correct (green) colour

#### Scenario: Current note emphasised when not held
- **WHEN** a note's time window contains the playhead and its key is not held
- **THEN** that note head is bright pink

#### Scenario: A long note while others start
- **WHEN** a left-hand note lasts four beats and the right hand plays meanwhile
- **THEN** it stays bright pink, or green while held, until its end

#### Scenario: Other notes are not emphasised
- **WHEN** a note is not at the playhead
- **THEN** it is drawn in its normal (per-hand) colour

## ADDED Requirements

### Requirement: Notation Sheet Theme

The player SHALL offer a notation theme setting with two values, paper (default)
and dark, applied to both notation views (Partition and Portée) whatever the theme
of the app. The paper SHALL render the engraving dark on light, with the hand,
correct and accent colours that keep at least a 4.5:1 contrast against it. The
setting SHALL apply immediately and SHALL NOT affect the cascade or the rest of the
screen.

#### Scenario: Paper by default
- **WHEN** the user has never touched the notation theme
- **THEN** both notation views render dark on light, on a paper sheet, in the light
  theme and in the dark theme of the app

#### Scenario: The dark sheet
- **WHEN** the user selects the dark notation
- **THEN** both notation views render light on a dark sheet

#### Scenario: Paper for everyone at the update
- **WHEN** the preferences stored by an earlier version hold the dark notation
- **THEN** both notation views are on paper, and the other settings are kept

#### Scenario: A choice made after the update is kept
- **WHEN** the user selects the dark notation, then restarts the app
- **THEN** both notation views are still dark

#### Scenario: The rest of the screen is unaffected
- **WHEN** the notation theme changes
- **THEN** the top bar and the keyboard keep the theme of the app

### Requirement: A piece being opened

Opening a piece SHALL show at once an empty sheet with its name, saying that the score
is on its way, then the player. The player SHALL be able to go back during the wait.
A piece that needs the network and was never opened on the device SHALL say so on the
same screen, with a way to try again and a way back. Any other failure SHALL bring the
user back with its message.

#### Scenario: Waiting for the score
- **WHEN** a piece is opened and its score is not there yet
- **THEN** the empty sheet is shown, and going back gives the opening up without a message

#### Scenario: Offline, never opened here
- **WHEN** a piece that is not on the device is opened without a connection
- **THEN** the screen says that a connection is needed the first time, and can try again

### Requirement: Drum notation of the player

The Staff and the Partition of a drum score SHALL name the pieces of the kit beside
the first staff, at the height of their notes and in the colour of the limb that
strikes them, and SHALL count the beats under the staff ("1 & 2 &"), the current one
in the accent colour: along the whole scrolling staff, and under the measure being
played on the Partition. The Partition SHALL show two measures a line, unless one of
them needs a whole line.

#### Scenario: Names beside the staff

- **WHEN** a groove with a crash, a hi-hat, a snare and a kick is shown on the staff
- **THEN** the four names stand at the left of the staff, at the height of their
  notes, the kick in the foot colour

#### Scenario: Beats counted under the notes

- **WHEN** the second beat of a measure in 4/4 is being played
- **THEN** the "2" under it is in the accent colour

### Requirement: Engraving of the drum part

When the file writes no beam, short notes SHALL be joined by half measure (eighths in
4/4) or by beat, each limb on its own, and what one limb strikes together SHALL share
a stem. The rests of the foot SHALL be left out while the hands play. An open hi-hat
SHALL be marked by a circle above its stem. A stroke to play now SHALL keep its
colour: the band of the playhead shows it.

#### Scenario: Eighths joined

- **WHEN** a drum file with eighth notes and no beam is opened
- **THEN** the eighths of each half measure are drawn under one beam

#### Scenario: Written beams are kept

- **WHEN** a drum file writes its own beams
- **THEN** they are drawn as written

### Requirement: Measure numbers and tuplet numbers

Both notation views SHALL number the measures, at each barline on the scrolling
staff and at the head of each line on the page. The scrolling staff of a drum score
SHALL leave them to the bar of measures above it, which is numbered. Both views SHALL
write the number of a tuplet beside its beam, over as many notes and rests as fill it.

#### Scenario: Triplets on the scrolling staff
- **WHEN** a group of three notes is played in the time of two
- **THEN** a 3 is written beside its beam, clear of it

#### Scenario: A rest in a triplet
- **WHEN** a triplet starts with a rest, or holds a quarter and an eighth
- **THEN** its number is over its own notes, and the next tuplet starts after it

### Requirement: The notes played now have their own colour

On the staff and on the full page, the heads of the notes played now SHALL be bright pink, for both hands,
for as long as they last, tied notes included, and nothing SHALL be drawn round them. Each SHALL be green
while its key is held.

#### Scenario: A close chord
- **WHEN** the notes to play now are a chord of neighbouring lines and spaces
- **THEN** its heads are bright pink and no line surrounds or crosses them

#### Scenario: One note of the chord is held
- **WHEN** the player holds the highest key of the chord
- **THEN** that head is green and the notes left to play stay bright pink

### Requirement: The scrolling staff stays readable at speed

The scrolling staff of the player SHALL limit how far it moves between two images of a screen that shows
sixty a second. A piece too fast for that limit SHALL show more music at once with a smaller staff, never
smaller than the one of the full page, and the smaller staff SHALL stand in the middle of its sheet.

#### Scenario: A slow piece
- **WHEN** the notes of a piece are far enough apart in time
- **THEN** its staff keeps its full size

#### Scenario: A fast piece on a tablet
- **WHEN** a piece in quick sixteenths is opened on the scrolling staff
- **THEN** its staff is smaller, centred, and moves more slowly

### Requirement: Every beam, flag and rest shows its written value

Every view that writes notes SHALL draw as many beams or flags as the value of a note asks for, from the
eighth to the 128th, with a short beam for a value alone in its group. A rest SHALL carry the sign of its
own value, with its dots.

#### Scenario: Thirty-second notes
- **WHEN** a group of thirty-second notes is drawn
- **THEN** it carries three beams

#### Scenario: A dotted short rest
- **WHEN** a dotted thirty-second rest is drawn on the staff, the full page or an excerpt
- **THEN** it has the sign of a thirty-second rest followed by its dot

### Requirement: A silent measure shows a centred whole rest

A rest that fills its measure SHALL be a whole rest hanging from the fourth line, in any time signature,
and SHALL stand in the middle of its measure.

#### Scenario: Three beats of silence
- **WHEN** one hand is silent for a whole measure in 3/4
- **THEN** its staff shows a whole rest in the middle of the measure

### Requirement: Rests the score hides are not drawn

A rest marked as not printed in the MusicXML file SHALL NOT be drawn, pressed or avoided by other signs,
in any view. It SHALL still take its time in the measure.

#### Scenario: Hidden rest of a second voice
- **WHEN** the file hides the rest of a second voice
- **THEN** no rest is drawn for that voice, and the notes keep their times

## REMOVED Requirements

### Requirement: Notation Paper Theme

**Reason**: the redesign shows the notation on paper by default, in both themes.
**Migration**: replaced by "Notation Sheet Theme"; everyone starts again on paper once.
