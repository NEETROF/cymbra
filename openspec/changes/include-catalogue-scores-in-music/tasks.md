# Tasks

## 1. Selection

- [x] 1.1 Choose the five piano pieces (see `design.md`)
- [x] 1.2 Write the project's own "Ah ! vous dirai-je, maman" with fingering and have it approved
- [x] 1.3 Open the server's copy of the other four piano pieces in the app, compare it with the source and listen to it from start to end
- [x] 1.4 Choose the five drum pieces (see `design.md`)
- [x] 1.5 Write the blues shuffle and have it approved
- [ ] 1.6 On release day, add the project's six pieces to the catalogue under their reserved ids, with their titles in the four languages, then mark the ten as included

## 2. Server and back office

- [x] 2.1 Migration: mark on catalogue scores; the database refuses to delete a marked row
- [x] 2.2 Refuse to reject, hide or replace the file of a marked score; lifting the mark needs an admin and a reason, and is audited; tests for each
- [x] 2.3 The crawler and the maintenance passes leave marked scores and their files untouched
- [x] 2.4 Back office: show the mark and explain a refusal

## 3. App

- [x] 3.1 Replace the nine files with copies of the ten scores, listed by catalogue id
- [x] 3.2 Show an included piece once when it also comes from the catalogue; open the app's copy
- [x] 3.3 Rewrite the credits from the catalogue record
- [x] 3.4 Automated check: every included file has a catalogue id, a source and an allowed licence, and matches the recorded checksum

## 4. Verification

- [x] 4.1 Format, analyze, custom_lint, clippy, tests with coverage at or above 80 %
- [ ] 4.2 First launch with no network: the five pieces of each instrument play
- [ ] 4.3 Signed in: a run on an included piece appears on its leaderboard
