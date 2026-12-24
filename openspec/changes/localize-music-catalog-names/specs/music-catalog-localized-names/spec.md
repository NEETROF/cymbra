## ADDED Requirements

### Requirement: Catalogue names exist per supported language

A catalogue score SHALL be able to carry a title and a composer name for each supported app language
(English, French, Spanish, Italian), in addition to its original title and composer. Each SHALL be
optional, and adding, changing or removing one MUST NOT alter the originals.

#### Scenario: A score carries several titles

- **WHEN** "Für Elise" has the French title "La Lettre à Élise" and the Spanish title "Para Elisa"
- **THEN** both are returned with the score, together with the original title

#### Scenario: Unsupported language refused

- **WHEN** a name is submitted for a language the app does not support
- **THEN** it is rejected and nothing is stored

### Requirement: Names are shown in the player's language with an English fallback

The app SHALL show a catalogue score's title in the app's language, else in English, else the
original title. The composer SHALL follow the same order, independently of the title. The rule SHALL
apply wherever the app shows a catalogue score.

#### Scenario: Name available in the app's language

- **WHEN** the app is in French and the score has a French title
- **THEN** the French title is shown

#### Scenario: Only English is available

- **WHEN** the app is in Italian and the score has an English title but no Italian one
- **THEN** the English title is shown

#### Scenario: No translation at all

- **WHEN** a score has neither a title in the app's language nor an English one
- **THEN** its original title is shown

#### Scenario: Title and composer fall back separately

- **WHEN** a score has a French composer name but no French title
- **THEN** the composer is shown in French and the title follows its own fallback

#### Scenario: A score without any title

- **WHEN** a score has no title in any form
- **THEN** an "untitled" label written in the app's language is shown

### Requirement: Displayed names follow a language change

When the player changes the app's language, catalogue names already on screen SHALL change to the new
language without a restart or a new search. Favourites available offline SHALL follow it too.

#### Scenario: Language changed with results on screen

- **WHEN** the player switches from English to French while results are loaded
- **THEN** the titles and composers change to French without reloading the results

#### Scenario: Offline favourites

- **WHEN** the player changes the language without a connection
- **THEN** the favourites kept on the device are shown in the new language

### Requirement: Installed apps keep working

The original title and composer SHALL keep being returned in their present form, so an app version
that does not know translated names behaves as before.

#### Scenario: An older app lists the catalogue

- **WHEN** an app released before this change receives a translated score
- **THEN** it shows the original title and composer

### Requirement: A reviewed list of names can be imported

An operator SHALL be able to import a reviewed list of names into existing catalogue scores,
identified by their source and source item. The import SHALL default to a dry run, fill missing
languages only, and be safe to repeat. It MUST NOT change a score's moderation status or create a
score.

#### Scenario: Dry run by default

- **WHEN** the import runs without the option that applies it
- **THEN** it reports what would be filled, skipped and unmatched, and stores nothing

#### Scenario: An existing name is kept

- **WHEN** the list has a French title for a score that already has one
- **THEN** the stored title is kept and the row is reported as skipped

#### Scenario: Unknown score

- **WHEN** a listed score is not in the catalogue
- **THEN** it is reported as unmatched and the other rows are still processed

#### Scenario: A pending score stays pending

- **WHEN** names are imported for a score awaiting review
- **THEN** the score is still awaiting review and still invisible to players
