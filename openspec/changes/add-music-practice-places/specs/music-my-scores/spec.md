# Spec Delta

## Purpose

A player finds every piece they have played, with the score reached and how it evolved.

## ADDED Requirements

### Requirement: My scores lists every piece played
The app SHALL list, per instrument, every piece the player has a scored run on, in four groups:
In progress, To polish (60 % or more, not mastered), Set aside (below 60 %, without a place)
and Mastered. Each piece SHALL show its best score, its number of tries and its last date.
Every listed piece SHALL belong to exactly one group, decided by its whole-piece
best. A piece without one SHALL be listed with its best score on a part, and that part named.

#### Scenario: A swapped piece stays visible
- **WHEN** a piece at 35 % has been swapped out
- **THEN** it is listed under Set aside with its 35 %

#### Scenario: One hand only so far
- **WHEN** a piece in progress has only been played with the right hand, at 85 %
- **THEN** it is listed under In progress, with 85 % named as right hand

#### Scenario: Nothing played yet
- **WHEN** a player has no scored run for the current instrument
- **THEN** the screen says so and leads to the catalogue

### Requirement: Each hand has its own best score
The app SHALL keep the best score of the right hand, of the left hand and of both hands apart for a
piece written for two, and those of part of the kit and of the whole kit for the drums. A list SHALL
show the score of the whole piece, else the best of a part, with a mark that names the hands. The
detail of a piece SHALL show each of them, and which ones were never played. A piece written for one
hand SHALL have a single score without a mark.

#### Scenario: Two hands learned apart
- **WHEN** a player reached 92 % with the right hand, 81 % with the left and 78 % with both
- **THEN** the list shows 78 % marked as both hands, and the detail shows the three scores

#### Scenario: A beginner with one hand
- **WHEN** a piece has only been played with the right hand, at 52 %
- **THEN** the catalogue shows 52 % marked as right hand, and says that both hands free the place

### Requirement: A piece shows how its score evolved
Selecting a piece SHALL show its best scores, what is missing for the next step, its last twenty
tries in order, and a way to replay it. When there were more tries, the screen SHALL say how many.
Each way of playing SHALL have its own line, in the colour of its score, on one common time line. The
line of a partial kit SHALL only follow the tries that left out the same pieces as its best score.
The tries SHALL also be available as text to assistive technologies.

#### Scenario: What is missing
- **WHEN** the player selects a piece whose best is 78 %
- **THEN** they see 78 %, that 12 % are missing to master it, and the replay action

#### Scenario: Many tries
- **WHEN** the player selects a piece played 34 times
- **THEN** the curve shows the last twenty, named as the last 20 of 34

#### Scenario: Different pieces of the kit left out
- **WHEN** the player played a piece three times without the kick and twice without the snare, and
  the row names the kick
- **THEN** the line of the partial kit follows the three tries without the kick, and the piece still
  counts five tries

#### Scenario: A single try
- **WHEN** the player selects a piece played once
- **THEN** one point is shown, named as played once

### Requirement: Scores are shown where a piece is chosen
Catalogue and home cards SHALL show the best score of a piece already played and nothing for a
piece never played. The end-of-piece summary SHALL announce the step reached by that run, once.

#### Scenario: Reaching a step
- **WHEN** a run takes a piece from 52 % to 64 %
- **THEN** the summary announces that a place is free, and later runs do not announce it again

### Requirement: Scores survive the pruning of old sessions
The best score, the number of tries and the last twenty tries of a piece SHALL be kept when the detail of its old
sessions is pruned, and SHALL be erased with the account.

#### Scenario: An old piece
- **WHEN** the detailed sessions of a piece have been pruned
- **THEN** its best score, its number of tries and its curve are unchanged
