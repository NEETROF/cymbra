# Spec Delta

## ADDED Requirements

### Requirement: A points movement names its piece
A movement earned by playing, practising or rating a piece SHALL carry the current title of that piece
when the player may see it, and the score reached when the points were earned by playing. When the
piece cannot be named, the movement SHALL be returned without a title and the app SHALL show a plain
wording instead.

#### Scenario: A played piece
- **WHEN** a player earns points with a run at 94 % on "Ode à la joie"
- **THEN** the history shows the title, 94 % and the points

#### Scenario: A deleted score
- **WHEN** the player has deleted the score that earned the points
- **THEN** the movement stays in the history with a plain wording

#### Scenario: Drums hidden
- **WHEN** a movement concerns a drum piece and the player cannot see drums
- **THEN** the title is not returned
