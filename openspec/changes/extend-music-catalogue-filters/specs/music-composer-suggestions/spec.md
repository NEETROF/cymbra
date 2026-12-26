# Spec Delta

## Purpose

A player finds a composer by typing a few letters, without knowing how the name is written.

## ADDED Requirements

### Requirement: Names are suggested while typing
From two letters, and once typing pauses, the app SHALL suggest at most five composers of the current
instrument's published scores with a word beginning with these letters, ignoring case and accents.
Names with the most scores SHALL come first. An answer to an earlier entry SHALL be ignored.

#### Scenario: Three letters
- **WHEN** a pianist types "sch"
- **THEN** Robert Schumann and Franz Schubert are suggested

#### Scenario: Fast typing
- **WHEN** the player types five letters without a pause
- **THEN** one request is sent, for the five letters

#### Scenario: The other instrument
- **WHEN** a drummer types the name of a composer who only has piano scores
- **THEN** that name is not suggested

### Requirement: One name for several spellings
Spellings that differ only by case, accents, punctuation, dates or text in brackets SHALL give one
suggestion, shown in its most frequent spelling. Choosing it SHALL return the scores of all of them.

#### Scenario: Dates in the name
- **WHEN** scores are signed "Johann Sebastian Bach" and "Johann Sebastian Bach (1685-1750)"
- **THEN** one suggestion is shown, and choosing it returns the scores of both

### Requirement: The field works without a suggestion
The player SHALL be able to filter by the typed text without choosing a name. When no name matches,
the app SHALL say so. When suggestions cannot be loaded, the field SHALL stay usable.

#### Scenario: Typed text only
- **WHEN** the player types "chopin" and confirms without choosing
- **THEN** every score whose composer contains "chopin" is shown

#### Scenario: No match
- **WHEN** no composer matches the typed letters
- **THEN** the app says that no composer has this name
