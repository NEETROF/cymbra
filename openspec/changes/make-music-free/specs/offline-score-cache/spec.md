# Spec Delta

## MODIFIED Requirements

### Requirement: Offline caching of catalog scores is a premium unlock

While the Premium offer is on, the app SHALL cache **catalog** scores for offline play only when the
user's effective plan grants `offline.cache`, and SHALL otherwise say so and lead to the paywall.
While the offer is off, every signed-in player SHALL have the offline cache, whatever the plan. The
player's own uploads and the pieces shipped in the app SHALL stay playable offline in both cases.

#### Scenario: Free plan does not cache catalog scores

- **WHEN** the offer is on and a free user opens a favorited catalog score online
- **THEN** no encrypted local copy is written and the offline indicator explains offline play is a premium feature

#### Scenario: Premium caches catalog scores

- **WHEN** a premium (or trial) user opens a favorited catalog score online
- **THEN** the encrypted local copy is written as specified for the offline cache

#### Scenario: Own uploads cache on any plan

- **WHEN** a free user opens one of their own favorited uploads
- **THEN** it is cached offline as before

#### Scenario: Lapse evicts catalog cache

- **WHEN** the offer is on, the plan lapses and the app reconnects
- **THEN** cached catalog entries are deleted, own-upload entries are kept, and the rotated secret makes any residual catalog file unreadable

#### Scenario: Nobody needs a plan while the offer is off

- **WHEN** the offer is off and a player without a plan saves a catalog score online
- **THEN** its encrypted local copy is written, and it is kept when a plan ends
