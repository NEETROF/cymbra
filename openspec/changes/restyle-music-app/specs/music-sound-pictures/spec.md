## ADDED Requirements

### Requirement: Each sound is shown with a picture of its kind

The Sounds screen and the unlock window SHALL show each sound with a picture drawn by the app
from a fixed set of models, as in the approved drawings. No picture SHALL be downloaded.

Piano models: upright, felt, grand, harpsichord, electric, organ, and home piano. Drum models:
standard, jazz, rock, studio, electronic, drum machine, and own kit.

The app SHALL NOT guess the model from the name of the sound.

#### Scenario: Catalogue sound with a model

- **WHEN** a catalogue sound carries the harpsichord model
- **THEN** its card and its unlock window show the harpsichord picture

#### Scenario: Offline

- **WHEN** the device is offline
- **THEN** the sounds that remain listed still show their picture

### Requirement: A sound always has a picture

A catalogue sound without a model, with a model unknown to the installed app, or with a model of
the other instrument SHALL show the default picture of its instrument: the upright piano or the
standard kit. A sound the player added SHALL show the home piano or the own kit picture.

#### Scenario: No model chosen

- **WHEN** a drum sound of the catalogue has no model
- **THEN** its card shows the standard kit

#### Scenario: Model added after the app was installed

- **WHEN** the server sends a model the installed app does not know for a piano sound
- **THEN** its card shows the upright piano, without an error

#### Scenario: Sound added by the player

- **WHEN** the player adds a piano sound file of their own
- **THEN** its card shows the home piano

### Requirement: A sound is named by its kind and by its own name
A catalogue sound with a model SHALL be titled with the name of that model in the app's language, with
its own name, author and licence below. A sound without a known model, or two listed sounds of the same
model, SHALL be titled with their own name. A sound the player added SHALL keep the name the player gave.

#### Scenario: French app
- **WHEN** the app is in French and the sound "Upright Piano KW" has the upright model
- **THEN** its card is titled "Piano droit", with "Upright Piano KW" below

#### Scenario: Sound proposed by a member, with a known author
- **WHEN** a sound has an author and was proposed by a member with a public profile
- **THEN** its card names the author and the licence, not the member

#### Scenario: Two grand pianos
- **WHEN** two listed sounds have the grand model
- **THEN** each card is titled with its own name
