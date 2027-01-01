# Proposal

## Why

What is played without network is sent by itself later, but nothing says so. A player who
finished a lesson on a plane cannot tell whether it reached the account, nor ask for it.

## What Changes

- **A line in the player's own profile** says how many things are still to send. It is there
  only while there is something to say.
- **A tap sends them at once**, with one sending at a time.
- **Without network** it says that they leave when it returns; without an answer of the server,
  that the app tries again by itself.

What is sent by itself goes on as before.

## Capabilities

### New Capabilities
- `music-sync-status`: what the profile says about the data still to send, and sending it by hand.

### Modified Capabilities

None.

## Impact

App only. The finished lessons and the pieces in progress now remember on the device what the
server lacks. No server change.

## Drawings

`Refonte-profil-synchro-attente`, `-envoi`, `-fait`, `-hors` and `-echec`, in three formats and
both themes.
