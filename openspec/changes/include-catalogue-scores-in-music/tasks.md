# Tasks

## 1. Selection

- [ ] 1.1 List the catalogue candidates per instrument with licence, source and level
- [ ] 1.2 Check each candidate, listen to it, and have the ten pieces approved

## 2. Server and back office

- [ ] 2.1 Migration: mark on catalogue scores; the database refuses to delete a marked row
- [ ] 2.2 Refuse to reject, hide or replace the file of a marked score; lifting the mark needs an admin and a reason, and is audited; tests for each
- [ ] 2.3 The crawler and the maintenance passes leave marked scores and their files untouched
- [ ] 2.4 Back office: show the mark and explain a refusal

## 3. App

- [ ] 3.1 Replace the nine files with copies of the ten scores, listed by catalogue id
- [ ] 3.2 Show an included piece once when it also comes from the catalogue; open the app's copy
- [ ] 3.3 Rewrite the credits from the catalogue record
- [ ] 3.4 Automated check: every included file has a catalogue id, a source and an allowed licence, and matches the recorded checksum

## 4. Verification

- [ ] 4.1 Format, analyze, custom_lint, clippy, tests with coverage at or above 80 %
- [ ] 4.2 First launch with no network: the five pieces of each instrument play
- [ ] 4.3 Signed in: a run on an included piece appears on its leaderboard
