## ADDED Requirements

### Requirement: Partition Beams Follow The Voice Across Staves

The Partition painter SHALL join each beamed group of a voice within a bar with one beam that ends at the group's last note, even when the group starts on one staff and ends on the other. When the upper notes stem down and the lower notes stem up, with room between them, the beam SHALL run between the staves. The number of a tuplet under such a beam SHALL be drawn once, next to the beam.

#### Scenario: Group ending on the other staff
- **WHEN** a beamed triplet has two notes on staff 2 and its last note on staff 1
- **THEN** one beam joins the three notes, the last note carries no flag, and one tuplet number is drawn

#### Scenario: Two voices on one staff
- **WHEN** two voices on the same staff have overlapping beamed groups
- **THEN** each voice's notes are joined by their own beam

#### Scenario: Part of the group is on the hidden hand
- **WHEN** only one hand is shown and a group has notes on both staves
- **THEN** the beam joins only the shown notes of that group, and never reaches a note of another group

### Requirement: The Primary Beam Delimits A Group

The Partition and Staff painters SHALL open and close a beamed group on its primary beam only. A secondary beam that ends earlier SHALL NOT end the group.

#### Scenario: Two sixteenths and an eighth
- **WHEN** a sixteenth, a sixteenth and an eighth share one primary beam, and the secondary beam ends on the second note
- **THEN** one beam joins the three notes, and the eighth carries no flag
