## ADDED Requirements

### Requirement: Staff Mode Clef Follows The Written Bar

The scrolling Staff mode SHALL place the notes of each played bar by the clef that bar is written under, whatever bars were played before it.

#### Scenario: Repeat back to a bar in another clef
- **WHEN** a repeated section starts in bass clef and ends in treble clef
- **THEN** the second pass starts in bass clef again, announced by a small bass clef

#### Scenario: Clef change in a skipped ending
- **WHEN** a clef change is written in a first ending that the second pass skips, and the bars after it stay in that clef
- **THEN** those bars are placed by that clef
