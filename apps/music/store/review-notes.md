# Review notes for the App Store

The text to paste in App Store Connect → the version → *App Review Information* → *Notes*
(4,000 characters at most per platform). Google Play has no such field. It describes the
redesigned, free app (changes: restyle-music-app, make-music-free): send it **with** that
version, never before. The demo account and its password are typed in the console only.

The former notes pointed at moments of a screen recording of the old app. A new recording is
needed only if Apple asks for one; then add its link here.

## iOS and iPadOS

```text
1. PURPOSE
Cymbra Music teaches piano and drums with real pieces. The learner picks a score and plays; the app follows note by note and shows what was right. "Wait for me" holds the music until the correct note is played. For beginners to intermediate players.
NO INSTRUMENT IS NEEDED TO REVIEW THE APP: the keyboard or the drum kit drawn on the screen can be tapped and is scored like a connected one.

2. NOTHING IS FOR SALE
The app is free. It has no subscription, no in-app purchase, no advertising and no link to buy anything elsewhere. The two subscriptions of former versions are removed from sale and nobody subscribes to them. Some instrument sounds are unlocked with points; points are only earned by playing and cannot be bought.

3. ACCESS
Landscape only, iPhone and iPad. On the first screen, "Play without an account" opens the app with the pieces included in it, which also work offline. An account adds the online catalogue, the same scores on every device, rankings and imports. The demo account is in the sign-in fields above ("Continue with email"): no two-factor code.
Where things are: Play (home), Path (lessons), Catalogue and Sounds are the main areas. Settings is the gear on the home screen and in the profile.

4. MICROPHONE
Optional, for acoustic pianos: the app listens for the notes of the piece. Access is asked only when the player chooses "By microphone". The sound is analysed on the device; it is not recorded and never sent.

5. ACCOUNT DELETION - guideline 5.1.1
Settings, then "Delete my Cymbra account". The user signs in again, then confirms. The account is deleted for good, not deactivated. "Erase my Music data", in the same place, erases the practice and the imported files and keeps the account.

6. AGE - guideline 2.3.6
Profiles are private by default. Settings, then "Public profile", asks for a date of birth, and the server refuses below the minimum age. The date of birth is not kept, only the date from which the profile may be public.

7. CONTENT
The app and its content are the same in every region, in English, French, Spanish and Italian. Catalogue scores and sounds carry an open licence or are in the public domain; authors and licences are shown in the app. A score imported "for my personal use" stays private for ever. Proposing one to the catalogue is a separate choice, reviewed by us before anyone sees it. Pieces, sounds and profiles can be reported from the app; a moderator looks at every report.

8. EXTERNAL SERVICES
Our own server, api.cymbra.app, over TLS. Sign in with Apple and Google, for authentication only. Firebase Cloud Messaging, for notifications the user accepts. Files are stored at OVHcloud, in France. No advertising SDK, no advertising identifier, no analytics SDK, no AI service.
```

## macOS

```text
The user name and password above are all that is needed: no two-factor code. The app also works without an account: choose "Play without an account" on the first screen.

NO INSTRUMENT IS NEEDED: click the keyboard or the drum kit drawn on the screen. It is scored like a connected one.

NOTHING IS FOR SALE: no subscription, no in-app purchase, no link to buy anything elsewhere. The two subscriptions of former versions are removed from sale. Some instrument sounds are unlocked with points, which are only earned by playing and cannot be bought.

MICROPHONE: optional, for acoustic pianos. Access is asked only when the player chooses "By microphone". The sound is analysed on the Mac; it is not recorded and never sent.

ACCOUNT DELETION: Settings, then "Delete my Cymbra account".

ENTITLEMENT com.apple.security.network.server
Google Sign-In on macOS uses the GoogleSignIn SDK, built on AppAuth. AppAuth receives the OAuth 2.0 answer through a loopback redirect: it listens on 127.0.0.1 and waits for the browser, as described in RFC 8252, "OAuth 2.0 for Native Apps". Under the App Sandbox this is refused without com.apple.security.network.server, and the sign-in fails before its window can appear.
This is measured: a signed, sandboxed release build with only com.apple.security.network.client shows a failure and no window; adding com.apple.security.network.server, the only change, lets the same build sign in.
The listener is bound to the loopback interface and exists only during a sign-in. The app runs no server and accepts no connection from outside the Mac. Sign in with Apple does not use it. The sandbox has no narrower capability for this.
```
