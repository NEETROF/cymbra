# Pushes — being told something from an nsh app (a trial)

The third of the trials a rewrite would hang on, after the backend's
([HUB.md](HUB.md)) and the shop's ([SHOP.md](SHOP.md)): **can an app made with
nsh be reached while nobody is looking at it — ask the person, be given an
address, show a push, and open the right screen when it is pressed?**

Under the *Premium* section of the library there is now another,
*Notifications*:

- **Allow notifications** asks the person, with the system's own prompt. Someone
  who answered on an earlier day is not asked again: the app looks, which shows
  nothing, and says what it found.
- Once allowed, the app asks the system for **this device's address** (what a
  push service sends to) and shows its first bytes and its size — or says that
  there is none.
- A push that arrives **while the app is open** shows as a banner and in the
  section. A push that is **pressed** opens the score it names
  (`"score": "ode-to-joy"`, beside Apple's `aps`), whether the app was in front,
  behind, or not running at all.

It is tried **on iOS only, in a simulator, with pushes the Mac hands to the
simulator** (`xcrun simctl push`). Nothing was sent through Apple's push service
or through Firebase, and the address goes nowhere: it ends on the screen.

A second step then put **Firebase's own library for iOS** into the app — the one
the Flutter app's plugin wraps — to see whether Rust can link it and call it:
see [Firebase's own library](#firebases-own-library) below.

## What it took

| | |
|---|---|
| `nsh/src/apns.rs` | iOS only: what the system says, taken from nsh's own hooks, and the one call nsh leaves to the app (asking for the address) |
| `nsh/src/notify.rs` | the section of the screen, its state, how a push's payload is read, and the seam a test scripts a system through |
| `nsh/ios/Info.plist` | the app declares that pushes may wake it (`UIBackgroundModes`: `remote-notification`) |
| `nsh/ios/simulator.entitlements`, `nsh/ios/bundle.sh` | the right to be pushed to, for a simulator build (finding 3) |
| `nsh/tests/notify.rs` | the section on nsh's headless driver, over a scripted system |

- **This time nsh has what is needed, on iOS.** Its prelude asks the person
  (`request_notification_permission`) and looks without asking
  (`notification_permission`). Its iOS backend owns the application delegate and
  passes on what the delegate is told (`on_application_event`: the address, or
  why there is none). Its Apple layer hands over the notifications nsh did not
  show itself (`set_foreign_handler`: one that arrives in front, one that is
  pressed). No Objective-C class of the app's own was written — the shop needed
  one.
- **One call is not nsh's**: `UIApplication.registerForRemoteNotifications`, by
  design — nsh never asks for an address itself. It is one line through
  `objc2-ui-kit`, which nsh already brings in.
- **The same shape as the hub and the shop**: the system speaks when it pleases,
  into an inbox; a task of nsh's writes each word to a signal.

## What was found on the way

1. **The listener must be there before the app runs.** nsh picks its delegate
   class when the app starts: with a listener it is one that hears of pushes,
   without it one that does not, so that an app with no pushes never looks to the
   system as if it handled them. `apns::install()` is therefore called in `main`,
   before `run_app`.
2. **The press that starts the app is not lost.** nsh keeps a pressed
   notification until a handler is set, and the app's handler keeps it in an
   inbox until there is a screen: started by a press, the app opens on the score.
3. **A simulator build has to carry its right to be pushed to inside the
   binary.** On a device that right (`aps-environment`) comes with the signature,
   from a provisioning profile. A simulator build is signed by nobody: without
   the right the system answers "no valid “aps-environment” entitlement string
   found for application" and gives no address; with the right put in the ad hoc
   signature, the Mac refuses to start the app at all. Xcode's way is a section
   of the binary the simulator reads (`__TEXT,__entitlements`, and its DER twin);
   `ios/bundle.sh` now links a simulator build with both, through `cargo rustc`.
   With them the simulator gives an address (80 bytes).
4. **The address was not needed to be pushed to in a simulator.** `simctl push`
   delivers by the app's identifier; the banner, the press and the cold start
   all worked before the address did. On a device, nothing arrives without it.
5. **The system says what the app forgot.** With a delegate that hears of pushes
   and no `UIBackgroundModes` entry, iOS logs the omission at every launch.
6. **A push that shows nothing was not seen.** One silent push
   (`"content-available": 1`, no alert) was sent to the app in front; the app's
   listener (`ApplicationEvent::RemoteNotification`) logged nothing. It was not
   looked into: whether that is the simulator, nsh or this app is not known.
7. **The Flutter app does not talk to Apple: it talks to Firebase**
   (`firebase_messaging`), which gives one kind of address for iOS and Android
   alike, and that address is what the backend keeps (`RegisterPushToken`) and
   sends to. nsh has no module for Firebase. A community crate named
   `nsh-firebase-messaging` exists; its sources were read and it was not tried:
   it is a Rust face over a Swift package and a Gradle module that an embedding
   host must provide. The second step below goes to Google's library directly
   instead.

## Firebase's own library

The question: **can the app, built by `cargo`, carry Google's Firebase library
for iOS and ask it for the address the backend wants?** Up to Google's servers,
yes.

| | |
|---|---|
| `nsh/ios/firebase/Podfile` | which libraries: `FirebaseMessaging` 11.15.0, the version the Flutter app is locked to, and the seven it brings in |
| `nsh/ios/firebase/build.sh` | CocoaPods lays their sources out, Xcode's command-line build makes eight static libraries of them; no Xcode project of the app's exists |
| `nsh/ios/bundle.sh` | with `IOS_FIREBASE=1`, links them into the simulator binary; with `IOS_FIREBASE_CONFIG`, puts a project's `GoogleService-Info.plist` beside it |
| `nsh/src/fcm.rs` | the calls, from Rust: give Firebase its project, hand it Apple's address, ask for its own |

What was found:

1. **It links, and Rust calls it.** The eight libraries (Objective-C, C, and one
   in Swift) go into the binary with a dozen linker arguments. The Rust code
   names none of their symbols: it looks Firebase's classes up by name when the
   app runs (`objc2`), so the same code builds without the library and says
   nothing of Firebase then. Firebase's one answer comes back in a block
   (`block2`), its one complaint is an exception, which is caught.
2. **The build is no longer `cargo`'s alone.** It takes CocoaPods and Xcode's own
   build. The sources came from CocoaPods' cache, where the Flutter app's builds
   had left them; nothing was downloaded. The binary grows by some 3 MB (198 MB
   to 201 MB, a debug build, unstripped).
3. **Firebase wants the app's delegate, and it is nsh's.** By default Firebase
   replaces methods of the application delegate to learn Apple's address. It is
   told not to (`FirebaseAppDelegateProxyEnabled`, in Info.plist), and the
   address nsh hands the app is handed on to Firebase by one call.
4. **Firebase takes a simulator for a production device.** Its code says a
   simulator has no address — true when it was written — and files the address
   under Apple's production service. The app says "sandbox" itself in a
   simulator build.
5. **Firebase keeps what it knows of the device in the keychain, and the
   keychain serves no app without a name.** A simulator build signed by nobody
   has none: Firebase failed with the keychain's error −34018 before asking
   anyone anything. The name goes where finding 3 above put the right to be
   pushed to (`application-identifier`, `keychain-access-groups`).
6. **Cargo does not know what the linker reads.** Changing that file changed
   nothing until the binary was linked again: the file's name now carries a
   digest of what it says.
7. **With a made-up project, Google's servers answer, and refuse.** Firebase
   took the project file, took Apple's address, and asked its servers for its
   own; they answered "API key not valid. Please pass a valid API key." — which
   is the right answer to a key that was made up. The app shows "Firebase gave
   this device no address."

What that leaves untried is the last step and the only one that needs a real
Firebase project: **an address from Firebase, and a push sent through it.** A
project's file names the app it is for; the prototype's identifier is not the
real app's.

## What was checked, and how

| What | How | Result |
|---|---|---|
| A push read as Apple writes it (a title and a body, one sentence, nothing at all), an address shown by its start and its size | unit tests in `nsh/src/notify.rs` | pass |
| The section on screen: nobody asked before they press, the address after, someone who allowed earlier not asked again, a refusal, a device without an address (its cause not shown), a push that arrives, one pressed that opens its score, the press that started the app, a push for a score nobody has, nothing offered where pushes are not tried, no pushes in an app a test plays | `nsh/tests/notify.rs` on nsh's headless driver, over a scripted system | pass |
| The person is asked by the system itself | *Allow notifications* in the iPad Air simulator (iOS 17.2) | iOS's prompt "“Score Spike” Would Like to Send You Notifications"; allowed, then "Notifications are allowed." |
| Without the right, no address, and the app says so | the same build, before finding 3 | "The system gave this device no address for pushes."; the cause in the log only |
| With the right, an address | the build `ios/bundle.sh simulator` makes now | "This device's address for pushes: … (80 bytes)" |
| A push while the app is in front | `xcrun simctl push` with a title, a body and a score | the system's banner over the app, and "Arrived while the app was open: Time to practise — Ode to Joy is waiting." |
| That push pressed, app in front | a tap on the banner | the Ode to Joy player, its settings over it |
| A push pressed with the app behind | Home, the same push, a tap on the banner over the home screen | the app comes back on the Ode to Joy player |
| A push pressed with the app not running | the app terminated (no process), the same push, a tap on the banner | the app starts on the Ode to Joy player; back in the library, "Opened from a notification: Time to practise — Ode to Joy is waiting." |
| The app with Firebase's library and no project | `IOS_FIREBASE=1 ios/bundle.sh simulator`, in the same simulator | "Firebase is in this build, with no project to speak to."; Apple's address as before |
| The same with a made-up project | `IOS_FIREBASE_CONFIG=<a file with invented values>` | Firebase's servers refuse the invented key (their words, in the simulator's log); "Firebase gave this device no address." |
| Firebase's lines on screen: its address beside Apple's, a refusal (its cause not shown), a build with no project, nothing said where it says nothing | `nsh/tests/notify.rs`, over a scripted system | pass |
| A device build carries no simulated right | `cargo build --release --target aarch64-apple-ios`, then `otool -l` on the binary | no `__entitlements` section |
| The smoke test still passes with the section above the shelves | `nsh test`, without a screen | pass |

## Run it

```bash
# from apps/music-rust-ui/nsh — a simulator must be booted
ios/bundle.sh simulator && xcrun simctl install booted target/ios/simulator/ScoreSpike.app
xcrun simctl launch booted com.example.cymbrascorespike
```

Press *Allow notifications*, then, from the Mac:

```bash
cat > /tmp/push.json <<'EOF'
{"aps": {"alert": {"title": "Time to practise", "body": "Ode to Joy is waiting."}},
 "score": "ode-to-joy"}
EOF
xcrun simctl push booted com.example.cymbrascorespike /tmp/push.json
```

`"score"` is one of the identifiers of `nsh/src/catalog.rs`.

## What was left out

- **Sending.** No push went through Apple's push service: that takes a key from
  an Apple developer account for an app registered there, and the prototype's
  identifier is a made-up one. What `simctl push` proves is everything from the
  moment the device has the push; it proves nothing about the road to it.
- **A real Firebase project, and so the backend.** Firebase's library is linked
  and called, and stops at Google's servers for want of a real project (above).
  Nothing is registered anywhere: no address from Firebase, no
  `RegisterPushToken`, no account involved, no push sent through Firebase.
- **Firebase on a device.** Its libraries were built for the simulator only.
- **A real device.** The right to be pushed to must be in a provisioning profile
  for the app's own identifier; the wildcard profile the device builds are signed
  with cannot carry it.
- **Android.** There a push is Firebase's from end to end: a Java library that
  Gradle resolves, with services of its own in the manifest — and the
  prototype's `.apk` is made without Gradle. nsh's Android backend has a
  counterpart to what was used here for the press of a notification such a
  library shows (read in its sources); nothing of a push was attempted.
- **The desktop**: macOS has the same service and nsh's Apple layer is shared,
  but a search of nsh's macOS backend (0.8.0) for the delegate's hooks used here
  found none. Not tried.
- A push that shows nothing (finding 6), a badge, a sound of the app's own,
  buttons on a notification, a picture in one, grouping, the address changing
  while the app runs.
