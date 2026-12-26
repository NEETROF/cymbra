# Tasks

## 1. Owner actions

- [ ] 1.1 Withdraw the subscriptions from sale on the App Store, Google Play and the web
- [ ] 1.2 Check whether an active subscriber has to be migrated or refunded
- [ ] 1.3 Decide for each Premium sound: free or points

## 2. Server

- [ ] 2.1 Add `music.premium_offer.enabled`, off by default
- [ ] 2.2 Raise the free quotas; confirm the daily limit is off in production
- [ ] 2.3 Open the offline library to every signed-in player
- [ ] 2.4 Do not purge downloads when a plan ends while the offer is off

## 3. App

- [ ] 3.1 Hide every entry to the paywall while the offer is off; test each one
- [ ] 3.2 Remove Premium mentions from the copy in the four app languages

## 4. Around the app

- [ ] 4.1 Site: checkout, prices, terms
- [ ] 4.2 Store descriptions and review notes

## 5. Verification

- [ ] 5.1 Tests for a free player, a beta member and a guest
- [ ] 5.2 Format, analyze, custom_lint, clippy, coverage at or above 80 %
