# music-design-source

## Purpose

The approved drawing of each Cymbra Music screen, what it decides, and where it is kept.

## ADDED Requirements

### Requirement: A screen change is approved in the design first

Any change to what a Cymbra Music screen shows SHALL first be drawn in the design document and
approved by the product owner, before it is implemented. This covers new screens, new states,
layout, wording, colours and controls, on desktop, tablet and phone. A fix that brings a screen
back to its approved drawing needs no new approval.

#### Scenario: A new control on a screen
- **WHEN** a change adds, moves, renames or removes something visible on a screen
- **THEN** the updated drawing is approved before the change is implemented

#### Scenario: No approved drawing
- **WHEN** a pull request changes a screen and names no approved drawing for it
- **THEN** it is not merged

#### Scenario: Repairing a difference
- **WHEN** a screen no longer matches its approved drawing and a fix restores it
- **THEN** the fix needs no new approval

### Requirement: The app matches the approved drawing

An implemented screen SHALL be identical to its approved drawing: same elements, wording,
order, colours, sizes and spacings, in each format and theme drawn. Real content, the language
and the device's text size and safe areas MAY differ. When a drawing cannot be built as it is,
the drawing SHALL be corrected and approved again; the app SHALL NOT diverge from it silently.

#### Scenario: Comparison before merge
- **WHEN** a pull request changes a screen
- **THEN** it shows the screen next to its approved drawing, in each format it changes

#### Scenario: The drawing cannot be built as it is
- **WHEN** implementation reveals that a drawing is impossible or wrong
- **THEN** the drawing is corrected and approved before the screen is merged

### Requirement: The approved design is kept in the repository

Once approved, the design document SHALL be synchronised into the repository: the source of
each approved drawing, its place in the document, and the approved version. The repository copy
SHALL be the reference for implementation. A drawing not yet approved SHALL NOT be copied as
approved.

#### Scenario: A drawing is approved
- **WHEN** the product owner approves a new or modified drawing
- **THEN** its source is synchronised into the repository before the screen is implemented

#### Scenario: The design document moved on
- **WHEN** the document holds changes that are not approved yet
- **THEN** the repository still holds the last approved version of those drawings

#### Scenario: A drawing is removed
- **WHEN** a screen is approved for removal
- **THEN** its drawing is removed from the repository copy
