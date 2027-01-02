# Spec Delta

## ADDED Requirements

### Requirement: The kit filter names the number of parts
The app SHALL name each choice of the kit filter by its number of parts, and SHALL NOT call any of
them a full kit.

#### Scenario: Six parts and more
- **WHEN** a drummer chooses the largest kit
- **THEN** the choice reads "6 and more", and only scores using at least six parts are returned
