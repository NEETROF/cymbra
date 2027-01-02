# Spec Delta

## Purpose

A player keeps at most three pieces in progress per instrument, and moves on when a piece is
good enough.

## ADDED Requirements

### Requirement: Three places per instrument
A player SHALL have at most three pieces in progress for the piano and three for the drums,
counted separately. Playing a piece for the first time SHALL give it a free place. Opening or
previewing a piece SHALL NOT take a place.

#### Scenario: A free place
- **WHEN** a player with two piano pieces in progress plays a new piano piece
- **THEN** that piece takes the third place

#### Scenario: The instruments do not mix
- **WHEN** a player has three piano pieces in progress and no drum piece
- **THEN** a drum piece can be played without swapping

### Requirement: A place frees itself at 60 %
When a run of the whole piece reaches 60 % or more, at any speed and with Wait Mode on or off,
the piece SHALL leave its place. The whole piece means every bar with both hands when it is
written for two, or with the whole kit for the drums. Any other run SHALL NOT free a place. A freed piece SHALL NOT take a place
again.

#### Scenario: Slow but good enough
- **WHEN** a player finishes the whole piece at half speed with 63 %
- **THEN** its place is free and the summary says so

#### Scenario: Only a passage
- **WHEN** a player practises a range of bars, however well
- **THEN** the piece keeps its place

#### Scenario: One hand only
- **WHEN** a player finishes a two-hand piece with the right hand only at 85 %
- **THEN** the score is kept in the history as right hand only, and the piece keeps its place

#### Scenario: A piece written for one hand
- **WHEN** a player finishes a single-staff piece at 65 %
- **THEN** its place is free

### Requirement: The player knows why a place stays taken
The app SHALL say in plain words why a piece still holds its place and what would free it: in
the summary of a run of 60 % or more that does not count, on its home card, and in the swap
window. Each explanation SHALL offer an action: play the whole piece, or swap it. It SHALL NOT
read as a mistake or lower the score shown.

#### Scenario: The summary after one hand
- **WHEN** a player finishes a two-hand piece with the right hand only at 85 %
- **THEN** the summary shows 85 % for the right hand, says that 60 % with both hands frees the place, and offers to play with both hands

#### Scenario: The home card
- **WHEN** a piece in progress has reached 60 % with one hand only
- **THEN** its card names the hand already done and says that both hands are needed to free the place

#### Scenario: Blocked on a new piece
- **WHEN** a player with three places taken plays a new piece, and one of the three reached 60 % with one hand only
- **THEN** the swap window says why that piece still holds its place, and the player can still swap it or any other at once

### Requirement: The player is told before a partial run
When one hand or part of the kit is chosen for a piece in progress, the settings SHALL say that
this run will not free the place, and SHALL still allow it.

#### Scenario: Told before playing
- **WHEN** the player selects one hand for a piece in progress
- **THEN** the settings say that this run will not free the place, without preventing it

### Requirement: Any piece can be swapped at any time
With three places taken, playing a new piece SHALL ask which piece leaves. The player SHALL
also be able to swap from the home. A swap SHALL be free and unlimited, SHALL keep the score
and history of the piece that leaves, and SHALL NOT offer a purchase or cost points.

#### Scenario: Swapping from the catalogue
- **WHEN** a player with three pieces in progress plays a fourth one
- **THEN** they choose which piece leaves, and the new one opens

#### Scenario: Changing one's mind
- **WHEN** the player closes the swap window
- **THEN** nothing changes and the new piece does not open

#### Scenario: Coming back to a piece
- **WHEN** a piece set aside at 35 % takes a place again
- **THEN** its best score is still 35 % and its earlier tries are kept

### Requirement: A piece is mastered at 90 % at normal speed
A run of the whole piece at normal speed or faster, with Wait Mode off throughout and 90 % or
more, SHALL mark it as mastered. A run of 90 % or more that misses one of these conditions
SHALL NOT, and the summary SHALL then say which one is missing.
A mastered piece SHALL stay mastered.

#### Scenario: Slow and nearly perfect
- **WHEN** a player finishes a piece at 75 % speed with 94 %
- **THEN** it is not mastered, and the summary says normal speed is what is missing

#### Scenario: Perfect with Wait Mode on
- **WHEN** a player finishes a piece at normal speed with Wait Mode on and 97 %
- **THEN** it is not mastered, and the summary says to play it without Wait Mode

### Requirement: Finished pieces are always replayable
A piece at 60 % or more SHALL be playable at any time without taking a place, even with three
pieces in progress.

#### Scenario: Replaying with full places
- **WHEN** a player with three pieces in progress replays a piece whose best is 78 %
- **THEN** it opens directly, with no swap

### Requirement: Places work without an account
Places SHALL work offline and for a guest. Nothing a guest played SHALL be added to an account:
after sign-in, the app SHALL show the places and scores of the account alone.

#### Scenario: Guest signs in
- **WHEN** a guest with a piece at 72 % signs in to an account, new or existing
- **THEN** the account's own places and scores are shown, and the 72 % is not added to them

### Requirement: The places of one account meet across devices
When the devices of an account together hold more than three pieces in progress, the three most
recently played SHALL keep their places and the others SHALL be set aside with their scores. The
best score of each piece SHALL be kept.

#### Scenario: Two devices offline
- **WHEN** two devices each filled three different places offline and then connect
- **THEN** the three most recent pieces are in progress on both, and no score is lost

#### Scenario: Swapped on another device
- **WHEN** a piece is swapped for another on one device, and the other device connects later
- **THEN** both devices show the same pieces in progress, and the piece set aside does not come back

#### Scenario: Server without this record
- **WHEN** the server does not keep places yet
- **THEN** each device goes on with its own, without a message

### Requirement: The runs of one account meet across devices
Every finished run SHALL be kept for the account with its score and the part played, and SHALL count once,
however many times it is sent. After a device connects, the best of each hand or part of the kit, the
number of runs, the last twenty and "Mastered" SHALL be those of all the devices together. A run with part
of the kit SHALL NOT enter a ranking.

#### Scenario: One hand on each device
- **WHEN** a player finishes a piece with the right hand on one device and with the left hand on another
- **THEN** both scores and both runs are shown on each device after it connects

#### Scenario: Sent twice
- **WHEN** a run is sent again because the first answer was lost
- **THEN** it counts once

#### Scenario: Detail no longer kept
- **WHEN** the detail of a run is removed after 90 days
- **THEN** its score, its part and "Mastered" are unchanged
