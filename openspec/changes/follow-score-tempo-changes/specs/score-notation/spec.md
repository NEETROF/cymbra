## MODIFIED Requirements

### Requirement: Partition Playhead Cursor

In Partition mode the painter SHALL draw a playhead cursor — a vertical line spanning the system's staves
— at the current playback position. Within the measure it SHALL use the mapping of the notes: on a note
column at that column's onset, and between two columns in proportion to the musical position reached, not
to the share of time elapsed. It SHALL move as the playhead advances and freeze when Wait Mode freezes
the playhead.

#### Scenario: Cursor placed at the playback position
- **WHEN** Partition mode is shown and the playhead is partway through a measure
- **THEN** a vertical cursor is drawn on that measure at the matching position between its note columns, spanning the system's staves

#### Scenario: Cursor on a note of a dense measure
- **WHEN** the playhead reaches the onset of a note that was moved to make room for its accidental
- **THEN** the cursor is drawn on that note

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
