# Spec Delta

## ADDED Requirements

### Requirement: The number of measures is returned with the catalogue
Catalogue lists SHALL return the stored number of measures of a score, counted as written, without
repeats. When it is unknown the field SHALL be absent, and the app SHALL show no length.

#### Scenario: A short drum piece
- **WHEN** the player selects a drum piece of eight measures
- **THEN** its detail shows "8 mesures"

#### Scenario: Unknown length
- **WHEN** a score has no stored number of measures
- **THEN** its detail shows no length, and no zero
