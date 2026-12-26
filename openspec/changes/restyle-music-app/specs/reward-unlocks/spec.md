# Spec Delta

## ADDED Requirements

### Requirement: The score is seen before a badge or level is announced
At the end of a piece, the app SHALL show the score on the end-of-piece screen before any badge or
level announcement. The announcement SHALL open over that screen about two seconds after the score
appears, never earlier. Several announcements SHALL be shown one at a time. Closing the last one
SHALL return to the same end-of-piece screen, with the score still shown.

#### Scenario: A badge is earned with the piece
- **WHEN** the player finishes a piece and earns a badge
- **THEN** the score is shown with nothing over it for about two seconds
- **AND** the badge announcement then opens over the end-of-piece screen

#### Scenario: A badge and a level are earned together
- **WHEN** the same piece earns a badge and a new level
- **THEN** the score is shown first, then the two announcements one after the other

#### Scenario: Going back to the score
- **WHEN** the player continues from the last announcement
- **THEN** the end-of-piece screen is shown again with the score
