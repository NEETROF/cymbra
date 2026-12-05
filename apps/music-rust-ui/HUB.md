# The hub — the backend from an nsh app (a trial)

The app prototype ([APP.md](APP.md)) left out everything that needs the backend.
This trial puts one slice of it back, to answer a question the rest of a rewrite
would hang on: **can an app made with nsh do what the Flutter app does with its
backend — reach it, sign someone in, and read something in their name?**

Above the library's shelves there is now a section, *Online catalogue*:

- **Check the server** asks the backend the one question anyone may ask it (how
  many feature flags it holds for the app) and shows the answer.
- **Sign in with Google** opens Google's page in the platform's own sign-in
  sheet; back from it, the backend opens a session and the first twenty scores of
  the catalogue are listed. **Sign out** ends the session on the server.

Nothing is asked of the server until someone presses. The backend is the one the
Flutter app is built for: its address and its Google clients are read from
`apps/music/config/prod.json` when the crate is built (`CYMBRA_CONFIG=<file>`
builds against another environment file).

## What it took

| | |
|---|---|
| `online/` | a crate with no GUI: the backend's own `.proto` files compiled into a tonic client (`build.rs`), the sign-in flow, and the handle a shell asks through |
| `online/src/flow.rs` | signing in without a secret: the page to open, the proof (PKCE), and what to make of the address the browser comes back to |
| `online/src/grpc.rs`, `google.rs` | the two thin adapters: the backend over gRPC, Google's token endpoint over HTTPS |
| `nsh/src/hub.rs` | the section of the screen, its state, and the browser sheet (nsh's own `nsh-oauth2`) |
| `nsh/tests/hub.rs` | the section on nsh's headless driver, over doubles of the backend and of Google |

- **gRPC** is `tonic` + `prost`, the backend's own libraries, with `rustls` and
  Mozilla's certificate authorities compiled in: the same code on the Mac, iOS and
  Android, with nothing asked of the device. Nothing of nsh is involved.
- **The network has its own thread** (a one-thread `tokio` runtime inside
  `Online`); a task of nsh's awaits each answer and writes it to a signal. The two
  executors meet on a one-shot channel.
- **The contract is not copied**: the `.proto` files are the backend's, read in
  place. The build therefore needs `protoc`, like the backend's.
- **Signing in** is the standard flow for an app that can keep no secret (RFC
  8252 with PKCE). `nsh-oauth2` only shows the page and hands back the address
  the browser returned to; the rest is `flow.rs`. The identity is asked to be
  made out to the backend's Google client (`audience`), as Google's own library
  does for the Flutter app.

## What was found on the way

1. **Google's usual return address does not fit nsh's module.** An app's Google
   client comes back to a scheme that is the client's name backwards — 72
   characters for ours. `nsh-oauth2` refuses a scheme of more than 64. Google
   also accepts the app's identifier as a scheme (`com.cymbra.music`, checked
   against Google with the real client), so that is what is used.
2. **`nsh-oauth2` switches the whole of nsh on.** It depends on nsh's iOS and
   Android backends with their default features, so a Rust app that had left them
   out gets them all back — the JavaScript engine included. The Android package
   went from 15.0 MB to 24.7 MB (the network code is part of that), and the
   Android build now has to tell the binding generator where the NDK's headers
   are (`android/bundle.sh`). On iOS the device build stopped linking — the
   engine asks for a symbol the iOS version rustc links for by default does not
   have — until the build was pinned to the version `Info.plist` names
   (`ios/bundle.sh`). The simulator build had not shown it.
3. **On Android, four things by hand** in a package made without nsh's own
   tool: the network permission, the `<queries>` entry without which no browser
   is found, one instance of the activity (`singleTask`) with a filter for the
   return address, and the same scheme claimed on the app's root
   (`Root::url_schemes`) — nsh drops the links of schemes the root does not
   claim. `nsh package` would write them from `nsh.json`; it was not tried.
4. **Signing in is not offered on a desktop.** There `nsh-oauth2` opens the
   person's browser and waits for the answer as a link, which the system gives
   to whichever installed app registered the address — the Flutter app, if it is
   there, and nobody for a program started with `cargo run`. The Flutter app
   does it another way on Windows and Linux, which needs nothing of nsh: the
   browser comes back to a port the app listens on (`127.0.0.1`), with Google's
   "desktop" client and its secret. That was not built here. Reaching the
   backend, on the other hand, already works from the Mac.
5. **The sheet is a private one on iOS** (`ephemeral`): nothing is shared with
   Safari, the person signs in from scratch, and iOS has no question to ask
   before showing the page.

## What was checked, and how

| What | How | Result |
|---|---|---|
| The page asked of Google, the proof, and every answer that is not one (refused, another attempt's, no code, another address) | unit tests in `online/src/flow.rs` | pass |
| Signing in names the person, opens a session and reads the catalogue with it; a failure at each step leaves the right state; signing out ends the session once | unit tests in `online/src/lib.rs`, over generated doubles (mockall) | pass |
| A gRPC status and a catalogue row in the app's words; the session sent as a hidden header | unit tests in `online/src/grpc.rs` | pass |
| The section on screen: the server asked on a press, the catalogue after a sign-in and still there after a score was opened and left, giving up, a refused account, a failed catalogue, no button on a desktop, no hub in an app a test plays | `nsh/tests/hub.rs` on nsh's headless driver | pass |
| The real backend reached | *Check the server* against production, from the Mac (`cargo run -p music-ui-online --example reach`), the iPad Air simulator and the Android emulator (Pixel 3a, Android 14) | answered on all three: 67 feature flags |
| Google's page opens in the app, for the app's client | *Sign in with Google* on the simulator (a sheet over the app) and the emulator (a browser tab) | Google's "Sign in — to continue to Cymbra" on both |
| Giving up | the sheet cancelled, the tab closed | back to the button, nothing said |
| The smoke test still passes with the section above the shelves | `nsh test`, without a screen | pass |
| The signed build on a phone | `ios/bundle.sh device`, installed on an iPhone 15 Pro Max with `devicectl` | installs and runs |
| Signing in, the backend accepting the identity, the catalogue | the developer, on that iPhone, with their own Google account | 94 scores in the catalogue, the first 20 listed |
| The same on Android, the return from the browser tab included | the developer, in the emulator | 94 scores in the catalogue, the first 20 listed |

## Signed in for real

The developer signed in on an iPhone 15 Pro Max, with the signed device build:
Google's page, back to the app, and **"94 scores in the catalogue · the first
20"** with their titles, composers and levels. That one run proves the three
steps the tests only played over doubles:

- Google answers the app's client with an identity, through the app's
  identifier as the return address and the proof (PKCE) alone — no secret;
- the production backend accepts that identity, without Google's own sign-in
  library. Why is not established: either the identity is made out to the
  backend's Google client, as the `audience` parameter asks, or it is made out
  to the app's client and the backend trusts that one too. The identity is never
  logged, so the run does not say which;
- the catalogue is read in that person's name, over gRPC.

*Sign out* was pressed on the same phone, once it had been moved above the
catalogue (under twenty rows, nobody found it): the session ends and signing in
is offered again.

The same on Android, in the emulator (Pixel 3a, Android 14): Google's page in a
browser tab, its last step ("Continue") pressed by the developer, and Android
hands the return address back to the app — the one activity that claims the
scheme, brought forward again (`singleTask`) — which shows the same 94 scores.

```bash
# from apps/music-rust-ui/nsh — the simulator; a phone needs ios/bundle.sh device
ios/bundle.sh simulator && xcrun simctl install booted target/ios/simulator/ScoreSpike.app
xcrun simctl launch booted com.example.cymbrascorespike
```

Signing in opens a real session on the production account; *Sign out* ends it.

## What was left out

- **Keeping the session.** It lives in memory: nothing is written to the device,
  so there is no secure storage to judge, and a relaunch signs out. It is not
  refreshed when it expires either.
- **Sign in with Apple**, and a password.
- **Opening a score of the catalogue**: reading one counts against the account's
  daily allowance.
- **CI.** The workflow that checks this directory does not install `protoc` and
  does not build `online/`; it was left as it is.
