# music-instrument-context (delta)

## MODIFIED Requirements

### Requirement: The instrument choice is offered once, when drums first become visible

The app SHALL offer the instrument choice once. When drums are visible at first launch, the
first run offers it. Otherwise it SHALL be offered on the next presence on the home after drums
become visible, never over the player. It SHALL be worded as a choice, not as an unlock, SHALL
state that it can be changed later, and SHALL NOT block.

#### Scenario: Chosen at first launch
- **WHEN** the user picks an instrument in the first run
- **THEN** the instrument context takes that value and the home never offers the choice

#### Scenario: Offered on first visibility, whenever that is
- **WHEN** drums were not visible at first launch and become visible
- **THEN** the choice is offered on the next presence on the home

#### Scenario: A mid-play visibility flip defers the offer
- **WHEN** drums become visible while the user is in the player
- **THEN** nothing interrupts the session, and the choice is offered on the next arrival at the home

#### Scenario: Offered only once
- **WHEN** the user has already been offered the choice
- **THEN** it is not offered again, on any later launch

#### Scenario: First run skipped
- **WHEN** the user skips the first run without choosing
- **THEN** the context stays on keyboard, and the home does not ask again

#### Scenario: Never offered when drums are not visible
- **WHEN** the drum feature is not visible to this installation
- **THEN** the choice is never offered
