## MODIFIED Requirements

### Requirement: Rating-preview byte access for deck scores

The backend SHALL expose a **rating-preview byte read**, distinct from the player-open
retrieval, that serves a signed-in caller the bytes of an `accepted` or `pending` score
to preview before rating. It MUST refuse a `rejected` or non-existent score, and a
`pending` score from a **review-first source** (licences declared by the uploader and
verified by nobody, currently `pdmx`). Player open and library save remain
`accepted`-only. Unauthenticated requests MUST be rejected.

#### Scenario: Signed-in rater previews a pending score

- **WHEN** a signed-in user requests rating-preview bytes for a `pending` score whose source is not
  review-first
- **THEN** the score's bytes are returned so the deck can play a read-only preview

#### Scenario: Rejected score is refused on the preview path

- **WHEN** any caller requests rating-preview bytes for a `rejected` or non-existent score
- **THEN** the request is refused as not-found

#### Scenario: Unreviewed score from a review-first source is refused

- **WHEN** a signed-in user requests rating-preview bytes for a `pending` `pdmx` score,
  including one listed by a deck page loaded before this rule
- **THEN** the request is refused as not-found and no bytes are served

#### Scenario: Preview path does not open the full player or save

- **WHEN** a `pending` score's bytes are served through the rating-preview path
- **THEN** the player-open bytes retrieval and library save for that score remain refused for
  a normal caller (the pending score cannot be opened in the full player or saved)

#### Scenario: Unauthenticated preview rejected

- **WHEN** a rating-preview byte request arrives without a valid authenticated identity
- **THEN** the request is rejected
