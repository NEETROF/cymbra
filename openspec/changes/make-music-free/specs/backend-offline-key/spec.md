# Spec Delta

## MODIFIED Requirements

### Requirement: The offline cache secret rotates once when the plan lapses

While `music.premium_offer.enabled` is on, the backend SHALL rotate a user's offline cache secret
**once** when their effective plan drops to `free` past the grace period, so cached catalog scores
become unreadable at the next key derivation. Rotation MUST NOT happen in grace or billing retry,
MUST be idempotent for one lapse, and MUST NOT happen when a feature beta closes or while the offer
is off. Free users keep a valid secret (own-upload cache).

#### Scenario: Rotation on trial end

- **WHEN** a trial ends with no other active row
- **THEN** the next secret request returns a new value, exactly once for that lapse

#### Scenario: No rotation in grace

- **WHEN** a subscription is in billing retry within the grace period
- **THEN** the secret is unchanged

#### Scenario: Idempotent lapse

- **WHEN** the lapse is observed by the daily sweep and by two device reconnects
- **THEN** only one rotation happens

#### Scenario: No rotation while the offer is off

- **WHEN** a plan ends while `music.premium_offer.enabled` is off
- **THEN** the secret is unchanged and the downloaded scores stay readable

#### Scenario: Every way a plan ends counts as a lapse

- **WHEN** a plan ends by trial end, lapse, comp expiry or admin revocation while the offer is on
- **THEN** the secret rotates once

#### Scenario: A lapse left aside is handled if the offer returns

- **WHEN** a plan ended while the offer was off, the player holds no other plan, and the offer is
  turned on
- **THEN** the secret rotates once for that lapse
