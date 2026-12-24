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
