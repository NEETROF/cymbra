## ADDED Requirements

### Requirement: Ornament signs are drawn on their note

The staff and the full page SHALL draw the trill, the mordent, the mordent with a stroke (its lower form) and
the turn above the note that carries them, clear of its stem, beams and measure number. The falling note SHALL
carry the same sign inside it, above its name, and SHALL keep the width of its key.

#### Scenario: A trill on the staff
- **WHEN** a note of the file carries a trill
- **THEN** the staff and the full page show this note once, with the trill sign above it

#### Scenario: A trill in the cascade
- **WHEN** a trilled note falls
- **THEN** it is one note for its whole length, with the sign and its name inside

### Requirement: Notes the score hides are heard, never asked for

A note marked as not printed in the MusicXML file SHALL NOT be drawn in any view, awaited, named, scored,
counted as missed or used to choose a passage to practise. It SHALL still sound when the app plays the piece.

#### Scenario: A trill written out in the file
- **WHEN** the file prints one trilled note and hides the small notes that play it
- **THEN** only the printed note is shown and awaited, and the app still plays the trill

#### Scenario: A hidden copy of a printed note
- **WHEN** a hidden note has the pitch and the time of a printed one
- **THEN** the printed note is shown, awaited and scored once

### Requirement: The second note of an ornament is shown as optional

While a trilled or mordent note is played, the lane of its neighbour note SHALL carry a pale dashed strip of
the same length and its key SHALL be pale, unlike the keys to press. The neighbour SHALL follow the key
signature, the accidentals of the measure and the accidental written with the sign.

#### Scenario: Trill on F sharp in E minor
- **WHEN** a trilled F sharp is awaited in a piece with one sharp
- **THEN** the key of F sharp is lit as a key to press and the key of G is pale

### Requirement: An ornament is never required and never punished

Playing the written note alone SHALL count as right. From the moment an ornamented note can be played until
its end, presses of the notes of its ornament SHALL NOT count as wrong, and alternating them SHALL count as
holding the written note. Starting with the neighbour note SHALL be accepted. These presses SHALL NOT be taken
for a later note of the piece.

#### Scenario: Only the written note
- **WHEN** the player holds the written note without the ornament
- **THEN** the note counts as right, with nothing missed

#### Scenario: The whole trill
- **WHEN** the player alternates the two notes until the end of the written note
- **THEN** no press counts as wrong and the note counts as held

#### Scenario: Another key
- **WHEN** the player presses a key that is neither awaited nor part of the ornament
- **THEN** it counts as wrong, as anywhere else

### Requirement: A grace note is never required and never punished

A grace note SHALL be drawn small and heard when the app plays the piece, but SHALL NOT be awaited, scored or
counted as missed. Its key SHALL be shown pale, like the second note of an ornament. Playing it around the
note it decorates SHALL NOT count as wrong, nor stand for a later note of the piece. A long press on it SHALL
name it, say how to play it and say that it is optional.

#### Scenario: Left out
- **WHEN** the player plays the decorated note without the grace note
- **THEN** the piece goes on and nothing is missed

#### Scenario: Played
- **WHEN** the player plays the grace note just before the decorated note
- **THEN** no press counts as wrong

#### Scenario: Long press
- **WHEN** the player holds a finger on a grace note, on the staff or on the full page
- **THEN** a bubble names it and says that it may be left out

### Requirement: A new ornament is explained once before playing

When a piece opened to be played holds an ornament the player has not been shown, a window SHALL explain each
new sign before the first note: its name, what to play with the real notes of the piece, the keys, and a button
to hear it. It SHALL say that the written note alone counts as right. Each sign SHALL be presented once per
device, once the player has confirmed.

#### Scenario: Two new signs
- **WHEN** the player opens a piece with a trill and a mordent for the first time
- **THEN** one window explains both, and the piece waits until it is closed

#### Scenario: A sign already explained
- **WHEN** the player opens a piece whose ornaments were all explained
- **THEN** no window appears

#### Scenario: More than two new signs
- **WHEN** a piece holds more than two new signs
- **THEN** the window shows them two at a time

### Requirement: The explanation comes back on a long press

A long press on an ornament sign, on the staff or on the full page, SHALL pause the piece and open its
explanation beside it, with the real notes, the keys, a button to hear it and the way to all the signs. The
list of signs SHALL hold the four ornaments among the notes.

#### Scenario: Long press on a trill
- **WHEN** the player holds a finger on the trill sign
- **THEN** the piece pauses and a bubble says which two notes to alternate, and for how long
