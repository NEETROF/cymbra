# Spec Delta

## MODIFIED Requirements

### Requirement: Per-user private library quota

The system SHALL bound each user's private library by a maximum font count and a maximum total size,
in addition to the per-file size cap. The quota SHALL be **resolved per request from runtime
configuration keyed by the caller's effective plan**. Music-scope moderators and admins remain
exempt. An import that would exceed the quota MUST be refused with a typed error and no bytes
stored; the refusal SHALL tell the app whether a higher plan raises the limit.

#### Scenario: Import within quota succeeds

- **WHEN** a user imports a font and their library is within the count and size quota
- **THEN** the import succeeds

#### Scenario: Import over quota is refused

- **WHEN** an import would push the user's library past its font-count or total-size quota
- **THEN** the import is refused with a typed error and nothing is stored

#### Scenario: Premium quota applies to a plan holder

- **WHEN** a user whose plan grants `soundfont_library.extended` imports beyond the free count but within the premium count
- **THEN** the import succeeds

#### Scenario: Quota change needs no release

- **WHEN** an operator edits `plans.soundfont_library.max_fonts.premium`
- **THEN** the next import request is evaluated against the new value

#### Scenario: Where the values come from

- **WHEN** the font count quota is resolved for a caller
- **THEN** it is `plans.soundfont_library.max_fonts.premium` if their plan's unlock set includes
  `soundfont_library.extended`, and otherwise `plans.soundfont_library.max_fonts.free`, which by
  default is the former Premium value of 50 fonts

#### Scenario: Equal quotas name no higher plan

- **WHEN** the free and premium quotas hold the same value and a free user reaches it
- **THEN** the refusal says that no plan raises the limit
