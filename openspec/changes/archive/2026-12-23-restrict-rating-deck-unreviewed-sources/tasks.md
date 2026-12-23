## 1. Backend

- [x] 1.1 Add `REVIEW_FIRST_SOURCES` and `is_community_rateable`
- [x] 1.2 Apply the rule to the shared gate (rating, preview bytes, own-rating read)
- [x] 1.3 Apply the rule to the Postgres deck query and to the test double

## 2. Verification

- [x] 2.1 Unit tests: listing, bytes, rating, moderator access, acceptance
- [x] 2.2 Run the deck query against a real Postgres
- [x] 2.3 `cargo fmt`, `clippy -D warnings`, workspace tests, `openspec validate --strict`
