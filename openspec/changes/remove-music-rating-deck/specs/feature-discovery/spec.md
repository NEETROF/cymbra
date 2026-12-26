# Spec Delta

## MODIFIED Requirements

### Requirement: Progressive first-use coaching

The app SHALL introduce a feature with a one-time, dismissible hint at its first relevant use, through
one shared mechanism, rather than with a large tour at the start. The seen state SHALL be kept, and a
hint SHALL NOT block the action. The hints for the points and for the age check of the public profile
SHALL use this mechanism.

#### Scenario: A feature's hint appears at first use

- **WHEN** the user reaches a feature for the first time
- **THEN** a dismissible coaching hint introduces it, without blocking the action

#### Scenario: A hint is shown only once

- **WHEN** the user has already seen and dismissed a feature's hint
- **THEN** it is not shown again on later uses

#### Scenario: Hints do not block

- **WHEN** a coaching hint is visible
- **THEN** the user can still perform the underlying action and dismiss the hint
