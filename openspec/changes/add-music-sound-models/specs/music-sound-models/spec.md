## ADDED Requirements

### Requirement: The server says what a catalogue sound is

A catalogue sound SHALL carry an optional model, sent to the app with the listing and to the back
office. The app SHALL draw the picture and translate the name itself: the server sends neither.

#### Scenario: Sound with a model

- **WHEN** the sound "Church Organ" has the organ model and the app is in French
- **THEN** its card shows the church organ picture and is titled "Orgue d’église"

#### Scenario: Sound without a model

- **WHEN** no model was chosen for a sound
- **THEN** its card shows the default picture of its instrument, under its own name

#### Scenario: App older than the model

- **WHEN** the installed app does not know the model of a sound
- **THEN** its card shows the default picture under its own name, without an error

### Requirement: Models are a fixed set for each instrument

The server SHALL accept only these models. Keyboards: upright, felt, grand, honky-tonk,
harpsichord, clavinet, electric, soft electric, eighties electric, church organ, drawbar organ,
percussive organ, rock organ. Drums: standard, studio, jazz, brushes, rock, power, electronic,
synthesizer, drum machine.

#### Scenario: Model of the other instrument

- **WHEN** the jazz kit model is asked for a keyboard sound
- **THEN** the server refuses, and nothing about the sound changes

### Requirement: A moderator or an admin chooses the model

The back office SHALL let those who may edit a sound choose its model, among those of its
instrument, or none. It SHALL tell when another listed sound already has the same one, since the
app then titles both with their own names.

#### Scenario: Model already taken

- **WHEN** the grand model is chosen while the listed sound "Grand Piano" has it
- **THEN** the window names "Grand Piano" and says that both sounds will keep their own names

#### Scenario: New sound

- **WHEN** a sound is added with a model and only saving the model fails
- **THEN** the window says that the sound was added without its name and picture

#### Scenario: Back office that does not know the model

- **WHEN** an older back office edits the label of a sound
- **THEN** the model of the sound is unchanged

### Requirement: The keyboard to touch stays readable

The large keyboard of the Sounds screen SHALL keep the colours of the keys of the sound in use.
A vivid body SHALL be darkened, so that the hint written on it is readable.

#### Scenario: Orange clavinet

- **WHEN** the player plays with the clavinet
- **THEN** the large keyboard has dark keys that stand out on a darkened orange body, and the hint
  above them is readable
