## ADDED Requirements

### Requirement: The setup modal shows the main tempo

The tempo shown with the score's information in the setup modal SHALL be the score's main tempo (see
`music-score-tempo`), and SHALL be omitted when the score carries no usable tempo.

#### Scenario: A piece with a slow introduction
- **WHEN** the modal is shown for a score with a short introduction at 40 and the rest at 160
- **THEN** the tempo shown is 160
