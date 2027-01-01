# Proposal

## Why

Signing out does not check whether the account has everything, and says nothing. What was done
then stays on the device; the finished lessons and the imported sounds are not even kept by
account, so the next player who signs in gets them.

## What Changes

- **Signing out sends what is left first**, in a window that closes by itself. Nothing left: signed
  out at once, as today.
- **Without an answer, or without network**, the window says what stays and lets the player try
  again, stay, or leave all the same.
- **What the account has is erased from the device**, and comes back with the account. What it lacks
  stays for that account alone.
- **Finished lessons and imported sounds are kept by account.** Those already on the device go to the
  account signed in, or to the first that signs in.
- **An app that starts without network knows whose session it is**, so that the rules above hold.

## Capabilities

### New Capabilities
- `music-sign-out`: what signing out sends, says, erases and keeps.

### Modified Capabilities

None.

## Impact

App only. No server change. Imported sounds are not erased: it is not yet sure that each can be
downloaded again. Signing out everywhere, and after a change of password, erases and keeps the same
things, without the window.

## Drawings

`Refonte-deconnexion-envoi`, `-reste` and `-hors`, in three formats and both themes.
