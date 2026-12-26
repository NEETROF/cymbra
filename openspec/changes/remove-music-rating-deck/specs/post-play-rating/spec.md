# Spec Delta

## REMOVED Requirements

### Requirement: Non-blocking rating offer on early exit

**Reason**: a window on the way out interrupts a player who has not finished the piece.
**Migration**: the rating stays available on the end-of-piece summary.

### Requirement: Eligibility of a played score for the rating prompt

**Reason**: it covered the window shown on early exit, which is gone.
**Migration**: replaced by "Eligibility for the rating on the summary".

### Requirement: The outcome is confirmed by a transient toast

**Reason**: it covered the window shown on early exit, which is gone.
**Migration**: replaced by "The rating given on the summary is confirmed by a toast".

### Requirement: A prompt failure is never surfaced as a technical error

**Reason**: it covered the window shown on early exit, which is gone.
**Migration**: replaced by "A failed rating never shows a technical error".

## MODIFIED Requirements

### Requirement: Rating offered at the end of a played run

When a scored run reaches the end of a piece eligible for rating, the end-of-piece summary SHALL offer
a rating from 1 to 5 stars. There is at most one rating per user and score, and rating again replaces
it. The offer SHALL be optional, SHALL need no listening beforehand, SHALL NOT close the summary, and
SHALL disappear once the rating is given. Leaving the player early SHALL NOT ask for a rating.

#### Scenario: Summary offers to rate the piece just played

- **WHEN** a scored run ends on an eligible catalog score
- **THEN** the summary presents a rating affordance for that score alongside the
  existing statistics and actions

#### Scenario: Rating from the summary is recorded

- **WHEN** the player picks a star value in the summary
- **THEN** a rating carrying that star value and its derived verdict is submitted for
  that catalog score

#### Scenario: Rating does not dismiss the summary

- **WHEN** the player submits a rating from the summary
- **THEN** the summary stays open with the rating affordance gone

#### Scenario: The rating affordance is never mandatory

- **WHEN** the player chooses another action without rating
- **THEN** the chosen action proceeds normally and no rating is recorded

#### Scenario: No listening gate after a run

- **WHEN** the summary's rating affordance is shown
- **THEN** it is immediately usable, with no listening-progress unlock

#### Scenario: Leaving before the end

- **WHEN** the player leaves an eligible piece before its end
- **THEN** the player closes at once, without a rating window

### Requirement: A score stops being offered only when rated or refused

A score SHALL stop being offered only when the player rates it or explicitly refuses. The summary
SHALL show a refusal control whose label says that the question will not come back. Closing the summary
SHALL NOT count as a refusal. A refusal SHALL be kept on the device, for that score only, in a store of
bounded size. There SHALL be no global limit across scores.

#### Scenario: Being shown the prompt does not consume the offer

- **WHEN** the prompt is shown and the player leaves without rating or refusing
- **THEN** nothing is recorded, and the next run of that score offers it again

#### Scenario: A rating ends the offers

- **WHEN** the player rates the score
- **THEN** it is never offered again, on this or any other device

#### Scenario: An explicit refusal ends the offers

- **WHEN** the player uses the refusal control
- **THEN** the refusal is recorded and that score is never offered again on this device

#### Scenario: Every surface can refuse

- **WHEN** the prompt is shown on the summary
- **THEN** an explicit refusal control is available, labelled as a permanent refusal

#### Scenario: Dismissing a surface is not a refusal

- **WHEN** the summary is closed without using the refusal control
- **THEN** no refusal is recorded and the offer stands

#### Scenario: Refusing one score does not silence others

- **WHEN** the player refuses one score and then plays a different eligible score
- **THEN** the rating prompt is presented for that other score

#### Scenario: No global stop after repeated refusals

- **WHEN** the player has refused many different scores
- **THEN** a newly-played, never-refused eligible score still presents the prompt

#### Scenario: A refusal survives a restart

- **WHEN** the app is restarted after a score was refused
- **THEN** that score is still not offered again

#### Scenario: The refusal memory stays bounded

- **WHEN** the player has refused more scores than the retained maximum
- **THEN** the persisted memory keeps at most that maximum, discarding the oldest entries

## ADDED Requirements

### Requirement: Eligibility for the rating on the summary

A played score SHALL be eligible for the rating prompt only when all of the following hold: the user is
signed in; the score is in the public catalog; the caller has not rated it already; and the player has
not explicitly refused to rate it on this device. When eligibility cannot be determined, for example
because the device is offline, the prompt MUST NOT be shown. No share of the notes is required: only the
end-of-piece summary asks.

#### Scenario: A bundled score never prompts

- **WHEN** a run ends on a bundled or user-contributed score
- **THEN** no rating prompt is presented

#### Scenario: A guest is never prompted

- **WHEN** a signed-out user plays a catalog score
- **THEN** no rating prompt is presented

#### Scenario: An already-rated score never prompts

- **WHEN** the caller has already rated the played catalog score, on this or another device
- **THEN** no rating prompt is presented

#### Scenario: A refused score never prompts

- **WHEN** the player has explicitly refused to rate the played score
- **THEN** no rating prompt is presented

#### Scenario: Unknown rated state suppresses the prompt

- **WHEN** the caller's existing rating of the score could not be determined (offline or
  a failed read)
- **THEN** no rating prompt is presented

### Requirement: The rating given on the summary is confirmed by a toast

Answering the prompt SHALL retire the affordance from the summary, and the outcome SHALL be confirmed by
a transient toast rather than in place, so it still appears when the player has left the summary. The
toast SHALL report a success only once the rating is actually recorded, never on the optimistic tap.

#### Scenario: A recorded rating is confirmed by a toast

- **WHEN** a rating submitted from the summary is recorded
- **THEN** a transient confirmation is shown and the rating affordance is gone from
  the summary

#### Scenario: No thanks for a rating that failed

- **WHEN** a submission fails
- **THEN** the failure is reported and no success confirmation is shown for it

### Requirement: A failed rating never shows a technical error

A failed submission MUST NOT block leaving the player, MUST NOT interrupt the summary flow, and MUST NOT
surface a raw transport or exception string. The user SHALL see only a localized message, if anything.

#### Scenario: A failed submission does not break the summary

- **WHEN** a rating submitted from the summary fails
- **THEN** the summary remains usable and the see-mistakes / retry / quit actions still work
- **AND** the failure is reported in the user's language, outside the summary
