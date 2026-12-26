# Spec Delta

## Purpose

A player finds every piece they have played, with the score reached and how it evolved.

## ADDED Requirements

### Requirement: My scores lists every piece played
The app SHALL list, per instrument, every piece the player has a scored run on, in four groups:
In progress, To polish (60 % or more, not mastered), Set aside (below 60 %, without a place)
and Mastered. Each piece SHALL show its best score, its number of tries and its last date.
Every listed piece SHALL belong to exactly one group, decided by its whole-piece
best. A score made with one hand or part of the kit SHALL be shown with that part named.

#### Scenario: A swapped piece stays visible
- **WHEN** a piece at 35 % has been swapped out
- **THEN** it is listed under Set aside with its 35 %

#### Scenario: One hand only so far
- **WHEN** a piece in progress has only been played with the right hand, at 85 %
- **THEN** it is listed under In progress, with 85 % named as right hand

#### Scenario: Nothing played yet
- **WHEN** a player has no scored run for the current instrument
- **THEN** the screen says so and leads to the catalogue

### Requirement: A piece shows how its score evolved
Selecting a piece SHALL show its best score, what is missing for the next step, its last twenty
tries on the whole piece in order, and a way to replay it. When there were more tries, the screen SHALL
say how many. Tries with one hand or part of the kit SHALL count in the number but SHALL NOT be in the
curve. The tries SHALL also be available as text to assistive technologies.

#### Scenario: What is missing
- **WHEN** the player selects a piece whose best is 78 %
- **THEN** they see 78 %, that 12 % are missing to master it, and the replay action

#### Scenario: Many tries
- **WHEN** the player selects a piece played 34 times on the whole piece
- **THEN** the curve shows the last twenty, named as the last 20 of 34

#### Scenario: A single try
- **WHEN** the player selects a piece played once
- **THEN** one point is shown, named as the first try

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
