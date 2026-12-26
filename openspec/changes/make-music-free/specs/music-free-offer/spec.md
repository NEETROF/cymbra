# Spec Delta

## Purpose

Cymbra Music is free to use: nothing is for sale and nothing is locked behind a plan.

## ADDED Requirements

### Requirement: Nothing is for sale
Cymbra Music SHALL offer no purchase: the app and the site SHALL show no paywall, price, purchase
action or Premium upsell. The server SHALL answer every client that nothing can be bought and SHALL
refuse every checkout request, whatever its settings. The calls that installed versions make SHALL
keep answering.

#### Scenario: A free player
- **WHEN** a player without a plan uses the app
- **THEN** no screen mentions a price or Premium

#### Scenario: A guest
- **WHEN** a guest opens the account menu
- **THEN** it holds no subscription entry

#### Scenario: An installed older version
- **WHEN** a version that still has a plan screen asks for the player's plan
- **THEN** the answer says that nothing can be bought here and lists no product

#### Scenario: A checkout is requested
- **WHEN** any client asks for a checkout
- **THEN** it is refused and no payment page is created

#### Scenario: Beta testers
- **WHEN** a member of a beta programme uses the app
- **THEN** they keep access to their beta features

### Requirement: Nothing is locked behind a plan
Every catalogue piece SHALL be playable without a daily limit, saved pieces SHALL be available
offline to every signed-in player, and every sound SHALL be either free or unlockable with points.

#### Scenario: Many pieces in a day
- **WHEN** a player opens more pieces in a day than the former quota
- **THEN** each one opens

### Requirement: A plan that ends takes nothing back
When a plan ends, the app SHALL delete no download and the server SHALL leave every downloaded
piece readable.

#### Scenario: A trial ends
- **WHEN** a trial ends and the player opens the app
- **THEN** the pieces and sounds already on the device still open, online and offline

### Requirement: A running subscription stays manageable
A player SHALL be able to manage a subscription that is still running without the app: on the
store's own subscription page for a store subscription, and from the site's account page for a web
subscription. Its payment notifications SHALL keep being applied until it ends.

#### Scenario: A web subscription
- **WHEN** its holder opens the site's account page
- **THEN** a manage action opens the payment provider's portal

#### Scenario: A store subscription
- **WHEN** its holder opens the site's account page
- **THEN** the page says which store manages it and links to that store's subscription page

#### Scenario: A former checkout address
- **WHEN** someone opens a former checkout address of the site
- **THEN** they reach the account page
