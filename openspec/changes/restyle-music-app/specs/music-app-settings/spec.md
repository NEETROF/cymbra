# Spec Delta

## Purpose

One page gathers the settings of the Music app, with or without an account.

## ADDED Requirements

### Requirement: One settings page with four groups
The app SHALL have one settings page with the groups Appearance, My account, Privacy and About.
Tablet and desktop SHALL show the groups together. A phone SHALL show the list of groups with the
content of the selected one beside it. The settings of the play screen SHALL stay in the player.

#### Scenario: Opening the settings from the profile
- **WHEN** a signed-in player opens the settings from the profile
- **THEN** the page shows the four groups, and going back returns to the profile

#### Scenario: Opening the settings from the rail
- **WHEN** a player, signed in or not, selects the gear of the rail from any area, on a tablet or a computer
- **THEN** the settings open beside the rail

#### Scenario: Opening the settings from the home of a phone
- **WHEN** a player, signed in or not, selects the gear at the top right of the home, on a phone
- **THEN** the settings open, and going back returns to the home

#### Scenario: Offline on a small phone
- **WHEN** a signed-in player opens the home without a connection, in any language
- **THEN** the title, the offline notice, the streak, the profile and the gear stand side by side without overlapping
- **AND** the notice is the whole sentence when it holds on two lines, and otherwise its first words only ("Offline"), with the whole sentence still read aloud

#### Scenario: Settings on a phone
- **WHEN** the settings are open on a phone and the player selects About
- **THEN** the content of About replaces the previous group, and the list stays visible

### Requirement: Each setting has one group
The settings page SHALL place each setting in the group below, and in no other.

- Appearance: theme and language.
- My account: sign-in methods, password, sign out, sign out everywhere, delete the account.
- Privacy: public profile and usage statistics.
- About: help, terms, privacy policy, licences and credits, app version.

#### Scenario: Finding the licences
- **WHEN** the player opens About
- **THEN** help, terms, privacy policy, licences and credits and the app version are listed there

### Requirement: Credits name every included piece and sound
The licences and credits page SHALL name each piece and each sound shipped in the app, with its author
and its licence, and SHALL lead to the licences of the software used. It SHALL be readable without an
account and offline.

#### Scenario: Reading the credits offline
- **WHEN** a guest without a connection opens the licences and credits
- **THEN** every included piece and sound is listed with its author and licence

### Requirement: Settings are available without an account
A guest SHALL reach the settings through a gear next to the sign-in action. The page
SHALL then show only Appearance and About, with an invitation to sign in. The invitation SHALL speak
of the next scores only, because nothing played before the account is kept in it.

#### Scenario: A guest changes the theme
- **WHEN** a guest opens the settings and chooses the light theme
- **THEN** the theme applies at once, without asking for an account

#### Scenario: No account group for a guest
- **WHEN** a guest opens the settings
- **THEN** neither My account nor Privacy is shown

### Requirement: The public profile switch asks for the age when needed
Turning the public profile on SHALL ask for the date of birth when the account has no eligibility
yet, in a window saying that the date is used once and not kept. The switch SHALL be shown as on only
once the server has accepted. Cancelling SHALL leave the profile private.

#### Scenario: First time the profile is made public
- **WHEN** the player turns the public profile on, gives a date of birth and the server accepts
- **THEN** the switch is on and the profile is public

#### Scenario: The player cancels
- **WHEN** the player closes the date of birth window without continuing
- **THEN** the switch stays off and the profile stays private

### Requirement: Actions on the shared account say so
The confirmations for signing out everywhere and for deleting the account SHALL say that the other
Cymbra apps are concerned too, because the account is shared.

#### Scenario: Signing out everywhere
- **WHEN** the player selects "sign out everywhere"
- **THEN** the confirmation says that every device, this one included, and the other Cymbra apps will ask to sign in again

### Requirement: An existing password is changed through an e-mailed code
For an account that has a password, the password row SHALL lead to the forgotten-password pages, with
the account's address already filled in. The app SHALL say beforehand that every device will have to
sign in again.

#### Scenario: Changing the password
- **WHEN** a signed-in player confirms the change, enters the e-mailed code and a new password
- **THEN** the password is changed and every device, this one included, signs in again

#### Scenario: Account without a password
- **WHEN** the account has only Google or Apple as sign-in method
- **THEN** the row offers to add a password instead
