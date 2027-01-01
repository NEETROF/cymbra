# Store listing assets

Version-controlled marketing assets for the App Store and Google Play listings.
Source branding lives in `../assets/branding/`; these are the store-facing
deliverables generated/curated from it.

## Layout

```
store/
├── manifest.json                      # generated: the declared targets, locales and assets
├── play/
│   ├── play_icon_512.png              # Google Play hi-res icon, 512×512, opaque
│   └── <locale>/play_feature_graphic_1024x500.png  # Google Play feature graphic (tool/play_feature_graphic.py)
├── ios/
│   ├── iphone_6.9/<locale>/NN_<surface>.png   # 2868×1320 landscape
│   └── ipad_13/<locale>/NN_<surface>.png      # 2752×2064 landscape
├── macos/
│   └── desktop_1440x900/<locale>/NN_<surface>.png
├── android/
│   └── phone_16x9/<locale>/NN_<surface>.png   # 1920×1080 landscape
├── video/<locale>/                    # the site's showcase video (see below)
│   ├── showcase.mp4                   # ≤ 30 s, ≤ 4 MB, H.264 + AAC, the app's own sound
│   └── poster.jpg                     # its still image, before it plays
└── copy/                              # listing text (description, keywords, …)
```

`<locale>` is one of `en`, `fr`, `it`, `es` — the four locales the listing copy
ships in — so the language of any image is unambiguous from its path.

## Regenerating the screenshots

Screenshots are **generated**, never taken by hand: one command per target, with
every locale by default.

```bash
cd apps/music && tool/capture_store_screenshots.sh macos/desktop_1440x900
```

```bash
cd apps/music && tool/capture_store_screenshots.sh ios/iphone_6.9 fr
```

Equivalently, from the repo root: `melos run screenshots -- ios/iphone_6.9`.

The command drives the real app through the listing surfaces
(`integration_test/capture_test.dart`) and writes the set for that target. Every
target can be captured on a Mac, with no simulator: `CAPTURE_DEVICE=macos`. The run
declares the platform of its target, so the phone and the tablet keep their own layout.

What makes a run reproducible — and what the old, hand-made sets got wrong:

- **No backend.** The library, the courses and the progress are seeded from
  fixtures in `integration_test/support/`; the scores themselves are the real
  bundled ones. Nothing depends on what a database happened to hold.
- **A connected instrument.** The harness fakes a MIDI keyboard and *plays the
  piece* through the app's Wait Mode, so the player shots show a connected
  device and an earned, non-zero accuracy — not the "No MIDI device" and "0%"
  the previous macOS set shipped.
- **A driven locale.** The run forces the app's language, so a full set exists
  per locale without touching the device language or an account preference.
- **No source edit.** The window size comes from the manifest at runtime;
  nothing under `macos/Runner/` is touched, and playback is stopped before the
  non-player surfaces so no end-of-session summary can cover a capture.

Sizes are **declared**, not inherited from the capture device: see
`../tool/store_manifest.dart` (mirrored to `manifest.json`). That file is the
single place to edit when a store changes its required class — then re-run the
capture. Both the capture run and the CI gate refuse an image that does not
match it, or that carries the alpha channel Apple rejects:

```bash
cd apps/music && dart run tool/check_store_assets.dart
```

## The showcase video

The Music page on cymbra.app shows a short video of the app being played (change:
`add-site-music-showcase`). Like the screenshots it is **generated**, one command per
locale, never filmed by hand:

```bash
cd apps/music && tool/record_showcase_video.sh fr
```

Equivalently, from the repo root: `melos run showcase-video -- fr`. Runs on macOS by
default — the frames are drawn by the app itself on the iPad 13" layout, so no
simulator is needed (`CAPTURE_DEVICE="iPad Pro 13-inch (M4)"` runs it on the iPad
simulator instead, for the same sound and almost the same picture, plus the iPad's
status-bar inset). Needs `ffmpeg`/`ffprobe` and `cargo`.

How it is made, and why it never drifts:

- **Drawn, not filmed.** `integration_test/showcase_test.dart` opens a bundled piece in
  Wait Mode on the iPad 13" layout, stops the app's tickers, then moves time itself:
  30 times a second it advances the player one frame, lets the faked keyboard play the
  keys the playhead waits on, and renders the frame from the app's own layer tree.
  Halfway it switches from the staff to the falling notes.
- **The app's own sound.** The run's audio service is a recorder: it logs every command
  the app sends to its sound engine on the same clock as the frames. The
  `showcase-render` tool (`rust/src/bin/showcase_render/`) replays that log through the
  app's mixer and SoundFont into a WAV — the sound a user hears, landing on the frame
  that shows the note. No background music.
- **Within the site's budget.** ffmpeg raises the compression until the file fits 4 MB;
  the script refuses a video over 30 s or without sound, and writes nothing unless every
  step succeeded.

Then copy it to the site: `cd apps/site && yarn sync:music-media` (the site's
`test/music-media.spec.ts` fails until you do).

## Surfaces covered

Each set shows the same eight surfaces, in this order:

| # | Surface | What it shows |
|---|---------|---------------|
| 01 | `library` | The home: the three pieces in progress, the day's session |
| 02 | `synthesia` | The falling-notes player mid-performance, with the live accuracy gauge |
| 03 | `staff` | The scrolling staff view of the same performance |
| 04 | `courses` | The solfège learning path — units, lessons and progress |
| 05 | `measures` | Measure-range selection, for drilling one passage |
| 06 | `drums` | The animated kit, mid-groove |
| 07 | `catalogue` | The online catalogue, with real pieces |
| 08 | `drums_stage` | The kit seen from the player's seat |

The drum pair only became publishable when `drums.enabled` went global: while
it was scoped to `beta:midi-drums`, shipping those two would have advertised a
feature an ordinary installer could not reach.

Shipped features **not** in the current sets — the audit trail this table
exists for: the seasonal leaderboard, badges and
the rewards shop, piano-sound selection, and the note reading
aid. Adding one is a `kCaptureSurfaces` entry in `tool/store_manifest.dart`,
a step in `capture_test.dart`, and a re-run of every target.

Keep that list short on purpose: 6 targets × 4 locales × 8 surfaces is ~50 MiB
of PNG, replaced wholesale on every regeneration. JPEG is not the way out — on
these images (dark, flat fields plus sharp text and glows) quality 92 comes out
slightly *larger* than PNG and quality 85 saves 15% for visible artifacts. The
surface count is the only real lever.

## Status

- [x] Play hi-res icon (512×512)
- [x] Play feature graphic (1024×500)
- [x] iOS screenshots — **6.9" iPhone** (`ios/iphone_6.9/`, 2868×1320) and
      **13" iPad** (`ios/ipad_13/`, 2752×2064), landscape, four locales. These
      are the classes App Store Connect requires today; the 6.7"/12.9" sets they
      replace were retired classes, not merely stale content.
- [x] macOS screenshots — `macos/desktop_1440x900/` (one of the four sizes the
      Mac App Store accepts), four locales.
- [x] Android phone screenshots — `android/phone_16x9/` (1920×1080, 16:9, within
      Play's 2:1 long-side cap), four locales.
- [x] Android tablet screenshots — `android/tablet_7/` (1920×1080) and
      `android/tablet_10/` (2560×1440), four locales. Play marks both
      **required** as soon as the bundle does not restrict screen sizes, which
      ours does not; they are 16:9 because Play demands exactly that on these
      slots, even though a real 7" tablet is 16:10.
- [x] Listing copy under `copy/` — en, fr, it, es: name, subtitle, short/promo,
      keywords, full description, categories, all within store char limits.

## Publishing

`release-build.yml` uploads the signed AAB to Play on a `music-v*` tag, as a
**draft** release on the production track (`status: draft` plus
`changesNotSentForReview`). CI therefore removes the part that actually hurts —
pushing a ~110 MB bundle through a browser — without shipping anything on its
own: a human still opens *Vue d'ensemble de la publication* and presses *Envoyer
pour examen*.

That split is deliberate. Managed publishing is **off**, so whatever is sent for
review goes live the moment Google approves it; if CI also sent it, merging a
release-please PR would publish to every country with nobody in the loop. Making
it fully automatic is one line (`status: completed`, drop
`changesNotSentForReview`) — a decision, not an oversight.

Release notes are not set from CI. Play makes them optional, and the person who
sends the release for review is already in the console; a `whatsnew/` directory
in the repo would go stale between releases.

The step needs a `PLAY_SERVICE_ACCOUNT_JSON` repo secret: the raw JSON key of a
Google Cloud service account from the `cymbra` project.

**There is no "API access" page on this Play account.** The published guides all
point at *Configuration → Accès à l'API*; that entry does not exist here, and the
console's direct URLs redirect to the app list, so hunting for it is a dead end.
Service accounts are registered as **plain users** instead — which is exactly how
`revenuecat@cymbra.iam.gserviceaccount.com` already appears under *Utilisateurs et
autorisations*, Actif, unlimited duration. So: create the account and its JSON key
in Google Cloud, then invite its `…iam.gserviceaccount.com` address in Play Console
→ *Utilisateurs et autorisations* → *Inviter de nouveaux utilisateurs*, granting
release permissions on `com.cymbra.music`.

The `neetrof.fr` org inherits `iam.disableServiceAccountKeyCreation`, so creating
the key needs the same project-scoped override already used for the RevenueCat
service account. Without the secret the upload is skipped with a warning and the
AAB is still attached to the GitHub Release, which is how it was published by hand
until now.

## Before a store submission

Mark the review accounts as accepting **sandbox purchases** in the back office (Users → the account
→ Subscription → the sandbox-account box), and check the directory's sandbox-account
filter returns exactly them.

This is not optional housekeeping. App Review buys in the **sandbox**, and the
backend honours a sandbox transaction only for a marked account — everyone else's
is dropped and counted (change: scope-sandbox-to-marked-accounts). An unmarked
review account means the reviewer pays and unlocks nothing, which reads as a broken
app rather than a configuration mistake. The rejection of 1.30.0 asked us to
document the purchase flow, so a reviewer trying it is likely.

> The versions published since make-music-free sell nothing: a reviewer meets no
> purchase. What follows applies to a version published before.

The mark grants nothing by itself. That is why the review accounts *also* carry an
open-ended Premium grant: the grant is what lets a reviewer see the paid features
without buying, and the mark is what lets the purchase itself work if they try it.
Both, not either.

The grant does **not** hide the offer, so a granted reviewer still reaches the
purchase button. What hides it is an active *store or web* subscription:
`can_purchase_here` is false only when `paid_source` is set, and `Source::Admin`
and `Source::Code` are not paid channels (`is_paid_channel` in
`backend/plans/src/model.rs`), so neither a grant nor a redeemed code suppresses
the card.

Two production accounts exist to verify the mark end to end, and they carry **no**
grant — the point is to reach the paywall and buy:

| Account | Mark | Expected on a sandbox purchase |
|---|---|---|
| `sandbox-1@cymbra.app` | sandbox | an entitlement row is written, the plan turns Premium |
| `sandbox-2@cymbra.app` | none | nothing is written — the event is dropped as `SkipReason::Sandbox` |

The unmarked one is the half that proves something: a marked account unlocking
shows the door opens, not that it was ever shut. Run both against the same build.

## Listing URLs (decided)

The per-locale fields — marketing, support, privacy — live with the rest of the
listing text in `copy/<locale>.md`. Two values are console-level rather than
per-locale:

| Field | Value |
|---|---|
| Play — "Delete account" URL | `https://cymbra.app/en/delete-account/` |
| Play — "Manage data" URL | `https://cymbra.app/en/delete-account/` — the **same** page, deliberately: the partial declaration is kept, and per-item deletion is genuinely offered inside the app |

Two rules that are easy to break by accident:

- **The support URL is a support page.** macOS 1.32.0 was rejected under guideline 1.5
  for declaring the home page as the support URL. It stays `/support/` (fr) and
  `/en/support/`; never the hub, never the marketing page.
- **The marketing URL is the product page**, `/music/` and `/en/music/`. The site root
  has been a two-product hub since 2026-09-18, so pointing there serves a chooser to
  someone who already picked the app.

The paths themselves are not free to move: the site treats them as pinned, and its
CI gate fails a build that drops one. The list, and who pins each route, is in
[`apps/site/src/lib/pinned-routes.ts`](../../site/src/lib/pinned-routes.ts); the rule
is written up under "Routes shipped clients depend on" in
[`apps/site/README.md`](../../site/README.md).

## Categories (decided)

- App Store: primary **Education**, secondary **Music**. Same on macOS, and the
  primary must stay Education — it is hard-coded as
  `LSApplicationCategoryType = public.app-category.education` in the macOS
  `Info.plist`, and App Store Connect flags a mismatch between the two.
- Google Play: **Education**.

The feature graphic tagline now reads "Learn piano and drums", matching the
subtitle. It is the one listing asset whose text lives in **pixels**, so it has
to be re-rendered whenever the positioning changes — and it is easy to forget,
which is exactly how it kept saying "Learn piano by playing" after drums went
global. It is also **English-only**: Play serves the same graphic to every
locale, so it is a marketing artefact, not a translated string.

Re-rendered by rebuilding the tagline band from the clean rows above and below
it (linear interpolation preserves the radial glow; a copied strip from
elsewhere leaves a visible seam), then re-drawing the line in SF Pro 30px
`#8FA3D6` at the original left edge — the tagline is left-aligned with the
title, not centred under it.
