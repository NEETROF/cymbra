## MODIFIED Requirements

### Requirement: Partition Playhead Cursor

In Partition mode the painter SHALL draw a vertical playhead cursor on the system and
measure being played, spanning the staves of that system. Its horizontal place in the
measure SHALL be the musical position reached, not the share of time elapsed. The cursor
SHALL move with the playhead and SHALL freeze when Wait Mode freezes it.

#### Scenario: Cursor placed at the playback position
- **WHEN** Partition mode is shown and the playhead is partway through a measure
- **THEN** a vertical cursor is drawn on that measure at the matching horizontal
  fraction, spanning the system's staves

#### Scenario: Cursor advances with playback
- **WHEN** the playhead advances across measures and systems
- **THEN** the cursor moves to the measure/system containing the new position

#### Scenario: Cursor freezes with Wait Mode
- **WHEN** Wait Mode freezes the playhead at an awaited note
- **THEN** the cursor stops at that position until playback advances

#### Scenario: Cursor follows the notes through a tempo change
- **WHEN** the tempo halves on the third beat of a 4/4 measure
- **THEN** the cursor is on the third beat when that beat sounds, halfway through the
  measure's beats although only a third of its duration has elapsed
