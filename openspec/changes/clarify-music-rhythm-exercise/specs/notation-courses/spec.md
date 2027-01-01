## ADDED Requirements

### Requirement: A steady delay is not a mistake

A tapped rhythm SHALL be judged on its regularity: a delay common to the taps, up to about a third of
a beat, is taken off before they are compared with the notes. Taps half a beat away from the notes
SHALL still be refused, and so SHALL uneven taps and missing ones.

#### Scenario: Wireless headphones

- **WHEN** every note is tapped late by about the same, within a third of a beat
- **THEN** the rhythm is passed

#### Scenario: Uneven taps

- **WHEN** the taps are late and early by turns, outside the tolerance of a single tap
- **THEN** the rhythm is not passed

#### Scenario: Clicks instead of off-beats

- **WHEN** the notes fall between the clicks and the player taps on the clicks
- **THEN** the rhythm is not passed

### Requirement: A failed rhythm says why

A rhythm that is not passed SHALL say what to change. When nothing counted, no note SHALL be marked
as missed.

#### Scenario: Tapped only during the count-in

- **WHEN** the player taps during the count-in and not after it
- **THEN** the sentence says to wait for the end of the count-in

#### Scenario: No tap

- **WHEN** the player does not tap at all
- **THEN** the sentence says that no tap was heard

#### Scenario: Enough taps, out of time

- **WHEN** there are at least as many taps as notes and several notes are missed
- **THEN** the sentence says that the taps are not steady enough, and the missed notes are marked

### Requirement: The count-in does not ask for a tap

The bar counted before a rhythm SHALL show all its numbers with the current one lit, and SHALL NOT
look like a button. In a lesson, a sentence says to listen, and to tap right after the 1 when the
rhythm starts with a note.

#### Scenario: Counting four beats

- **WHEN** the third beat of a four-beat count-in sounds
- **THEN** 4, 3, 2 and 1 are shown, and the 2 is lit

#### Scenario: A rhythm that starts with a rest

- **WHEN** the rhythm to tap starts with a rest
- **THEN** the sentence says only to listen to the count-in

### Requirement: The written rhythm can be tapped

A tap on the written rhythm or its numbered beats SHALL count as a tap on the pad, whichever beat is
touched.

#### Scenario: Tapping on the numbers

- **WHEN** the player taps each note in time on the numbered beats
- **THEN** the rhythm is passed
