# music-ui-components

## Purpose

Each visual element of the Cymbra Music app is built once, so that a screen cannot drift from the
others or from the approved drawing.

## ADDED Requirements

### Requirement: The theme comes before a new component

When a standard Flutter widget can reach the approved drawing through the app theme, the app SHALL
use that widget and style it in the theme. A screen SHALL NOT restyle it locally, and a component
SHALL NOT be created only to wrap it.

#### Scenario: The theme is enough
- **WHEN** a drawn button, switch or field can be obtained by theming the Flutter widget
- **THEN** the style lives in the theme and screens use the Flutter widget as it is

### Requirement: An element used more than once is a shared component

A visual element that the theme alone cannot produce, and that is used more than once in the app,
SHALL be a shared component. The second use SHALL trigger its extraction, including the first use.
Uses that differ only by content, size or state SHALL count as the same element.

#### Scenario: Second use
- **WHEN** a change needs an element that already exists inside another screen
- **THEN** it is extracted as a shared component and both places use it

#### Scenario: Single use
- **WHEN** an element is used in one place only
- **THEN** it may stay in its screen

### Requirement: An automated check asks for the component

An automated check SHALL run locally and in CI. It SHALL fail on styling written directly in a
screen where the theme or a shared component applies, and on a visual structure repeated outside
the shared components. Its message SHALL name the places and say what to do: theme it, reuse the
named component, or create one.

#### Scenario: Repeated structure
- **WHEN** a pull request adds a visual structure that already exists elsewhere in the app
- **THEN** the check fails, names both places and asks for a shared component

#### Scenario: Direct styling in a screen
- **WHEN** a screen sets its own colour, text style or shape
- **THEN** the check fails and points to the theme or to the matching component

#### Scenario: Justified exception
- **WHEN** an element looks alike but must stay separate
- **THEN** an exception can be written next to it with its reason, and an exception without a
  reason fails the check

### Requirement: Shared components are listed and match the design

Every shared component SHALL be listed in one catalogue showing its states in both themes, and
SHALL carry the name of its approved drawing.

#### Scenario: Looking for a component
- **WHEN** someone needs an element for a new screen
- **THEN** the catalogue shows whether it exists, with its states in both themes

### Requirement: The title of a piece takes two lines at most

The title of a piece SHALL be shown whole on one line where it holds, and on two lines at most
elsewhere, ending in dots beyond. This applies to the home, the catalogue and its panel, "Mes
scores", the swap window and the bar of the playing screen. The size of a card SHALL stay the same:
its staff leaves the room. In the bar, the measure SHALL stay under the title and nothing else moves.

#### Scenario: Short title
- **WHEN** a title holds on one line
- **THEN** nothing changes around it

#### Scenario: Long title
- **WHEN** a title needs more than one line
- **THEN** it takes two lines, and ends in dots only if it is longer still

#### Scenario: Opening mark at the end of a line
- **WHEN** the first line would end with an opening quotation mark or "n°"
- **THEN** it goes to the next line with the word it belongs to
