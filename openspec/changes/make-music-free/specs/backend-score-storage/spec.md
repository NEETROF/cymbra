# Spec Delta

## MODIFIED Requirements

### Requirement: Enforce a per-user rolling upload quota

The backend SHALL refuse an upload, before any storage or database write, once the caller already has
the maximum number of contributed scores created within a rolling window. The maximum and the window
in days SHALL be **resolved per request from runtime configuration keyed by the caller's effective
plan**. Uploading and proposing to the catalog SHALL remain available to every plan. The typed
refusal SHALL tell the app whether a higher plan raises the limit.

#### Scenario: Upload allowed under the quota

- **WHEN** the caller has fewer than the configured maximum of contributed scores
  within the current window
- **THEN** the upload is allowed to proceed to validation and storage

#### Scenario: Upload rejected at the quota

- **WHEN** the caller has already reached the configured maximum of contributed
  scores created within the current window
- **THEN** the upload is rejected with a typed quota error and nothing is stored

#### Scenario: Quota window is rolling

- **WHEN** a caller's earlier uploads fall outside the configured window
- **THEN** those uploads no longer count against the quota and new uploads are
  allowed up to the maximum again

#### Scenario: Premium quota applies to a plan holder

- **WHEN** a caller whose plan grants `scores.extended_quotas` uploads beyond the free
  maximum but within the premium maximum for the window
- **THEN** the upload is allowed

#### Scenario: Free plan keeps uploading and proposing

- **WHEN** a free user within quota uploads a score and proposes it to the catalog
- **THEN** both succeed exactly as before

#### Scenario: Equal quotas name no higher plan

- **WHEN** the free and premium quotas hold the same value and a free caller reaches it
- **THEN** the refusal says that no plan raises the limit

#### Scenario: Where the values come from

- **WHEN** the quota is resolved for a caller
- **THEN** it is `plans.scores.upload_quota.premium` if their plan's unlock set includes
  `scores.extended_quotas`, and otherwise `plans.scores.upload_quota.free`, which by default is the
  former Premium value of 50 scores per 7 days
- **AND** changing either value needs no release

#### Scenario: Only the caller's own contributions count

- **WHEN** other users have uploaded scores within the window
- **THEN** the caller's quota is unaffected
