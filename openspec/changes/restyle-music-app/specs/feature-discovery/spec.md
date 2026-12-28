# Spec Delta

## REMOVED Requirements

### Requirement: Guided in-context coaching for the player's controls

**Reason**: the tour shows other controls, in another order, and no longer comes before the first note.
**Migration**: replaced by the requirement below. A player who has already seen the former tour is not
shown the new one, which stays in the help.

### Requirement: Discovery is re-findable via help/tips

**Reason**: the help becomes a list of questions, with a search.
**Migration**: replaced by the requirement below.

## ADDED Requirements

### Requirement: A guided tour shows the play controls
The player SHALL have a tour of five steps: Wait Mode, the passage to practise, the views, the settings,
and the long press on a sign. Each step SHALL point at the real control and use the words of the current
instrument. The tour SHALL be offered once per device, at the second piece opened, before the piece
starts. It SHALL be possible to leave it at any step and to start it again from the help.

#### Scenario: First piece
- **WHEN** a player opens their very first piece
- **THEN** the play settings are shown once and the piece is ready to play, without the tour

#### Scenario: Second piece
- **WHEN** a player who has not seen the tour opens a second piece
- **THEN** the tour starts, and nothing is played or judged while it is shown

#### Scenario: Second piece on another instrument
- **WHEN** the second piece is the first one of its instrument
- **THEN** the play settings of that instrument are shown, and the tour waits for the next piece

#### Scenario: A sign to show
- **WHEN** the last step starts in a view without signs
- **THEN** the staff is shown for that step, and the former view comes back after it

#### Scenario: Leaving the tour
- **WHEN** the player leaves the tour at any step
- **THEN** the piece is ready to play and the tour is not offered again

#### Scenario: Second instrument
- **WHEN** a player who has seen the tour on the piano opens a drum piece
- **THEN** the tour does not start by itself, and the help can start it with the words of the drums

#### Scenario: A lesson
- **WHEN** the second thing the player opens is a lesson
- **THEN** the tour waits for the next piece

### Requirement: The help answers questions
The help SHALL be a list of questions that open in place, one at a time, with a search over questions
and answers, the list of signs and the guided tour. It SHALL be available without an account and
offline. Its answers SHALL describe what the installed version does, for the current instrument.

#### Scenario: Searching
- **WHEN** the player types "score"
- **THEN** the questions whose title or answer contains the word are listed

#### Scenario: Nothing found
- **WHEN** no question matches
- **THEN** the help says so and offers to clear the search

#### Scenario: A part that is not delivered yet
- **WHEN** the installed version has no practice places
- **THEN** the help does not mention them
