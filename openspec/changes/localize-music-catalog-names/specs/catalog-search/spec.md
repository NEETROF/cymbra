## ADDED Requirements

### Requirement: Every displayed title can be found

A catalogue score SHALL be findable by the title shown for it, whether that title came from the score
file, from the source's listing, or from a translation. This SHALL hold for scores already in the
catalogue as well as new ones.

#### Scenario: Title supplied by the source

- **WHEN** a score file has no title and the score is listed under the title given by its source
- **THEN** searching for that title returns the score

#### Scenario: Scores ingested before this change

- **WHEN** the maintenance command has been applied to an older score whose title was not searchable
- **THEN** searching for its title returns the score

### Requirement: Queries match word by word

Every word of a query SHALL match, in any order and across title and composer. Matching SHALL ignore
case, accents and punctuation, accept partial words
(one or two letters: only the beginning of a word), and tolerate a small misspelling in words of
four letters or more. A number SHALL match only the same whole number. Link words ("de", "la", "of")
SHALL be ignored when other words remain.

#### Scenario: Words from the title and the composer

- **WHEN** a caller searches "beethoven elise" or "elise beethoven"
- **THEN** "Für Elise" by Beethoven is returned in both cases

#### Scenario: Small misspelling

- **WHEN** a caller searches "nocturn chopn"
- **THEN** Chopin's nocturnes are returned

#### Scenario: Numbers are exact

- **WHEN** a caller searches "chopin op 9"
- **THEN** a score of Op. 9 is returned and a score of Op. 29 is not

#### Scenario: Every word must match

- **WHEN** a caller searches "chopin elise"
- **THEN** "Für Elise" by Beethoven is not returned

#### Scenario: Special characters are plain text

- **WHEN** a caller searches "%"
- **THEN** the character is not treated as a wildcard and no error is returned

### Requirement: Default ranking favours exact matches

Without a sort argument, a text query SHALL list scores that match without a misspelling first, then
the closest title in any language. An empty query SHALL be ordered by original title. Ties SHALL be
broken deterministically so that paging is stable.

#### Scenario: Exact matches come first

- **WHEN** a caller searches without a sort argument and some scores match only by tolerating a
  misspelling
- **THEN** the scores matching without that tolerance are listed before them

## MODIFIED Requirements

### Requirement: Full-text search over title and composer

The backend SHALL expose an authenticated operation that searches the public `catalog_scores` corpus
by free text over titles and composers, original and translated, whatever the caller's language. An
empty query SHALL return the corpus browsable, in a deterministic order. Unauthenticated requests
MUST be rejected.

A normal (non-admin, non-moderator) caller SHALL receive only `accepted` scores. The server SHALL
enforce this together with the query and every other filter.

#### Scenario: Query matches title

- **WHEN** an authenticated caller searches for a term contained in a score's title
- **THEN** that score is returned in the results

#### Scenario: Query matches composer

- **WHEN** an authenticated caller searches for a term contained in a score's composer
- **THEN** that score is returned in the results

#### Scenario: Matching ignores case and accents

- **WHEN** a caller searches with different case or without accents than the stored value
- **THEN** the score still matches (e.g. "faure" matches "Fauré")

#### Scenario: Empty query browses the corpus

- **WHEN** a caller searches with an empty query
- **THEN** results are returned across the corpus in a deterministic order, not an error

#### Scenario: Unauthenticated search rejected

- **WHEN** a search request arrives without a valid authenticated identity
- **THEN** the request is rejected and no results are returned

#### Scenario: Only accepted scores returned to a normal caller

- **WHEN** a normal caller runs any search (including an empty browse query)
- **THEN** only scores whose moderation status is `accepted` are returned, and `pending`
  or `rejected` scores are absent regardless of the query or filters

#### Scenario: Found in another language

- **WHEN** a caller searches "lettre a elise" and the score's original title is "Für Elise" with the
  French title "La Lettre à Élise"
- **THEN** the score is returned, whatever the language of the caller's app

### Requirement: Author filter

The search operation SHALL accept an optional author (composer) filter, distinct from the free-text
query. It SHALL return only scores whose composer matches, with the same word matching as the query
but over composer names only, in every language. It SHALL compose conjunctively with the text query
and the difficulty filter. When absent, composer imposes no constraint.

#### Scenario: Author filter narrows to a composer

- **WHEN** a caller searches with author = "Chopin"
- **THEN** only catalog scores whose composer matches Chopin are returned

#### Scenario: Author filter composes with query and difficulty

- **WHEN** a caller supplies a text query, an author, and a difficulty
- **THEN** results match the text query AND the author AND the difficulty

#### Scenario: Author filter ignores case and accents

- **WHEN** a caller filters by an author written with different case or without accents
- **THEN** matching catalog scores are still returned (e.g. "faure" matches "Fauré")

#### Scenario: No author filter imposes no composer constraint

- **WHEN** a caller searches without an author filter
- **THEN** results are not constrained by composer

#### Scenario: Author written in another language

- **WHEN** a caller filters by author "Tchaïkovski" and the original composer is "Tchaikovsky" with
  the French name "Piotr Ilitch Tchaïkovski"
- **THEN** the score is returned

### Requirement: Trigram index backs the search

The system SHALL enable the `pg_trgm` extension (from an admin/ops migration, not
the least-privilege module role) and SHALL create a trigram GIN index covering
the persisted search text (every title and composer name, in every language) so the
query is index-backed rather than a full-table scan. The search text SHALL be updated
together with the names it is built from, requiring no per-query re-parse.

#### Scenario: Extension and index provisioned

- **WHEN** the migrations are applied
- **THEN** `pg_trgm` is enabled and a trigram GIN index exists over the catalog's
  search text

#### Scenario: Search uses persisted normalised columns

- **WHEN** a search runs
- **THEN** it matches against the persisted search text without re-parsing any score

#### Scenario: Existing scores stay findable during the upgrade

- **WHEN** the migration has run and no translated name has been imported yet
- **THEN** existing scores are still found by their original title and composer

### Requirement: Optional structured result sort

The catalog search SHALL accept an optional ordered list of `{ field, direction }` sort keys, the
first being primary. A field outside the server allow-list MUST be rejected with a typed error and
the query MUST NOT run. Moderation keys (status, re-review flag, or composites of them) SHALL be
limited to `moderator`/`admin`. Sorting SHALL be applied server-side and stay stable across pages.
Without a sort argument, the default ranking applies.

#### Scenario: App hub ordering is unchanged

- **WHEN** the app hub sends an empty query and no sort argument
- **THEN** results come back in the same default order as before this change

#### Scenario: Structured multi-key sort is applied

- **WHEN** a caller supplies a sort list such as `[{re-review flag, desc}, {measure count, desc}]`
- **THEN** results are ordered by the first key, then the second as a tie-breaker, across the whole result set

#### Scenario: Unknown sort field is rejected

- **WHEN** a caller supplies a sort field not in the allow-list
- **THEN** the request is rejected with a typed error and no results are returned

#### Scenario: Moderation sort key is privileged

- **WHEN** a normal caller supplies a moderation-oriented sort key (status or re-review flag)
- **THEN** the request is rejected (permission denied), while a moderator/admin may use it

#### Scenario: Paging keeps the sort stable

- **WHEN** a caller pages through results supplying the same sort argument on each page
- **THEN** the ordering is consistent across pages with no duplicates or skips
