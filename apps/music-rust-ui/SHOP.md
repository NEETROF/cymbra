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

The trial was done twice. The first version called **the original StoreKit**,
the one Rust's Objective-C bindings can reach and Apple marks deprecated. The
second, which is what the app runs now, calls **StoreKit 2** through one Swift
file that `cargo` compiles itself (finding 1).

## What it took

| | |
|---|---|
| `nsh/ios/store.swift` | Apple's StoreKit 2, which only Swift can call: the app's one Swift file, two functions a C caller can reach — what is for sale, and buy this |
| `nsh/build.rs` | for an iOS target only: compiles that file into a static library with Xcode's Swift compiler, and has Cargo link it |
| `nsh/src/storekit.rs` | the Rust side: calls the two functions, hears their answers, and — in a simulator build only — makes the session that puts the local test store in the App Store's place |
| `nsh/src/shop.rs` | the section of the screen, its state, and the seam a test scripts a store through |
| `nsh/ios/Cymbra.storekit` | what the local test store sells: the two subscriptions, by the names the real stores know them by |
| `nsh/ios/bundle.sh` | puts that file in a simulator build, and tells the binary where XCTest is |
| `nsh/tests/shop.rs` | the section on nsh's headless driver, over a scripted store |

- **nsh has no module for purchases.** The store is reached through a Swift
  file of the app's own. Nothing of nsh is involved but the queue the answers
  come back through.
- **One question, one answer.** Each of the two functions takes a question, a
  pointer of the caller's and where to answer; it answers once, later, with a
  line of JSON. Rust reads the line (`shop::heard`), and an answer it does not
  know is a failure, never a purchase.
- **StoreKit answers on threads of its own**, whenever it pleases: each answer
  is pushed into an inbox, and a task of nsh's writes it to a signal — the same
  shape as the hub's.
- **The local test store** is Apple's own (`SKTestSession`, of
  `StoreKitTest.framework`). Xcode normally sets it up when it launches an app.
  Here the app makes the session itself, from the file in its bundle, so the
  whole trial runs from `cargo` and `simctl`, with no Xcode project.

## What was found on the way

1. **StoreKit 2 is Swift only, and that was not a wall.** The first version of
   the trial went through the original StoreKit (`objc2-store-kit`: a products
   request, the payment queue and its observer). It worked, on an interface
   Apple marks deprecated from end to end. Its successor has no Objective-C
   interface for a binding to reach. The second version is some hundred lines of
   Swift (`ios/store.swift`), its two functions given C names (`@_cdecl`),
   compiled by Cargo's build script (`xcrun swiftc -emit-library -static`) and
   linked like a C library. There is still no Xcode project and no package
   manager: `cargo build` is the whole build, and it now needs Xcode's Swift
   compiler for an iOS target. Swift's own libraries are the system's
   (`/usr/lib/swift`), so nothing is added to the app's bundle and the binary is
   the size it was, to the megabyte (198 MB, a debug build, unstripped). The Rust side lost its
   Objective-C classes, and `objc2-store-kit` is gone from the dependencies.
2. **The Flutter app does not talk to StoreKit: it talks to RevenueCat**
   (`purchases_flutter`, a plugin over RevenueCat's Swift and Kotlin libraries).
   Nothing equivalent for Rust was looked for beyond nsh's own modules, which
   have none; a community crate named `nsh-purchases` exists and was not
   tried.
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
7. **StoreKit 2 hands the app a proof of the purchase.** A purchase comes back
   with the transaction in signed form (a JWS; 1 951 characters here), which
   StoreKit has already checked on the device and which a server can check
   again for itself. The app shows its size and sends it nowhere. In the local
   test store the signature is Xcode's and not Apple's (by Apple's
   documentation; not looked at here).
8. **StoreKit says what the app left out.** At each purchase it logs, as a
   fault: "Making a purchase without listening for transaction updates risks
   missing successful purchases. Create a Task to iterate Transaction.updates at
   launch." The app has no such listener: a purchase approved later, a renewal,
   one made on another device would all arrive there, and are not heard.
9. **Android has no such local store.** Play Billing answers only for an app
   that exists in the Play Console, to accounts listed there as testers, through
   a Java library. None of that was attempted.

## What was checked, and how

| What | How | Result |
|---|---|---|
| The offers in the app's order, an empty store, the receipt's words, the two stores never confused, the store's answers read as the Swift file writes them, an answer nobody expected read as a failure, the proof told by its size | unit tests in `nsh/src/shop.rs` | pass |
| The section on screen: the store asked on a press and for the Flutter app's two products, a purchase told by the store's name for it and the size of its proof, one given up, one that fails (its cause not shown), one that waits, an empty store, a store that cannot be reached, nothing offered where nothing is sold, no shop in an app a test plays | `nsh/tests/shop.rs` on nsh's headless driver, over a scripted store | pass |
| The real StoreKit 2 lists what the file sells | *Show the offers* in the iPad Air simulator (iOS 17.2) | "Premium — monthly · $7.99", "Premium — yearly · $49.99", under "Apple's local test store · no account, nothing is charged"; in the simulator's log, StoreKit's own lines for the request carry its `SK2` mark |
| A purchase, start to finish | *Subscribe* on the yearly one, then the store's own sheet ("Xcode — For testing purposes only. You will not be charged for confirming this purchase.") confirmed | "You're all set [Environment: Xcode]", then in the app "Subscribed: Premium — yearly. The test store charged nothing." and "The store signed this purchase: 1951 characters, for a server to check." |
| A purchase given up | *Subscribe* on the monthly one next — the sheet knows of the purchase just made ("Your new subscription will start when your current subscription expires") — closed with its cross | "Nothing was bought.", the offers still there |
| The store's daemon is quiet once the file names no country | the simulator's log, five seconds after the offers were listed (measured with the first version) | no notification, against some 8 500 before |
| The Swift file is compiled and linked for a device too | `cargo build --release --target aarch64-apple-ios`, then `nm` and `otool -L` on the binary | its two functions are in it; StoreKit and Swift's libraries are the system's. Not run on a device |
| A device build carries none of the test store | the same binary, `strings` | neither `SKTestSession` nor the file's name |
| Every other target builds no Swift | the host's tests and the Android check (`cargo clippy`) | pass, the build script does nothing there |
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
  and it is untried. Without RevenueCat that half would be the backend's own:
  check the signed transaction StoreKit 2 hands over (finding 7), and hear of
  renewals, expiries and refunds from Apple directly — and the same again for
  Google's store. None of it exists.
- **Hearing of a purchase the app did not just make** (finding 8): no listener
  on StoreKit's updates, nothing asked at launch about what is already owned,
  no restoring.
- **The real App Store**, its sandbox included: no Apple account was used, and
  the prototype does not carry the real app's identifier. Nothing of the shop
  was run on a device.
- A renewal, an expiry, a refund, an introductory offer, a purchase that waits
  for someone's approval (the app has words for it; the test store was not made
  to play it).
- **Android**, for the reason above, and **the desktop**: StoreKit exists on
  macOS and was not tried there.
- Prices in euros (finding 4).
