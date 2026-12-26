# Spec Delta

## REMOVED Requirements

### Requirement: End-Of-Song Summary Modal

**Reason**: the summary becomes a page that names the passage to practise, which this requirement
forbade, and it no longer shows the best combo.
**Migration**: replaced by the requirements below. The session-result record is unchanged and still
holds the best combo.

## ADDED Requirements

### Requirement: End-of-piece summary
When a scored run reaches the end of the piece, the app SHALL show a summary with the overall
percentage, the number of notes by verdict, the timing with its average tendency, the correct notes
and the sustain when it is measured. It SHALL NOT show the best combo. It SHALL stay until the player
chooses an action, and its actions SHALL stay reachable on a phone in landscape.

#### Scenario: End of a scored run
- **WHEN** a scored run reaches the end of the piece
- **THEN** the summary shows the percentage, the notes by verdict, the timing, the correct notes and the sustain

#### Scenario: Unscored run
- **WHEN** a practised passage or a cancelled run reaches its end
- **THEN** no summary is shown

#### Scenario: Leaving the summary
- **WHEN** the player taps beside the content or makes a back gesture
- **THEN** the summary stays, and only its close button leaves the player

#### Scenario: Wait Mode used for part of the run
- **WHEN** Wait Mode was on for only some of the notes
- **THEN** the summary shows both the timing score and the reaction score, each with its name

### Requirement: The summary proposes the passage to practise
The summary SHALL propose the two consecutive measures with the most notes to redo: missed, early,
late or wrong. On a tie, the earlier pair SHALL be chosen. The player SHALL be able to choose another
measure with mistakes instead. The action SHALL open the player on that passage, with the hand or kit parts of the run.
When no pair has three notes to redo, the app SHALL propose no passage and SHALL put replaying the piece first.

#### Scenario: A difficult passage
- **WHEN** a run has five notes to redo in measure 12, five in measure 13 and four in measure 21
- **THEN** the summary proposes measures 12 and 13, and lets the player choose measure 21

#### Scenario: Two mistakes in the whole piece
- **WHEN** a run has two notes to redo
- **THEN** no passage is proposed and the main action replays the piece

#### Scenario: One hand
- **WHEN** a run with the left hand only ends and the player practises the proposed passage
- **THEN** the passage opens with the left hand only

#### Scenario: A piece of one measure
- **WHEN** a one-measure piece has three notes to redo
- **THEN** the passage proposed is that measure

### Requirement: Mistakes are reviewed one at a time
From the summary, the player SHALL be able to review the notes to redo in the order of the piece, one at
a time, with previous and next. Each SHALL say in words what was expected and what was played, with its
measure, beat and hand or kit piece, on the measures around it. The player SHALL be able to hear their
own playing or the score, and to practise the passage. In Wait Mode the review SHALL list the notes
found late, since none can be missed.

#### Scenario: A wrong note
- **WHEN** the player played E where D was written
- **THEN** the review says "Mi à la place de ré", with the measure, the beat and the hand

#### Scenario: Several mistakes on one chord
- **WHEN** two notes of one chord were missed
- **THEN** they are one step of the review, which names both

#### Scenario: Hearing the score
- **WHEN** the player chooses the score and starts listening
- **THEN** the written notes are heard instead of the notes played
