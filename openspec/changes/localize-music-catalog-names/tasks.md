# Tasks

## 1. Shared text rules (`crates/musicxml-core`)

- [x] 1.1 Add the search-text function and the query splitter (D3, D4), leaving `normalize_text`
      untouched
- [x] 1.2 Add the shared table of cases (accents, `œ`, opus and number markers, link words, wildcards,
      word cap) and run it from the Rust tests

## 2. Database (`backend/music`)

- [x] 2.1 Migration: names table, two search columns, SQL fill of existing rows, trigram indexes
- [x] 2.2 Rebuild the search columns in the same transaction on every write path: crawler ingest,
      catalogue proposal, edit, import
- [x] 2.3 Maintenance command: rebuild search columns, repair missing `title_norm` and `work_key`;
      dry run by default, idempotent

## 3. Search

- [x] 3.1 Match every word in the query (whole numbers, partial words, typo tolerance) and in the
      author filter; keep every other filter and the visibility gates
- [x] 3.2 Default ranking (D5); explicit sorts and browsing unchanged
- [x] 3.3 Mirror the rules in the in-memory fake
- [x] 3.4 Real-Postgres tests: the spec scenarios, plus 150,000 rows with the query plan and the
      latency target of the design recorded in the pull request

## 4. API

- [ ] 4.1 `score.proto`: localized names on `CatalogHit` and `UpdateCatalogScoreRequest`; `buf breaking`
      passes
- [x] 4.2 Return the names wherever a `CatalogHit` is built, without one query per score

## 5. Crawler (`crates/score-crawler`)

- [x] 5.1 Derive `title_norm` and `work_key` from the title actually kept, including the source's

## 6. Import

- [x] 6.1 `import_catalog_names`: dry run by default, fills gaps only, reports unmatched rows, never
      touches the moderation status
- [x] 6.2 Document the rebuild and the import in `backend/deploy/DEPLOY.md`

## 7. Back office

- [x] 7.1 Accept, validate and audit translated names in the edit operation
- [x] 7.2 Edit form: original and four languages side by side, through the store; English and French
      labels; unit and end-to-end tests

## 8. App (`apps/music`)

- [x] 8.1 Carry the localized names on `CatalogEntry`; one resolver (app language, English, original)
      used by every screen that shows a catalogue score
- [x] 8.2 Keep them in the offline favourites index, reading older files without error
- [x] 8.3 Replace the hard-coded "Sans titre" with a label in the four languages
- [x] 8.4 Word matching for the user's uploads, tested with the shared table of cases
- [x] 8.5 Widget tests: French display, English fallback, language change without a new request

## 9. Checks

- [x] 9.1 Rust: format, clippy with warnings denied, coverage of at least 80%
- [x] 9.2 Flutter: code generation, analyze, custom lint, format, coverage of at least 80%
- [x] 9.3 Back office: lint, types, unit and end-to-end tests
- [ ] 9.4 Try on a device in French: "lettre a elise", "beethoven elise", "nocturn chopn", "op 9"
