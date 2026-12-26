# welcome-onboarding (delta)

## MODIFIED Requirements

### Requirement: First-run welcome runs without an account and never forces sign-up

The app SHALL open a first launch on a short first run that leads to playing a piece. It MUST
NOT require an account and MUST always be skippable; sign-in SHALL only be an option. Leaving
the first run without signing in SHALL enter guest mode and open the app, and MUST NOT lead to
an account entry screen. Its sign-in action SHALL open the contextual sign-in surface over it.

#### Scenario: Welcome shown before any account exists
- **WHEN** the app is launched for the first time with no account
- **THEN** the first run is shown without requiring sign-in

#### Scenario: Welcome is skippable
- **WHEN** the user skips the first run, from any of its pages
- **THEN** guest mode is entered and the app opens on the home, with no account entry screen in between

#### Scenario: Continuing without an account opens the app
- **WHEN** the user leaves the first run without an account
- **THEN** the guest choice is persisted, and the first run is not shown again

#### Scenario: Sign-up is not forced
- **WHEN** the user declines to sign in
- **THEN** they can still continue, and are not blocked behind a mandatory account wall

#### Scenario: Signing in from the welcome
- **WHEN** the user signs in from the first run and completes authentication
- **THEN** the first run ends and the app continues with the new session

#### Scenario: Leaving the sign-in surface returns to the welcome
- **WHEN** the user leaves the sign-in surface without authenticating
- **THEN** they are back on the page they came from

#### Scenario: A player who already finished the former welcome
- **WHEN** an installation that completed the former welcome is updated
- **THEN** the first run is not shown

## ADDED Requirements

### Requirement: Language is set on the first page

At the very first launch the app SHALL use the device language when it is supported, and SHALL
let the user change it on the first page shown, without a separate step. The chosen language
SHALL apply immediately, SHALL remain changeable later from settings, and MUST NOT require an
account.

#### Scenario: Defaults to the device locale
- **WHEN** the app is launched for the very first time and the device locale is supported
- **THEN** the first page is shown in that language, which is marked as selected

#### Scenario: Changed on the first page
- **WHEN** the user picks another language on the first page
- **THEN** the page and everything after it use that language at once

#### Scenario: Language remains changeable later
- **WHEN** the user later changes the language in settings
- **THEN** the app applies the new language

### Requirement: The first run asks for the instrument, then offers included pieces

When drums are visible, the first page SHALL ask which instrument the user wants to play,
stating that it can be changed later. The first run SHALL then offer three included pieces for
that instrument, each opening the player in one tap. When drums are not visible, it SHALL go
straight to the piano pieces, without waiting for the network.

#### Scenario: Choosing drums
- **WHEN** drums are visible and the user picks drums
- **THEN** three included drum pieces are offered, and tapping one opens it in the player

#### Scenario: Offline first launch
- **WHEN** the first launch has no network and drums are not visible
- **THEN** the piano pieces are offered directly, and no instrument question is asked

#### Scenario: Drums become visible while the page is shown
- **WHEN** drums become visible after the piano pieces are displayed
- **THEN** the page does not change

### Requirement: The first run invites sign-in once

After the first finished run of a first launch, a guest SHALL be offered an account, once. The offer
SHALL say that scores are kept from the moment the account exists, and SHALL NOT suggest that the
run just played will be kept in it. Declining SHALL open the app as a guest.

#### Scenario: Declining
- **WHEN** the user picks "Later"
- **THEN** the app opens as a guest, and the offer is not repeated

#### Scenario: Accepting
- **WHEN** the user creates an account from the offer
- **THEN** the home opens with no score and no piece in progress

## REMOVED Requirements

### Requirement: Language is chosen first

**Reason**: a page of its own delays the first note, while the device language is right for most
players.
**Migration**: replaced by "Language is set on the first page".

### Requirement: The instrument choice is contextual, not a first-run step

**Reason**: written while the drums were in beta and could not be known before sign-in. They are
now open to everyone.
**Migration**: the choice moves to the first run; the offer on the home remains for an
installation where drums were not visible at first launch.
