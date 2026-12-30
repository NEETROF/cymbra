# Spec Delta

## ADDED Requirements

### Requirement: A sound is never shown without its price

While the shop cannot be read, the app SHALL leave the catalogue sounds out of its sound lists, except those
this account had that are on the device. The sounds shipped with the app and those added by the player SHALL stay. The app SHALL
read the shop again when the network returns, when an account signs in, and when a sound list is opened.

#### Scenario: Prices not read

- **WHEN** the shop cannot be read and a costed sound was never downloaded
- **THEN** the sound is not listed

#### Scenario: Sound already on the device

- **WHEN** the shop cannot be read and a sound this account had is on the device
- **THEN** the sound stays listed and usable

#### Scenario: The network returns

- **WHEN** the shop could not be read and the network returns
- **THEN** the shop is read again and the sounds appear with their prices

### Requirement: A downloaded sound belongs to the account that had it

The app SHALL count a costed sound on the device as owned only for an account the server once gave it to. For any
other account of the same device, the sound SHALL keep its price and SHALL NOT be usable before it is unlocked.

#### Scenario: Another account on the same device

- **WHEN** an account with every sound downloads one, and an account without it then signs in on that device
- **THEN** the second account sees the price of the sound and has to unlock it

## MODIFIED Requirements

### Requirement: User redeems a chosen reward from a reward shop

The system SHALL offer a **reward shop** of pianos/SoundFonts, each with a point cost, and SHALL let a
signed-in user redeem any one they can afford, whatever their level. Redemption SHALL deduct the cost
once and grant the reward durably. Only accepted SoundFonts SHALL be offered. A costed font with
`redeemable = false` SHALL refuse redemption, and the app SHALL leave it out of its sound lists. A caller
whose plan grants `soundfonts.library` SHALL own every item without being charged.

#### Scenario: User redeems an affordable piano

- **WHEN** a user with enough spendable balance redeems a piano from the shop
- **THEN** the cost is deducted, the piano is granted durably, and it becomes selectable in the app

#### Scenario: Free choice among affordable rewards

- **WHEN** a user can afford several shop rewards
- **THEN** they may choose any of them to redeem, independent of their level

#### Scenario: Redemption is charged once

- **WHEN** the same redemption is submitted more than once
- **THEN** the user is charged only once and the reward is granted once

#### Scenario: Premium-only item is not redeemable by points

- **WHEN** a user who does not own a costed `redeemable = false` font opens the sound lists
- **THEN** the font is not listed, and a redemption of it is refused

#### Scenario: A sound already on the device stays usable

- **WHEN** a plan ends and a costed font the account had is already downloaded on the device
- **THEN** it stays listed and usable for that account

#### Scenario: Plan holder owns the shop

- **WHEN** a user whose plan grants `soundfonts.library` opens the shop or attempts a redemption
- **THEN** every item is reported as owned and no points are charged

#### Scenario: A priced font still in review is not offered

- **WHEN** an operator prices a SoundFont that is still pending (or was rejected) and a user opens the shop
- **THEN** that font is absent from the listing

#### Scenario: A priced font still in review cannot be redeemed by key

- **WHEN** a user submits a redemption naming a priced but unaccepted SoundFont
- **THEN** the request reports not-found, nothing is granted and nothing is charged

#### Scenario: A price does not make a font reachable

- **WHEN** an operator prices a font before it is accepted
- **THEN** it can be neither listed nor redeemed by its key until it is accepted
