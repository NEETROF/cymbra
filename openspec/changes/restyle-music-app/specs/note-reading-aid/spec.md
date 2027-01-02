## ADDED Requirements

### Requirement: Falling notes show their names in time to be read

When the note names are on, the name of a falling note SHALL stay readable above the hit line until the
note ends, whether or not Wait Mode blocks. On a phone, only the notes being played and the ones that come
next SHALL show their names; on a tablet and a computer every falling note SHALL.

#### Scenario: A long note on a phone
- **WHEN** a note goes under the hit line and is still held
- **THEN** its name stays just above the line until the note ends

#### Scenario: Names switched off
- **WHEN** the note names are off
- **THEN** no falling note shows a name

### Requirement: A name never changes its falling note

A name SHALL stay inside its falling note, with a margin on both sides. The width of the note SHALL stay
that of its key, black or white. When a name does not fit on one line, its accidental SHALL be written
under the letter. On a phone whose black keys are too narrow for that, their names SHALL be read upwards,
along the note. A note too small for its name SHALL stay bare.

#### Scenario: A black key on a phone
- **WHEN** the next note is a C sharp and the whole keyboard is on screen
- **THEN** its name is read upwards inside the note, which is as wide as the black key

### Requirement: The note names are on or off

The player SHALL offer exactly two levels of reading aid: **off** and **note name**, which is the default:
a player who does not know the notes will not look for it in the settings. A stored level that no longer
exists SHALL be read as *note name*. The level SHALL be a play setting, not a choice made for each score.

#### Scenario: The note is named by default

- **WHEN** a player who has never changed the setting opens a score and Wait Mode
  blocks at an onset
- **THEN** the awaited note is named

#### Scenario: Turning the aid off is honoured

- **WHEN** the player sets the level to *off*
- **THEN** nothing is displayed at any point, and that choice survives a restart
  rather than reverting to the default

#### Scenario: The former rhythm level becomes the note name

- **WHEN** a player who had chosen *note name and rhythm* opens the updated app
- **THEN** the level is *note name*, and the settings offer only *off* and *note name*

### Requirement: Each awaited note has its name on its key

Each note of an awaited onset SHALL be named on the key it belongs to, however
many there are — because each name lives on its own key there is no shared line
to overflow and no need to truncate a chord.

#### Scenario: Every note of a chord is named

- **WHEN** the awaited onset requires three pitches
- **THEN** each of the three keys carries its own name

#### Scenario: A large chord is not truncated

- **WHEN** the awaited onset requires more pitches than would fit on a single
  shared line
- **THEN** every awaited key is still named, none is dropped for lack of room

## MODIFIED Requirements

### Requirement: The Aid Costs The Score No Layout Space

The aid SHALL take no layout space from the score at any level. Note names SHALL
be drawn on the awaited keys of the on-screen keyboard — the surface the player
is already looking at, and the very key the finger is going to — rather than in a
panel of their own. Enabling the aid, and the gate blocking or releasing, SHALL leave the score render area and the
keyboard at exactly the size and position they have with the aid off.

#### Scenario: Enabling the aid takes nothing from the score

- **WHEN** the reading aid is switched from *off* to *note name*
- **THEN** the score render area and the keyboard keep the size and position they
  had with the aid off

#### Scenario: Render area does not shift when the aid appears

- **WHEN** the aid is enabled and the gate blocks, then resumes
- **THEN** the score render area keeps the same size and position throughout

## REMOVED Requirements

### Requirement: Rhythmic Figure Is Named And Quantified

**Reason**: the figure appeared only while the app waited, and never when the two hands held different
lengths. The height of the falling notes and the lessons already show durations.

**Migration**: a player who had chosen *note name and rhythm* gets *note name*.

### Requirement: Opt-In Reading Aid With Three Levels

**Reason**: the rhythm level goes; replaced by "The note names are on or off".

**Migration**: none beyond the one above.

### Requirement: Every Awaited Note Is Named On Its Own Key

**Reason**: it also ruled the rhythmic figure; replaced by "Each awaited note has its name on its key".

**Migration**: none.
