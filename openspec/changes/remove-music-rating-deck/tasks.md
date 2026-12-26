# Tasks

## 1. App

- [ ] 1.1 Note the number of ratings per week, from the deck and from the summary, before the release
- [ ] 1.2 Delete the deck screen, notifier, cards and controls, and the home invitation with its stored snooze state
- [ ] 1.3 Delete the exit sheet; keep the eligibility rules for the summary
- [ ] 1.4 Remove the deck from the hints, the help and the four translation files
- [ ] 1.5 Tests: leaving early opens nothing; the summary still offers the rating once

## 2. Verification

- [ ] 2.1 Previous app version still reads its deck from the server
- [ ] 2.2 Format, analyze, custom_lint, tests with coverage at or above 80 %
- [ ] 2.3 At archive time, delete `openspec/specs/swipe-rating-deck/` if it is left without a requirement
