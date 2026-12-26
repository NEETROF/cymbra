## MODIFIED Requirements

### Requirement: Moderators and admins may edit curatorial metadata

The backend SHALL expose an authenticated operation, restricted to `moderator`/`admin` identities
(others MUST get `PERMISSION_DENIED`), that edits a catalog score's **curatorial** fields: title,
composer, arranger, difficulty level, and the translated title and composer of each supported
language. An unknown score, a level outside the allowed set or an unsupported language MUST be
rejected without any change.

#### Scenario: Moderator corrects the composer

- **WHEN** a moderator sets a catalog score's composer to a corrected value
- **THEN** the score's stored composer becomes that value and the change is recorded

#### Scenario: Non-moderator cannot edit

- **WHEN** a caller without `moderator`/`admin` invokes the edit operation
- **THEN** it is rejected with `PERMISSION_DENIED` and no field changes

#### Scenario: Invalid level is rejected

- **WHEN** a moderator submits a difficulty level outside the allowed set
- **THEN** the edit is rejected and no field changes

#### Scenario: Moderator corrects a translated title

- **WHEN** a moderator changes the French title of a score
- **THEN** the French title is updated, the original and the other languages are unchanged, and the
  audit trail records the language, the old value and the new one

#### Scenario: Moderator clears a translated title

- **WHEN** a moderator empties the Italian title of a score
- **THEN** the translation is removed and Italian players see the fallback title

### Requirement: Only curatorial fields are editable; derived facts are read-only

The edit operation SHALL accept **only** the curatorial fields (title, composer, arranger,
level, and translated titles and composers). The fields **derived from the score's MusicXML** — time signature, note count,
measure count, staff count, tempo, and the musical facets (piano/chords/tuplets, etc.) —
MUST NOT be editable through this operation and remain authoritative from the score bytes.

#### Scenario: Derived fields cannot be changed

- **WHEN** a moderator edits a score
- **THEN** only the curatorial fields can change; the MusicXML-derived facts are unchanged
  and continue to reflect the score's content

### Requirement: An edit keeps the search keys consistent

When an edit changes a title or a composer, original or translated, the operation SHALL rebuild the
search text in the same update, using the **same normalization as ingest**, so the score MUST be
findable by its new value and MUST NOT be found only by its old one. A change to the original SHALL
also recompute the normalized title, the normalized composer and the same-work grouping key.
Translated names MUST NOT affect that key.

#### Scenario: Edited title is searchable by its new value

- **WHEN** a moderator corrects a score's title and then a search runs for the corrected
  title
- **THEN** the score is returned (its normalized search key was recomputed)

#### Scenario: Old value no longer matches after a rename

- **WHEN** a title is corrected from a misspelling and a search runs for the old misspelling
- **THEN** the score is no longer matched by the stale value

#### Scenario: Corrected translation is searchable

- **WHEN** a moderator corrects a score's Spanish title and a search runs for the new title
- **THEN** the score is returned

### Requirement: Console edit form gated to moderators and admins

The moderation console SHALL provide an edit form for a catalog score's curatorial fields,
including its translated titles and composers shown next to the originals,
available only to `moderator`/`admin` identities, that submits through the edit operation.
The derived MusicXML facts SHALL be shown **read-only** in the form. On a successful edit
the view SHALL reflect the new values. A signed-in non-moderator MUST NOT see or be able to
use the form.

#### Scenario: Moderator edits from the console

- **WHEN** a moderator opens a score and edits its title/composer/arranger/level in the form
- **THEN** the change is submitted and, on success, the view shows the updated values

#### Scenario: Derived facts are not editable in the form

- **WHEN** a moderator uses the edit form
- **THEN** the time signature, counts, tempo and facets are shown read-only and cannot be
  changed

#### Scenario: Non-moderator has no edit affordance

- **WHEN** a signed-in user without `moderator`/`admin` views a score
- **THEN** no edit form is available and the edit operation would reject their call
