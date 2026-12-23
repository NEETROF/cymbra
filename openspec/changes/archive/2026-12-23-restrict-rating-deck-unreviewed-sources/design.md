## Context

`is_rateable_catalog_score` already gates rating, preview bytes and coverage engagement.
The deck listing applies its own SQL filter. Both accepted any `pending` score.

## Goals / Non-Goals

**Goals:** keep unreviewed PDMX scores away from users on every community path.

**Non-Goals:** re-labelling PDMX rows as `unverified`, rejecting scores automatically, and
reviewing scores that are already `accepted`.

## Decisions

**One rule, `is_community_rateable(status, source)`.** The gate and the test double call
it; the Postgres query mirrors it and binds the same source list. Filtering the listing
alone would leave the bytes reachable by id.

**Key on `source`, not on `confidence`.** PDMX rows are stored as `verified`, so
`confidence` cannot separate them today. Correcting it means rewriting existing rows, a
separate change.

**A constant, not a runtime flag.** Which sources need review first is a property of the
source, and a flag could undo the rule by mistake.

## Risks / Trade-offs

- [The deck can look empty] → acceptance refills it, and the empty state already exists.
- [A client holding an older deck page gets not-found] → intended, and limited to pages
  loaded before the deployment.
