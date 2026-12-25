## MODIFIED Requirements

### Requirement: Search field over title and author

The Score Hub screen SHALL present a search field that queries the catalog by title and composer
through the backend search operation, and show each result's title, composer and difficulty level.
The user's own uploads SHALL match when they contain every word of the query, in any order, ignoring
case, accents and punctuation. The search SHALL be driven through injectable state, testable without
the native library or a live backend.

#### Scenario: Typing a query shows matching results

- **WHEN** the user enters a query in the hub search field
- **THEN** the screen shows the catalog scores matching that query with title,
  composer, and level

#### Scenario: Empty query browses the corpus

- **WHEN** the search field is empty
- **THEN** the screen shows browsable catalog results rather than an empty state

#### Scenario: No matches shows an empty state

- **WHEN** a query matches no catalog scores
- **THEN** the screen shows a "no results" state rather than an error

#### Scenario: Search state is injectable in tests

- **WHEN** a test overrides the hub's search provider with in-memory results
- **THEN** the hub renders those results without touching the backend

#### Scenario: Uploads match words in any order

- **WHEN** the user has uploaded "Étude in C" by "Marie Durand" and searches "durand etude"
- **THEN** that upload is shown
