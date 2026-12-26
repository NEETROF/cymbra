# Tasks

## 1. Owner actions

- [ ] 1.1 Withdraw the subscriptions from sale on the App Store, Google Play and the web
- [ ] 1.2 Check whether an active subscriber has to be migrated or refunded
- [ ] 1.3 Decide for each Premium sound: free or points
- [ ] 1.4 Confirm in production that the daily limit is off and that no override keeps the former free quotas

## 2. Server

- [x] 2.1 Add `music.premium_offer.enabled`, off by default
- [x] 2.2 Raise the free quotas (the production check is 1.4)
- [x] 2.3 Open the offline library to every signed-in player
- [x] 2.4 Do not purge downloads when a plan ends while the offer is off

## 3. App

- [x] 3.1 Hide every entry to the paywall while the offer is off; test each one
- [x] 3.2 Remove Premium mentions from the copy in the four app languages

## 4. Around the app

- [x] 4.1 Site: checkout, prices, terms
- [ ] 4.2 Store descriptions and review notes

## 5. Verification

- [x] 5.1 Tests for a free player, a beta member and a guest
- [ ] 5.2 Format, analyze, custom_lint, clippy, coverage at or above 80 %
