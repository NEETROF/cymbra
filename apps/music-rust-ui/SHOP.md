# The shop — buying from an nsh app (a trial)

The second of the trials a rewrite would hang on, after the backend's
([HUB.md](HUB.md)): **can an app made with nsh sell what the Flutter app sells —
ask the store what is for sale, show the store's own purchase sheet, and learn
what came of it?**

Under the *Online catalogue* section of the library there is now another,
*Premium*:

- **Show the offers** asks the store for the two subscriptions the Flutter app
  sells (`premium_monthly`, `premium_yearly`) and lists them with the store's own
  names and prices.
- **Subscribe** hands the purchase to the store: its sheet comes up over the app,
  and the app says what came of it — subscribed, given up, waiting for someone's
  approval, or failed.

Nothing is asked of the store until someone presses. It is tried **on iOS only,
and only against Apple's local test store, in a simulator**: no account, nothing
charged, nobody told. Everywhere else the section says so and offers nothing.

## What it took

| | |
|---|---|
| `nsh/src/storekit.rs` | Apple's StoreKit from Rust: a products request, the payment queue and its observer, and — in a simulator build only — the session that puts the local test store in the App Store's place |
| `nsh/src/shop.rs` | the section of the screen, its state, and the seam a test scripts a store through |
| `nsh/ios/Cymbra.storekit` | what the local test store sells: the two subscriptions, by the names the real stores know them by |
| `nsh/ios/bundle.sh` | puts that file in a simulator build, and tells the binary where XCTest is |
| `nsh/tests/shop.rs` | the section on nsh's headless driver, over a scripted store |

- **nsh has no module for purchases.** The store is reached through
  `objc2-store-kit`, the same family of bindings the prototype already uses for
  sound. Nothing of nsh is involved but the queue the answers come back through.
- **StoreKit answers on threads of its own**, whenever it pleases: its delegate
  pushes each answer into an inbox, and a task of nsh's writes it to a signal —
  the same shape as the hub's.
- **The local test store** is Apple's own (`SKTestSession`, of
  `StoreKitTest.framework`). Xcode normally sets it up when it launches an app.
  Here the app makes the session itself, from the file in its bundle, so the
  whole trial runs from `cargo` and `simctl`, with no Xcode project.

## What was found on the way

1. **From Rust, only the original StoreKit can be called — and Apple marks all
   of it deprecated.** Its successor, StoreKit 2, is Swift only: no Objective-C
   interface for a binding to reach. The original still works (the purchase
   below went through it), but an app that depends on it is building on an
   interface Apple has marked as on its way out. The other way is a small Swift
   layer of the app's own, which is exactly what a Flutter plugin is.
2. **The Flutter app does not talk to StoreKit: it talks to RevenueCat**
   (`purchases_flutter`, a plugin over RevenueCat's Swift and Kotlin libraries).
   Nothing equivalent for Rust was looked for beyond nsh's own modules, which
   have none; a community crate named `nsh-purchases` exists and was neither
   downloaded nor tried.
3. **Apple's test framework is linked against XCTest**, which is in Xcode and
   not in the simulator. Loaded from an app nobody told, it does not load. The
   simulator binary is given the path (`install_name_tool -add_rpath`, in
   `ios/bundle.sh`).
4. **A catalogue file that names a country can send the simulator into a loop.**
   With `"_storefront": "FRA"` in the file's settings, in a simulator whose own
   store is the United States', StoreKit and its daemon told each other that the
   store had changed, without end: some 2 000 notifications a second, the daemon
   at more than half a processor core, and the purchase sheet some ten seconds
   in coming instead of two. Without the setting, none of it. The file therefore names no
   country, and the prices are in dollars.
5. **The app is told after the person, not before.** The test store shows its
   own "You're all set" alert once the sheet is confirmed, and the transaction
   reaches the app only when that alert is dismissed.
6. **The store lists its products in the order it pleases**, and not the same
   one twice (yearly first on one launch, monthly first on the next). The rows
   are put back in the app's order.
7. **Android has no such local store.** Play Billing answers only for an app
   that exists in the Play Console, to accounts listed there as testers, through
   a Java library. None of that was attempted.

## What was checked, and how

| What | How | Result |
|---|---|---|
| The offers in the app's order, an empty store, the receipt's words, the two stores never confused | unit tests in `nsh/src/shop.rs` | pass |
| The section on screen: the store asked on a press and for the Flutter app's two products, a purchase told by the store's name for it, one given up, one that fails (its cause not shown), one that waits, an empty store, a store that cannot be reached, nothing offered where nothing is sold, no shop in an app a test plays | `nsh/tests/shop.rs` on nsh's headless driver, over a scripted store | pass |
| The real StoreKit lists what the file sells | *Show the offers* in the iPad Air simulator (iOS 17.2) | "Premium — monthly · $7.99", "Premium — yearly · $49.99", under "Apple's local test store · no account, nothing is charged" |
| A purchase, start to finish | *Subscribe* on the yearly one, then the store's own sheet ("Xcode — For testing purposes only. You will not be charged for confirming this purchase.") confirmed | "You're all set [Environment: Xcode]", then in the app "Subscribed: Premium — yearly. The test store charged nothing." |
| A purchase given up | the sheet closed with its cross | "Nothing was bought.", the offers still there |
| The store's daemon is quiet once the file names no country | the simulator's log, five seconds after the offers were listed | no notification, against some 8 500 before |
| A device build carries none of the test store | `cargo build --release --target aarch64-apple-ios`, then `strings` on the binary | neither `SKTestSession` nor the file's name |
| The smoke test still passes with the section above the shelves | `nsh test`, without a screen | pass |

## Run it

```bash
# from apps/music-rust-ui/nsh — a simulator must be booted
ios/bundle.sh simulator && xcrun simctl install booted target/ios/simulator/ScoreSpike.app
xcrun simctl launch booted com.example.cymbrascorespike
```

Then *Show the offers* and *Subscribe*. Every launch starts with nothing bought.
Launched with `SIMCTL_CHILD_RUST_LOG=warn` and `--console-pty`, the app says why
when the test store could not be opened.

## What was left out

- **Telling anyone.** In the Flutter app a purchase goes to RevenueCat, and from
  there to the backend (`SyncStorePlan`), which is what makes an account Premium.
  Here a purchase ends on the screen: no account changes, and the app does not
  even ask who is signed in. This is the larger half of selling a subscription,
  and it is untried.
- **The real App Store**, its sandbox included: no Apple account was used, and
  the prototype does not carry the real app's identifier. Nothing of the shop
  was run on a device.
- Restoring a purchase, a renewal, an expiry, a refund, a receipt checked by a
  server, an introductory offer.
- **Android**, for the reason above, and **the desktop**: StoreKit exists on
  macOS and was not tried there.
- Prices in euros (finding 4).
