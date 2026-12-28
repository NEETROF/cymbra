# Spec Delta

## MODIFIED Requirements

### Requirement: Playback Progress Bar
The player SHALL show, under its top bar, every written measure of the loaded piece side by side: those
played, the one being played and those to come. For a piano piece the height of a measure SHALL be its
number of notes; for a drum piece the measures SHALL be equal and numbered where there is room. The bar
SHALL be shown in every view mode. It SHALL read the playback position, so it stops when playback is
paused or Wait Mode holds the playhead, and goes back when playback restarts. It SHALL be hidden when the
piece has no table of measures. It SHALL NOT move the playhead: sliding along it opens the passage
chooser on the measures covered, and nothing applies until the player confirms there.

#### Scenario: Bar reflects the playback position
- **WHEN** a piece is being played in its third measure
- **THEN** the first two measures show as played and the third as being played

#### Scenario: Bar advances with playback and freezes on pause
- **WHEN** the playhead advances, then playback is paused
- **THEN** the measure being played follows the playhead and stays where it is while paused

#### Scenario: Hidden without a timed score
- **WHEN** the loaded piece has no table of measures
- **THEN** no bar is shown

#### Scenario: Shown in every render mode
- **WHEN** the user switches between the view modes
- **THEN** the bar stays in the same place

#### Scenario: Repeats are written once
- **WHEN** the piece repeats some measures
- **THEN** each written measure appears once, and is marked again when it is played again

#### Scenario: Sliding proposes a passage
- **WHEN** the user slides a finger from the second to the third measure of the bar
- **THEN** the passage chooser opens on measures 2 and 3, and the playhead has not moved

#### Scenario: Never intercepts input
- **WHEN** the user plays on the on-screen keyboard or touches the play surface
- **THEN** the bar takes none of these touches
