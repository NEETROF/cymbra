# Proposal

## Why

Without network the player's own profile is an error message, although the app read it the day before.

## What Changes

- **The last profile read stays on the device**, by account, and is shown when there is no network.
- **A line says so and when it was read.** With things still to send, the line that counts them says it.
- **It is read again by itself** once the network is back.
- **Signing out, or erasing the Music data, erases it.**

## Capabilities

### New Capabilities
- `music-offline-profile`: the player's own profile without network.

### Modified Capabilities

None.

## Impact

App only. No server change. The numbers are those of that day: what is played without network is added
once the account has it. With a network and a server that does not answer, the message stays.

## Drawings

`Refonte-profil-synchro-garde` and `-garde-envoi`, in three formats and both themes.
