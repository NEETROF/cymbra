# Spec Delta

## MODIFIED Requirements

### Requirement: Subscription bypass seam and upsell hook

The open gate SHALL consult a subscription seam, `has_active_subscription(caller)`, true exactly when
the caller's effective plan grants `catalog.unlimited`. Such a caller SHALL have **unlimited** opens.
The quota logic MUST NOT know plan names or beta campaigns. While `plans.enabled` is off the seam SHALL
answer false. The access state SHALL keep its **upsell** signal for installed versions; the app SHALL
show no offer from it.

#### Scenario: A subscriber bypasses the quota
- **WHEN** the caller's effective plan grants `catalog.unlimited`
- **THEN** any piece is served regardless of the daily quota or points balance

#### Scenario: A premium-trial tester bypasses the quota like a subscriber
- **WHEN** the caller holds an active premium trial row
- **THEN** any piece is served regardless of the daily quota

#### Scenario: A feature-beta member on the free plan stays under quota
- **WHEN** the caller is a member of a feature beta but has no premium row
- **THEN** the quota applies normally

#### Scenario: Seam is inert while plans are disabled
- **WHEN** `plans.enabled` is off
- **THEN** `has_active_subscription` returns false and the quota applies normally

#### Scenario: Quota-reached response carries the upsell signal

- **WHEN** a player without an active subscription reaches the quota
- **THEN** the access state still carries the signal for installed versions
- **AND** the app shows the points unlock and the audio teaser, and mentions no subscription
