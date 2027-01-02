# Spec Delta

## ADDED Requirements

### Requirement: Kit filters on catalog search
The search SHALL accept a minimum and a maximum number of kit pieces, and the presence of an open
hi-hat. They SHALL combine with every other filter. A score whose facet is unknown SHALL NOT match
an active filter. The app SHALL offer them for the drums only.

#### Scenario: A small kit
- **WHEN** a drummer filters by three pieces at most
- **THEN** only scores using one, two or three pieces are returned

#### Scenario: A full kit
- **WHEN** a drummer chooses the full kit
- **THEN** only scores using more than five pieces are returned

#### Scenario: Open hi-hat
- **WHEN** a drummer filters by open hi-hat
- **THEN** only scores containing an open hi-hat stroke are returned

### Requirement: Each filter opens its own choices
On a tablet and a computer, touching a filter of the catalogue SHALL open its choices just under it.
Choosing one SHALL filter at once and close the menu, and the filter SHALL then offer to remove it.
One more button SHALL open all the filters together. On a phone and on a small tablet held upright,
a single button SHALL open them all.

#### Scenario: A level in two touches
- **WHEN** the player touches "Level", then "Beginner", on a tablet
- **THEN** the beginner scores are shown and the menu is closed

#### Scenario: Remove a filter
- **WHEN** a level is set and the player touches its filter
- **THEN** the level is removed and every level is shown again

#### Scenario: A filter without its own button
- **WHEN** the player wants to filter by composer on a tablet
- **THEN** the button at the end of the row opens the panel where the composer is typed
