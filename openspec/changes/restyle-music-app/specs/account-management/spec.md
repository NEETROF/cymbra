# Spec Delta

## MODIFIED Requirements

### Requirement: Account deletion

The app SHALL let a signed-in user permanently delete their account via `DeleteAccount`, behind
an explicit confirmation, then a **fresh re-authentication** with the user's own method. It SHALL
call `DeleteAccount` only once both have succeeded. On success it SHALL clear the local session and
return to the entry screen. Account deletion SHALL NOT be offered in guest mode.

#### Scenario: Confirmed deletion after re-authentication
- **WHEN** a signed-in user confirms account deletion and then re-authenticates successfully
- **THEN** the app calls `DeleteAccount`, clears secure storage, and returns to the entry screen

#### Scenario: Re-authentication fails
- **WHEN** the user enters a wrong password (or the re-run OIDC sign-in fails) at the deletion gate
- **THEN** no `DeleteAccount` call is made, the account remains intact, and the app surfaces an authentication error

#### Scenario: Deletion requires explicit confirmation
- **WHEN** the user closes the confirmation without confirming
- **THEN** no re-authentication is asked, no `DeleteAccount` call is made and the account remains intact

#### Scenario: Deleted email can register again
- **WHEN** a user deletes their account and later signs up with the same email address
- **THEN** sign-up succeeds with no "already registered" error and a fresh account is created

#### Scenario: Refresh tokens invalidated on deletion
- **WHEN** an account is deleted while a refresh token for it is still unexpired
- **THEN** using that refresh token is rejected and no new access token is issued

## ADDED Requirements

### Requirement: The deletion window states its consequences first

The confirmation SHALL state what is erased, that it is irreversible, and that the account is also
deleted for the other Cymbra apps, before any identity check. An email user SHALL enter their
password in that window (verified via `SignInLocal`). A Google or Apple user SHALL re-run the native
sign-in after confirming, to produce a fresh `id_token`.

#### Scenario: An email user deletes the account
- **WHEN** an email user reads the consequences, enters their password and confirms
- **THEN** the password is verified before `DeleteAccount` is called

#### Scenario: A Google user deletes the account
- **WHEN** a Google user confirms the deletion
- **THEN** the Google sign-in opens after the confirmation, and `DeleteAccount` waits for its success

### Requirement: The deletion always offers an identity check the user can pass

The action SHALL be named "Delete my Cymbra account", in the four languages. An account with a password
and a Google or Apple method SHALL be able to confirm with either. When the current device can run none of
the account's methods, the window SHALL say so, SHALL say what to do instead (add a password, or use a
device where the method works), and SHALL keep the delete action disabled.

#### Scenario: A forgotten password on an account linked to Google
- **WHEN** an account has a password and Google, and the user chooses to verify with Google
- **THEN** the Google sign-in replaces the password as the identity check

#### Scenario: No method works on this device
- **WHEN** an Apple-only account opens the deletion window on a device without Apple sign-in
- **THEN** the window explains how to proceed, and the delete action cannot be selected

### Requirement: Account deletion erases everything

`DeleteAccount` SHALL perform a **complete erasure** of the user's personal data across all backend
modules: the `user_account` record with its identities and roles, **and** the auth module's local
credentials and sessions. No email, password hash, OIDC identity, verification or reset token, or
refresh token of that user SHALL survive.

#### Scenario: Nothing survives a deletion
- **WHEN** an account with a password and a linked Google identity is deleted
- **THEN** none of its identities, credentials, tokens or sessions remain in any module

### Requirement: Account deletion is atomic and repeatable

The erasure SHALL be **atomic** (all-or-nothing) and **idempotent** (safe to retry after a partial
failure). Afterwards the freed email address SHALL be registrable again, and any outstanding refresh
token of the deleted user SHALL be rejected.

#### Scenario: A retry after a partial failure
- **WHEN** a deletion failed part-way and is requested again
- **THEN** it completes, and no personal data of that user remains in any module
