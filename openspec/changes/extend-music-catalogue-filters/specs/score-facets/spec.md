# Spec Delta

## ADDED Requirements

### Requirement: Kit facets of a drum score
For a score whose instrument is `percussion`, the system SHALL derive the number of distinct kit
pieces it uses and whether it contains an open hi-hat stroke. The hi-hat SHALL count once whether
closed, open or played by foot, and the snare once with its side stick. When a note's sound cannot
be resolved, both facets SHALL be unknown. For any other instrument they SHALL be unknown.

#### Scenario: Basic groove
- **WHEN** a drum score uses the kick, the snare, the closed hi-hat and the foot hi-hat
- **THEN** it has three kit pieces and no open hi-hat

#### Scenario: Two cymbals
- **WHEN** a drum score uses the kick, the snare, the open hi-hat, a crash and a ride
- **THEN** it has five kit pieces and an open hi-hat

#### Scenario: A sound that cannot be read
- **WHEN** one note of a drum score has no resolvable sound
- **THEN** both facets are unknown
