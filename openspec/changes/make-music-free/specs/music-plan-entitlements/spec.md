# Spec Delta

## MODIFIED Requirements

### Requirement: Effective plan is premium while any row is active; betas never touch paid rows

The effective plan SHALL be `premium` when at least one row is active now (`starts_at ≤ now <
effective_end`, not revoked, grace included) and `free` otherwise; the latest `effective_end` governs
its end. The snapshot SHALL carry the source of the active **paid-channel** row when there is one,
even if a trial or admin grant outlasts it. No campaign operation SHALL create, shorten or end a row
whose source is `apple`, `google` or `web`.

#### Scenario: Two rows, latest end governs

- **WHEN** a user has a trial row ending March 1 and an Apple row ending June 1
- **THEN** the effective plan is `premium` until June 1

#### Scenario: A trial that outlasts a subscription still says "managed on the store"

- **WHEN** an account holds a trial ending November 14 and a monthly Apple subscription ending earlier
- **THEN** the plan is `premium`, the reported end is November 14 and the paid source is `apple`

#### Scenario: Trial end does not touch a purchase

- **WHEN** a premium-trial tester's trial row ends while their Apple row is active
- **THEN** the effective plan is still `premium` and the Apple row is unchanged

#### Scenario: Beta member buys premium

- **WHEN** the campaign of a beta member who bought premium earlier is closed, or their membership or code is revoked
- **THEN** the paid row is unchanged

#### Scenario: No row means free

- **WHEN** a user has no active row
- **THEN** the effective plan is `free` and no unlock is granted

### Requirement: Grace on lapse, then degradation to free without loss

A row whose provider reports a grace or billing-retry state SHALL remain active until
`ends_at + plans.grace_days` (runtime config). After that, or on refund or revocation, the effective
plan degrades. Degradation MUST NOT delete, alter or make unreadable anything the user has:
favourites, downloads, imported fonts, uploads, points-redeemed pianos, points, badges, progression.

#### Scenario: Billing retry keeps access during grace

- **WHEN** a provider reports the subscription in billing retry and `ends_at` has passed by less than `plans.grace_days`
- **THEN** the row is still active and the effective plan unchanged

#### Scenario: Grace exhausted degrades to free

- **WHEN** `ends_at + plans.grace_days` has passed with no renewal
- **THEN** the effective plan is computed without that row

#### Scenario: Degradation loses no data

- **WHEN** a premium user degrades to free
- **THEN** their favorites list, imported fonts, uploads, points-redeemed pianos, points and badges are intact

### Requirement: Plan and memberships are readable by the app in one call

The system SHALL expose through one RPC the caller's effective plan, its source, its end date, the
active premium trial if any, the active beta memberships, and where the subscription is managed. The
answer SHALL be computed server-side. It SHALL always say that no purchase can be started, and list no
product: the fields stay for the installed versions that read them.

#### Scenario: Snapshot for a trial tester

- **WHEN** a user in a premium trial calls the plan RPC
- **THEN** the answer is plan `premium`, source `code`, the trial campaign and its end, and no purchase offered

#### Scenario: Snapshot for a store subscriber on another platform

- **WHEN** a user with an active `apple` row calls the plan RPC from an Android or desktop build
- **THEN** the answer is plan `premium`, source `apple`, "managed on the App Store", and no purchase offered

#### Scenario: Snapshot lists feature betas

- **WHEN** a member of two feature betas calls the plan RPC
- **THEN** both campaigns appear in the memberships with their kind and join date

#### Scenario: Snapshot for a free player

- **WHEN** a free player calls the plan RPC from any platform, whatever the server's settings
- **THEN** the answer is plan `free`, no purchase offered, and an empty product list

## REMOVED Requirements

### Requirement: Plan-only content is withdrawn after the entitlement ends, never during grace

**Reason**: No content depends on a plan (`music-free-offer`).
**Migration**: None. The daily job stays registered and does nothing until its schedule is removed.
