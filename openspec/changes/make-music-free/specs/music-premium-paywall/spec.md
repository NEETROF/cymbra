# Spec Delta

## MODIFIED Requirements

### Requirement: Plan-only downloads are purged at the next connection after the plan lapses

While the Premium offer is on, the app SHALL delete its local copies of **plan-only** downloads
at the first connection after the plan has dropped to `free` (past grace): catalog SoundFonts
no longer owned and the offline cache of **catalog** scores. The user's own uploads SHALL be
kept. The server's answer SHALL drive the purge, and it SHALL be announced, never silent. While
the offer is off, the app SHALL purge nothing.

#### Scenario: Purge on reconnect after a trial

- **WHEN** the offer is on and a former trial tester opens the app online after their trial ended
- **THEN** premium SoundFont files and cached catalog scores are deleted, own uploads' cache is kept, and a localized notice explains it

#### Scenario: Nothing purged while premium

- **WHEN** a trial tester who purchased premium reconnects after the trial end
- **THEN** no local content is deleted

#### Scenario: Offline device past the end

- **WHEN** the offer is on and a device stays offline past `ends_at + grace` of its last known snapshot
- **THEN** the app stops opening plan-only content until it reconnects

#### Scenario: Purge is not silent

- **WHEN** the purge runs
- **THEN** the user sees a localized message and no raw technical string

#### Scenario: Nothing purged while the offer is off

- **WHEN** a plan ends while the Premium offer is switched off
- **THEN** no download is deleted and all of them still open, online and offline

#### Scenario: The date was announced

- **WHEN** a plan is about to end while the offer is on
- **THEN** the plan status has already told the user the date
