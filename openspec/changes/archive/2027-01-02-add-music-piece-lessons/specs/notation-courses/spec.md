# Spec Delta

## ADDED Requirements

### Requirement: A lesson can send the learner to the full player
The lesson player SHALL support a `piece` block, which opens the full score player on a bundled or catalogue piece with the settings the block imposes and a goal, and comes back to the lesson with the result.
Like every interactive block, it SHALL always offer a way to continue.

#### Scenario: A piece block runs in the full player and comes back

- **WHEN** the user reaches a piece block and starts it
- **THEN** the full score player opens on that piece with the imposed settings, and ending the run returns to the lesson with its result shown on the step

#### Scenario: The user goes on without playing

- **WHEN** the user skips a piece block
- **THEN** the next block of the lesson is shown
