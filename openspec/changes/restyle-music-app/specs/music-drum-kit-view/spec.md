# Spec Delta

## MODIFIED Requirements

### Requirement: Foot bars are drawn beneath the note layer

The foot bars SHALL be painted **before** — therefore beneath — the hand notes, and
SHALL be thinner than a note, at the full strength of the foot colour.

Painted above, a full-width bar covers the hand note precisely on a coincidence,
hiding the very information the bar exists to convey. Order and thickness SHALL
hold together; a clear edge around each note SHALL keep it apart from the bar it
stands on.

This defect is only observable on coincidences, so a score in which the foot and
the hands never align does not reveal it; the tests SHALL therefore exercise a
coinciding onset explicitly.

#### Scenario: The hand note stays visible on a coincidence

- **WHEN** a kick and a hand stroke share an onset
- **THEN** the note is drawn over the bar and remains fully legible

#### Scenario: The bar stays visible away from the notes

- **WHEN** a kick falls where no lane has a note
- **THEN** the bar is clearly legible across the full width

### Requirement: Every drawn piece carries its name, on itself

Each drawn piece SHALL carry the localized name of its kit piece, in the four
languages of the app; a generic piece SHALL carry its General MIDI name. A drum SHALL
carry its name on its shell and a cymbal under its disc, never on a baseline shared
by the row. A name wider than its piece SHALL go on two lines, then get smaller,
rather than run into its neighbour's.

#### Scenario: Names sit on the pieces they name

- **WHEN** the kit is drawn for a score using a hi-hat and a snare
- **THEN** each piece carries its localized name on or directly under its own shape,
  and neither name overruns the other's column

### Requirement: The grid is the score's own metre

Both play surfaces SHALL draw their reference lines from the score's **measure
table and beat length**, never from round millisecond intervals. A grid on
arbitrary spacing lands on no real tempo, so a correctly-placed note reads as
displaced against it — the surface then teaches an error the score does not
contain.

A bar line and a beat line SHALL be distinguishable: the bar line is thicker,
brighter and reaches past the columns. Each bar line
SHALL carry its **written** measure number, so an unrolled repeat numbers its bars
the way the paper does.

The strokes and the kick bars SHALL stand **on** their line, never over it: a
downbeat almost always carries a kick, and a reference line hidden under a note is
not a reference.

#### Scenario: The grid falls on the beats

- **WHEN** a score at any tempo is played on either surface
- **THEN** the reference lines fall on that score's bars and beats, and a
  correctly-placed note sits on the line it belongs to

#### Scenario: A downbeat carrying a kick still shows its bar line

- **WHEN** a measure begins on a kick
- **THEN** the bar line is visible under the kick's bar, and both remain legible

#### Scenario: Bars are numbered as written

- **WHEN** a repeated passage is played a second time
- **THEN** its bar lines carry the same numbers they carried the first time

## ADDED Requirements

### Requirement: Hands and foot have one colour each on the drum surfaces

The cascade and the stage SHALL draw every stroke of the hands in the hand colour
and every stroke of the foot in the foot colour, whatever the piece: the column
says which piece to strike. A stroke on a cymbal SHALL also be told from a stroke on
a drum by its shape, a rounded mark crossed by an X. A legend SHALL name both
colours, except for a large kit on a phone, where the kit takes the whole width.

#### Scenario: Two pieces, one colour

- **WHEN** a hi-hat stroke and a snare stroke are shown
- **THEN** both have the hand colour, and the hi-hat one carries an X

#### Scenario: The colours are explained

- **WHEN** the cascade of a three-piece groove is shown
- **THEN** a legend names the hands and the foot

### Requirement: The kit is drawn as an instrument

The kit SHALL be drawn with its drums and cymbals, the pieces to strike now being
lit. Up to four pieces besides the bass drum SHALL be drawn large around it; with
more, each piece SHALL stand under its own column. A run waiting for a stroke SHALL
make the expected pieces breathe.

#### Scenario: A large kit keeps its columns

- **WHEN** a score uses seven pieces besides the bass drum
- **THEN** every piece stands under the column its strokes fall down, and none
  covers another

#### Scenario: The expected piece is lit

- **WHEN** the snare is to be struck now
- **THEN** the snare of the drawn kit is lit in the hand colour

### Requirement: The kit fits a narrow view

In a view under 900 points wide, other than on a phone, the kit SHALL be smaller and spread over the
width, so that no piece hides the name of another. The score SHALL then be in the bar alone, and a bar
line SHALL carry the number of its measure without the word. The legend SHALL stay clear of the
columns, and no stroke SHALL run through its words.

#### Scenario: Upright small tablet

- **WHEN** a groove for hi-hat, snare, crash and bass drum is played on a tablet 744 points wide and
  1133 high, in the cascade, on the stage or in the staff
- **THEN** the names of the four pieces are whole and the share of right strokes is in the bar, not over
  the kit
