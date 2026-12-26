# Spec Delta

## REMOVED Requirements

### Requirement: Offline caching of catalog scores is a premium unlock

**Reason**: Offline pieces no longer depend on a plan.
**Migration**: Replaced by "Saved catalogue scores are cached offline for every signed-in player".

## ADDED Requirements

### Requirement: Saved catalogue scores are cached offline for every signed-in player

The app SHALL cache the **catalogue** scores a signed-in player saved, and the uploads they marked
as favourites, for offline play, whatever their plan. The pieces shipped in the app SHALL stay
playable offline for everyone. The end of a plan SHALL evict nothing.

#### Scenario: A player without a plan

- **WHEN** a signed-in player without a plan opens a saved catalogue score online
- **THEN** its encrypted local copy is written and it opens offline afterwards

#### Scenario: Own uploads

- **WHEN** a player opens one of their own favourited uploads
- **THEN** it is cached offline

#### Scenario: A plan ends

- **WHEN** a plan ends and the app reconnects
- **THEN** every cached score is kept and still opens
