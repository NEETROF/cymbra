# Spec Delta

## REMOVED Requirements

### Requirement: Three-step contribution wizard

**Reason**: checking, declaring and adding now fit on one page.
**Migration**: replaced by the two-step requirement below. Every former condition still applies before a
score is sent.

## ADDED Requirements

### Requirement: Import in two steps
The import SHALL have two steps: picking a file, then one page where the player checks the score,
declares it and adds it. The second step MUST NOT be reachable without a validated file. A refused file
SHALL be named with the reason, and another one can be picked at once. The flow SHALL be exposed through
injectable state so it can be driven in tests without the native library or a live backend.

#### Scenario: A valid file
- **WHEN** the player picks a file that passes validation
- **THEN** the page shows the score, what was read in it, the declaration and the action that adds it

#### Scenario: A refused file
- **WHEN** the picked file does not pass validation
- **THEN** the page names the file and the reason, and offers to pick another one

### Requirement: Back returns to the file, the cross leaves
On the check page, the system's back action SHALL return to the first step, so that a wrong file can be
changed. The close action SHALL leave the import from any step.

#### Scenario: The wrong file was picked
- **WHEN** the player uses the system's back action on the check page
- **THEN** the first step is shown again, and nothing declared about the former file is kept

#### Scenario: Leaving
- **WHEN** the player closes the check page
- **THEN** the import is left and nothing is sent

### Requirement: Nothing is declared for the player
The level, the origin of the score and the certification SHALL start empty, for one file as for several,
and MUST NOT carry over from one file to the next. Adding MUST stay disabled until the three are given.

#### Scenario: The page opens
- **WHEN** the check page or the several-files page opens
- **THEN** no level and no origin is selected, the certification is not ticked and the add action is
  disabled

### Requirement: The added score is confirmed on a result page
After a successful import the app SHALL show the added score and a way to the player's own scores. It
SHALL offer to propose the score to the public catalogue only when its rights basis is not
`private_use`, and never propose it without a request from the player.

#### Scenario: A score written by the player
- **WHEN** a score declared as the player's own work was added
- **THEN** the result page offers to propose it, and leaving the page keeps it private

#### Scenario: A score for personal use
- **WHEN** a score declared for personal use was added
- **THEN** the result page offers no proposal

### Requirement: Files can be dropped on a computer
On a computer, the import SHALL accept files dropped on its first page, with the same checks as picked
files. A phone or a tablet SHALL NOT mention dropping.

#### Scenario: One file dropped
- **WHEN** the player drops one score on the first page
- **THEN** it is checked as if it had been picked

### Requirement: The key signature is told, never a key
The import SHALL tell the key signature by its number of sharps or flats. It MUST NOT name a key: the
same signature fits a major and a minor key, and the file does not say which.

#### Scenario: One sharp
- **WHEN** the file has a key signature of one sharp
- **THEN** the page says one sharp, and names neither G major nor E minor

## MODIFIED Requirements

### Requirement: Client-side validation

The first step SHALL validate the selected file locally, using the shared
MusicXML decoding/parsing seam, before any upload. Validation MUST reject a file
that cannot be decoded, cannot be parsed as MusicXML, or contains no playable
notes, and MUST surface a reason. A **percussion** score contains playable notes —
its notes are unpitched rather than pitched — and MUST therefore pass this check
rather than be rejected as empty. Only a locally-validated file MAY proceed
to the check page.

#### Scenario: Valid file proceeds

- **WHEN** the selected file decodes, parses, and contains playable notes
- **THEN** validation passes and the check page opens

#### Scenario: Corrupt or empty file rejected

- **WHEN** the selected file cannot be decoded, cannot be parsed, or contains no
  playable notes
- **THEN** validation fails with a reason and the flow does not advance

#### Scenario: Percussion score is no longer rejected as empty

- **WHEN** the selected file is a drum score whose notes are all unpitched
- **THEN** the playable-notes check passes, instead of rejecting it for containing
  none

### Requirement: Verification preview is horizontal and tempo-locked

The check page SHALL render the validated score as an engraved partition
in a **horizontal layout only**, and SHALL allow playback **only at the score's
own tempo**. It MUST NOT expose tempo control, practice/wait modes, hand
isolation, or other player controls beyond plain play/pause of the score at its
notated tempo, so the user can confirm the decoded score is correct.

#### Scenario: Horizontal-only engraved preview

- **WHEN** the check page is shown for a validated score
- **THEN** the score is displayed as a horizontal engraved partition

#### Scenario: Playback locked to score tempo

- **WHEN** the user plays the score on the check page
- **THEN** it plays at the score's notated tempo and no tempo or practice
  controls are offered

### Requirement: Derived metadata shown read-only before upload

Before the upload, the flow SHALL show what was parsed from the file: title, key signature, time
signature, measure count, and composer where there is room. A value the file carries MUST be read-only.
Only a missing title or composer MAY be typed, and the server uses it only because the file lacks it.
The values MUST come from the parsing seam used for validation, so they match what the server stores.

#### Scenario: Parsed metadata is displayed for review

- **WHEN** a validated score reaches the check page
- **THEN** its parsed title and musical metadata are shown to the user for review

#### Scenario: Metadata fields are not editable

- **WHEN** the parsed metadata is shown
- **THEN** the user cannot edit those fields and no user-entered metadata is sent
  with the upload

#### Scenario: Only the title is missing

- **WHEN** the file has no title and the level, the origin and the certification are given
- **THEN** the title field says that a title is required

### Requirement: Mandatory difficulty selection before confirm

The check page SHALL require the user to choose exactly one difficulty
level from the fixed set — Beginner, Intermediate, Advanced — before the upload
can be finalized. Finalizing MUST be blocked until a level is chosen, and the
chosen level MUST be sent with the upload.

#### Scenario: Confirm blocked without a difficulty

- **WHEN** no difficulty level has been chosen
- **THEN** the upload cannot be finalized

#### Scenario: Chosen difficulty accompanies the upload

- **WHEN** the user selects a difficulty level and confirms
- **THEN** the upload is submitted with that level

### Requirement: Mandatory rights attestation before upload

Before a validated file can be submitted, the user MUST declare the **basis** on
which they may contribute it — that they are its **author**, that it is in the
**public domain** (or under a free licence permitting its use), or that they
import it **for their strictly personal use** (`private_use`) — via a distinct
choice, AND MUST tick a **single confirmation checkbox** that attests the
declaration is accurate ("Je certifie que c’est exact et que j’ai le droit
d’utiliser cette partition"), localised per `app-localization`. The `private_use` option MUST make clear, in
its localised label or helper text, that such a score remains private forever
and can never be shared or proposed to the public catalog. The confirmation
MUST NOT restate the basis options (the basis choice already captures which
applies). The submit action MUST remain disabled until a basis is selected and
the checkbox is ticked, and both the declared basis and the confirmation MUST be
sent with the upload.

#### Scenario: Submit blocked without the attestation

- **WHEN** no rights basis is selected or the confirmation checkbox is not ticked
- **THEN** the upload cannot be submitted

#### Scenario: Attestation enables and accompanies submit

- **WHEN** the user selects a rights basis and ticks the confirmation checkbox
- **THEN** submit becomes available and both the declared basis and the
  confirmation are included in the upload request

#### Scenario: Personal-use basis is offered and explained

- **WHEN** the attestation step is shown
- **THEN** a third "strictly personal use" basis is available alongside author
  and public domain, with localised copy stating the score can never be shared
  or proposed to the public catalog
