# Proposal

## Why

French-speaking players report that they cannot find pieces: each score has one title, usually
English or German, and the search only looks there. Typing "Lettre à Élise" does not find
"Für Elise", and "Beethoven Élise" finds nothing because the query must appear as one block.

## What Changes

- **Titles and composers in the app's four languages** (English, French, Spanish, Italian). The app
  shows the player's language, else English, else the original title.
- **Search looks at every language at once**, whatever the app's language.
- **Words in any order, across title and composer**, with small typos tolerated. The current
  specification already promises typo tolerance; the implementation never delivered it.
- **Every displayed title can be found.** Today a score whose title came from its source rather
  than from the file is shown but cannot be found by that title.
- **A reviewed list can be imported** into scores that already exist, with a dry run first. The
  import never publishes a score and never replaces an existing translation.
- **Moderators can correct a translation** in the back office, with the same audit as other edits.

No breaking change: apps already installed keep receiving the original title and also benefit from
the better search.

## Capabilities

### New Capabilities

- `music-catalog-localized-names`: names per language, the display fallback, and the import.

### Modified Capabilities

- `catalog-search`: matching by words over all languages, ranking, and author filter.
- `catalog-metadata-editing`: translated names become editable.
- `score-hub`: the player's own uploads follow the same word matching as the catalogue.

## Impact

- **Music**: consumes the app language setting. New: a migration, the search query, an import tool
  (`backend/music`), a shared text function (`crates/musicxml-core`), a crawler correction
  (`crates/score-crawler`), and catalogue display (`apps/music`).
- **Back office**: consumes the existing edit form and audit. New: the translated fields.
- **API**: added fields only in `score.proto`.
- **ID / Live / site**: none.
- Independent of the app redesign changes in flight, and of publishing new scores.
