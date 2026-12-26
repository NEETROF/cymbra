# Spec Delta

## Purpose

Cymbra Music is free to use: nothing is for sale and nothing is locked behind a plan.

## ADDED Requirements

### Requirement: No screen offers Premium while the offer is off
While the Premium offer is switched off on the server, the app SHALL show no paywall, price,
purchase action or Premium upsell. The offer SHALL be off by default, including when the
switch cannot be read. Switching it SHALL NOT affect beta programmes.

#### Scenario: A free player
- **WHEN** a player without a plan uses the app
- **THEN** no screen mentions a price or Premium

#### Scenario: Offline
- **WHEN** the switch has never been read on this device
- **THEN** no Premium offer is shown

#### Scenario: Beta testers
- **WHEN** the offer is switched off
- **THEN** beta members keep access to their beta features

### Requirement: Nothing stays locked behind Premium
While the offer is off, every catalogue piece SHALL be playable without a daily limit, saved
pieces SHALL be available offline to every signed-in player, and every sound SHALL be either free or unlockable with points.

#### Scenario: Many pieces in a day
- **WHEN** a player opens more pieces in a day than the former quota
- **THEN** each one opens
