# Tasks

## 1. Owner actions

- [x] 1.1 Withdraw the subscriptions from sale on the App Store, Google Play and the web
- [x] 1.2 Check whether a running subscription has to be handled by hand
- [x] 1.3 Decide for each Premium sound: free or points
- [x] 1.4 Confirm in production that the daily limit is off and that no override keeps the former free quotas
- [x] 1.5 Decide whether new Premium-trial codes stop being created

## 2. Server

- [x] 2.1 Never offer a purchase and refuse every checkout, keeping every call and route
- [x] 2.2 Raise the free quotas (the production check is 1.4)
- [x] 2.3 Open the offline library to every signed-in player
- [x] 2.4 Take nothing back when a plan ends; keep the scheduled job, doing nothing

## 3. App

- [x] 3.1 Delete the plan screen, the purchase flow, the store client and its package
- [x] 3.2 Delete the upsells and the deletion of downloads when a plan ends
- [x] 3.3 Delete the Premium copy in the four app languages

## 4. Around the app

- [x] 4.1 Site: delete the checkout pages and the purchase part of the account page; redirect the checkout addresses
- [x] 4.2 Site: terms
- [x] 4.3 Store descriptions and review notes
- [x] 4.4 Amend the other open changes that described the paywall or the checkout

## 5. Verification

- [x] 5.1 Tests for a free player, a beta member and a guest
- [x] 5.2 Format, analyze, custom_lint, clippy, coverage at or above 80 %
- [x] 5.3 On a device: a new version, and an installed older version against the new server
