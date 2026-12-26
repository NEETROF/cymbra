## ADDED Requirements

### Requirement: A font records the picture model shown in the app

A catalogue font SHALL carry an optional picture model, chosen in the back office from the
models of the font's instrument family and returned by the catalogue listing. The home piano
and own kit models SHALL NOT be offered, because they stand for sounds the player added. The
server SHALL refuse a model that is unknown or belongs to the other instrument family. Existing
fonts SHALL keep working with no model.

#### Scenario: Choosing a model

- **WHEN** an admin picks the jazz model for a drum font and saves
- **THEN** the catalogue listing returns that model for the font

#### Scenario: Model of the other instrument

- **WHEN** an update sets the organ model on a drum font
- **THEN** the server refuses it and the font keeps its previous model

#### Scenario: Existing font

- **WHEN** a font was added before models existed
- **THEN** it stays listed with no model, and the back office shows that none is chosen
