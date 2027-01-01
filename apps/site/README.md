# cymbra.app — the Cymbra web site

Astro (fr default, en, es, it) static site deployed on Cloudflare Pages. Lives in the
monorepo (`apps/site`, imported 2026-08-16 from `NEETROF/cymbra-site` with its
history) because it is becoming a **product surface** — Cymbra ID sign-in, access
code redemption (`/redeem`), account page (`/account`) — that shares the backend's web API, the sign-in code and
the legal texts with the rest of the repo.

## Commands (Yarn Berry — `corepack enable`)

| Command | Action |
|---|---|
| `yarn install` | install |
| `yarn dev` | dev server on `localhost:4321` |
| `yarn check` | `astro check` (types of `.astro` / `.ts`) |
| `yarn typecheck` | `vue-tsc` over the Vue islands + tests |
| `yarn test` | vitest: the `unit` project (islands' logic + components, jsdom) and the `astro` project (`.astro` pages rendered through Astro's Container API, `test/astro/`) |
| `yarn build` | production build → `dist/` |
| `yarn preview` | preview the build |
| `yarn sync:music-media` | copy the Music page's captures and video from `apps/music/store/` |
| `yarn gen:music-share` | regenerate the Music pages' share previews (1200×630) |

## Pages

The landing side is a **hub + one page per product**, fr (default), en, es and it:

| Page (fr / en / es / it) | What it holds |
|---|---|
| `/`, `/en/`, `/es/`, `/it/` | The Cymbra hub: positioning, one card per product, what both apps share (one account, EU hosting, offline, immediate feedback). The four homes' Lingua cards are built from the shipped pairs (see below) |
| `/music`, `/en/music`, `/es/music`, `/it/music` | Cymbra Music — one component, `src/components/MusicPage.astro`, fed by one text table (`src/lib/music-text.ts`) and dressed as the app (see « The Music page's look »). The copy mirrors `apps/music/store/copy/{fr,en,es,it}.md` (and, in Spanish and Italian, the app's own terms, `apps/music/lib/l10n/app_{es,it}.arb`), so the site, the app and the store listings never claim different things |
| `/lingua`, `/en/lingua`, (`/es/lingua`, `/it/lingua`) | Cymbra Lingua — one component, `src/components/LinguaPage.astro`, fed by the shipped pairs (`src/lib/lingua-pairs.ts`: `src/data/lingua-coverage.json` for the pairs and their figures, the extension's `model-manifest.json` for the translation routes) and by one text table per site language (`src/lib/lingua-text.ts`); store buttons (the visitor's browser's store marked primary, see below), the captures of the extension at work and its demo video (see below), the coverage table (one column per pair while every pair is glossed in one language, one row per pair once in two — see below), the community invite when `PUBLIC_DISCORD_URL` is set. Each page leads with the pairs glossed in its language. `/es/lingua` and `/it/lingua` (`src/pages/[locale]/lingua.astro`) are built only once a pair glossed in their language ships (change `add-site-lingua-matrix-pages`; `/it/lingua` with en-it, the Italian programme's change 45) |

Distribution links live in **one** place, `src/lib/stores.ts`, read by the product
pages and by the account page's `Downloads` block. A channel is either `live: true`
with a real URL, or dimmed — the App Store record `6789557194` covers iOS, iPadOS
and macOS, so the three share one button.

Spanish (`/es/`, changes `add-site-spanish-locale` and `extend-site-spanish-locale`) holds
the pages Cymbra Lingua sends its Spanish readers to — `/es/privacidad`, `/es/terminos`,
`/es/soporte`, `/es/eliminar-cuenta` and `/es/404` — and the home and Music pages, `/es/`
and `/es/music`, as translations of the French pages, with Spanish slugs as the French
pages have French ones. Every Spanish page's brand, « Music » links and not-found buttons
open the Spanish home and Music pages. There is no Spanish account or code page,
and the Spanish nav and footer link the English ones: they are account flows (plans, betas,
subscriptions, access codes) that their consumers open by fixed, pinned paths —
installed Music versions `/account`, the access-code links `/redeem` —
and `noindex` personal surfaces, so a Spanish twin would be reached from the Spanish
navigation alone; for the same reason the Spanish Music page leaves out the French page's
closing paragraph about them. The Spanish Lingua page, `/es/lingua`, exists once a pair
glossed in Spanish ships — `linguaHref('es')` (`src/lib/lingua-pairs.ts`) points the
Spanish nav, footer and not-found page at it then, and at `/en/lingua` until then. The
Spanish home's Lingua card follows the same pairs (`spanishHomeLinguaCard`,
`src/lib/lingua-text.ts`): once a pair glossed in Spanish ships it names the languages read
with a Spanish gloss — « Lee la web en inglés… » with en-es, « …en inglés o en francés… » with
fr-es beside it, « …en inglés, en francés o en italiano… » with it-es beside them (the Italian
programme's change 30; `add-lingua-italian-spanish-listings`, D1) — and opens `/es/lingua`; until then it names every language read and
the speakers it is made for (« Pensada para francohablantes… ») and opens `/en/lingua`, so
it never tells a Spanish speaker that Lingua explains words in Spanish before it does.

Italian (`/it/`, change `add-site-italian-locale`) follows Spanish: `/it/privacy`, `/it/termini`,
`/it/assistenza`, `/it/elimina-account`, `/it/lingua/arrivederci` and `/it/404`, and the home and
Music pages, `/it/` and `/it/music`, translations of the French pages in « tu » with no gender
assumed of the reader (the Italian programme's I6), reviewed by the Italian reviewer agent
(`.claude/agents/lingua-italian-reviewer.md`, I2). The account and code pages stay
French and English, as for Spanish. The privacy policy, the terms and the deletion page are
**courtesy translations**: directly under their title, « Traduzione di cortesia: fa fede la
versione francese » links the French page, which prevails (I13; `CourtesyNotice.astro`,
`frenchOriginal` in the front matter); `test/legal-pages.spec.ts` holds each to its French page's
date of last update and sections, so a French edit is mirrored in Italian in the same pull
request. The Italian home's Lingua card (`italianHomeLinguaCard`) names every language read and
« Pensata per francofoni, anglofoni e ispanofoni… », and opens `/en/lingua`, until a pair glossed
in Italian ships; then the languages read with an Italian gloss and `/it/lingua`.

The English home's Lingua card follows the same rule (`englishHomeLinguaCard`, change
`add-lingua-french-listings`, D9): once a pair glossed in English ships it names the
languages read with an English gloss — "Read the web in Spanish…" with es-en, "…in Spanish or
French…" with fr-en beside it, "…in Spanish, French or Italian…" with it-en beside them (the
Italian programme's change 25; `add-lingua-italian-english-listings`, D1) — and until then it is the paragraph written for French
speakers, « Read the English web… », byte for byte. Its button always opens `/en/lingua`. The
French home's card names the languages read with a French gloss, in `packs.json`'s order —
« Lisez le web en anglais ou en espagnol… » (`frenchHomeLinguaCard`, change
`add-site-lingua-showcase`, D15) — and opens `/lingua`.

**What each studied language's card and levels are** is one table, `STUDIED` in
`src/lib/lingua-text.ts` (change `add-lingua-french-listings`, D7): English's card names no
gender and its levels are CEFR-J's and Octanove's; Spanish's, French's and Italian's cards
name the tense and the gender and their levels are estimated from word frequency — Italian's
entry (change `add-lingua-italian-listings`, D1) inert until it-fr is listed. The Lingua page
appends one sentence to the click card and one to the level card naming, together, the
studied languages of the shipped pairs that have the property, the page's readers' first —
« En espagnol et en français, la carte nomme aussi le temps et le genre », "For Spanish and
French, the levels are estimated…", « En francés y en español… » on `/es/lingua` once fr-es
ships, « En espagnol, en italien et en français… » once it-fr does, "In Spanish, French
and Italian…" on `/en/lingua`, and « En francés, en italiano y en español… » on `/es/lingua` once
it-es ships. One rule orders both: the page's readers' studied languages first, in
`packs.json`'s order, then the other readers' in the site's language order — so Italian, which only
French speakers study, comes before French on the French page and after it on the English one. A
shipped pair whose studied language the table does not describe fails the build. The
scale is named as the extension's interface names it — « CEFR » in French and English, « MCER »
in Spanish (M19).

**The coverage table has two layouts** (change `add-lingua-french-listings`, D8). While every
shipped pair is glossed in one language, one column per pair, named by its studied language —
the markup the fixtures pin. Once pairs of two native languages are listed, one row per pair,
named "<studied> → <native>" in a `<th scope="row">`, the page's readers' first, under a corner
header (« Mots les plus courants » / "Commonest words" / « Palabras más frecuentes ») and one
column per top; that table sits in `.table-scroll` (`global.css`, `overflow-x: auto`), so at a
phone's width the table scrolls in its own box and the page never sideways. Measured with the
six pairs of stage 3: 335 px for 335 at 375 px; at 320 px the tables are 301–327 px in a box of
280, the page 320 px wide.

**Every page names its translations.** `Base.astro` takes `alternates` — the page's
address in each language it exists in, its own included, e.g.
`{ fr: '/confidentialite', en: '/en/privacy', es: '/es/privacidad', it: '/it/privacy' }`; the twins are not
derivable from the path. They drive the header's language switch (every *other* language
the page exists in) and one `hreflang` per alternate (no `x-default`). A page that exists
in one language passes that one alone: no switch, its own `hreflang`. Markdown pages
declare them in their front matter, forwarded by `Legal.astro`, which refuses a page
whose `lang` is not one of the site's languages or that names no alternates; `Base.astro` refuses
any page whose alternates omit its own language. The footer's `FR` / `EN` links are the
locale roots, as before. The French and English pages render as before: the only
markup differences against the previous build are the `hreflang` / switch entries and
`&#39;` in one footer label (« Code d'accès », now an expression Astro escapes).

**Every page names its served address and has a share preview** (change
`add-site-lingua-showcase`, D12, D13). The host answers `/lingua` with a 308 to `/lingua/`, so
`servedUrl` (`src/lib/served-url.ts`) writes the address it serves — `https://cymbra.app` and the
path with its trailing slash — for every `hreflang`, and for the canonical link and `og:url` of
every page that is not `noindex` (a personal page names none); the switch keeps the declared
paths. Every page carries a 1200×630 JPEG `og:image` at its absolute address, its alt text in the
page's language, `og:site_name` and `twitter:card` `summary_large_image`: `Base.astro`'s `image`
prop — the Lingua pages their capture, the Music pages their share preview
(`src/assets/music/<lang>/share.png`, see below), every other page the
brand image, the name « Cymbra » drawn as paths (`src/assets/brand-share.svg`, the one SVG the
build rasterises: `image.dangerouslyProcessSVG` in `astro.config.mjs`). After the build,
`astro.config.mjs` writes `sitemap.xml` from the built pages (`src/lib/sitemap.ts`): every page
without `noindex`, at its canonical address, with the translations it names — a new page enters it
by existing, and an indexable page without a canonical fails the build. `public/robots.txt` allows
every agent and names it; the personal pages are not disallowed, so that a crawler reads their
`noindex`. `test/post-build/head.spec.ts` holds all of it to `dist/`.

**The Lingua page's text goes through `set:html`, not `{expressions}`.** An expression
escapes apostrophes (`'` → `&#39;`) and `&nbsp;`; the French table of
`src/lib/lingua-text.ts` is the page as it was, byte for byte (change
`add-site-lingua-matrix-pages`, D1). The strings are the site's own, nothing from a reader
reaches them, and what comes from the data files is checked before it does:
`src/lib/lingua-pairs.ts` fails the build on a pair key that is not two language codes, a
route that is not a list, a figure that is not a finite number or a pair without one
figure per top; `fill` escapes `&`, `<` and `>` in the values it inserts.

**The Lingua page's tests never read today's pairs as an expectation.** The unit tests
describe the page for committed lists (`test/support/lingua.ts`: today's en-fr and es-fr,
the matrix with es-en and en-es); only the *real files* block of
`test/lingua-pairs.spec.ts` reads `src/data/lingua-coverage.json`, for its structure and
to hold its pairs to `apps/lingua-extension/packs.json`'s. The byte pin has two sides,
both on `test/fixtures/lingua/main.{fr,en}.html` — the `<main>` of `/lingua/` and
`/en/lingua/` as the previous build wrote them, with no community invite —
and on `taken-with.json`, the pairs, figures and routes they were taken with:
`test/astro/lingua-page.spec.ts` renders the pages on those pairs (Container API, the data
files stood in for), always; `test/post-build/lingua.spec.ts` compares the built pages,
blanking the coverage cells once a figure is refreshed and skipping, with a message, once
the shipped pairs or their routes are no longer the fixtures'.

To refresh the fixtures when the page's words move on purpose (a pair ships, a route
changes, a table is edited, the captures' markup moves): `yarn build` with `PUBLIC_DISCORD_URL`
unset, then

```sh
node test/support/refresh-lingua-fixtures.mjs
```

— which writes each page's `<main>` inner HTML to the fixture, its image addresses and script
bodies left aside (`test/support/media.mjs`: the build hashes them, the Container API names them
by their source path) — and copy into `taken-with.json` the `coverage` of
`src/data/lingua-coverage.json` and the `routes` of its pairs in
`apps/lingua-extension/model-manifest.json`. Review the fixtures' diff: it is the page's change. A
figure refreshed by `lingua-pack-update` needs no refresh.

**The Lingua page shows the extension at work** (change `add-site-lingua-showcase`, D10): the hero
capture right under the store buttons (a close-up of the word card below 640 px), the hero note
after it, then « En images » / "See it at work" / « Míralo en acción » — the demo video and five
captures, lazy, each with its width and height and a link to its larger image
(`src/components/Shot.astro`: WebP variants made by the build from the committed WebP sources; AVIF
was measured heavier on these captures and is not served). The captures are the real extension's, in the page's interface
language, made by `yarn capture` in `apps/lingua-extension` (its README, "Captures") into
`src/assets/lingua/<lang>/` and `public/media/lingua/<lang>/demo.mp4`; `src/lib/lingua-media.ts`
reads them, and the build fails on a missing one. Their alt texts and captions are a slot of each
table of `src/lib/lingua-text.ts` (`showcase`), which quote no figure. To refresh them, run
`yarn capture` there and rebuild here. The video (`src/components/DemoVideo.astro`) has no audio
track, a poster, its controls, `preload="none"` and no `autoplay` attribute; a few lines of script
play it, muted, once half of it is on screen, and pause it when it leaves — only when the visitor
does not ask for reduced motion and does not save data.

**The weight budget** of these media and of the site lives in one table at the top of
`test/post-build/media-budget.spec.ts`, run by `yarn check:routes`: each image variant ≤ 250 KB, the
hero's largest ≤ 200 KB, each share image ≤ 300 KB, each poster ≤ 150 KB, each video ≤ 4 MB, all
media ≤ 50 MB (30 until `add-site-italian-locale`, D7: a language's Music media weigh about 7.2 MB, its Lingua set about 3 MB, and a visitor loads only their own page's), no file of 25 MiB or more and fewer than 20,000 files (Cloudflare Pages' limits).

**The store buttons choose the visitor's store** (D11): on the Lingua page only, each button
carries `data-store`, and `src/components/StoreChoice.astro` marks the one of the visitor's browser
primary (`src/lib/store-choice.ts`: Safari on a Mac and anything on an iPhone or an iPad → App
Store; Firefox → Firefox Add-ons, its Android listing on Android, where every other browser gets it
too with a line saying Lingua runs in Firefox there; Chromium browsers on a computer → Chrome Web
Store), reveals that line or the iPhone/iPad one, and stores and sends nothing. Without script the
three buttons are alike, in the same order.

Astro trims the whitespace at a text/element
boundary that falls on a source-line break — on **either** side, so both
`word\n<a>…` and `</a>\nword` lose their space in the build. Keep a sentence
containing inline links on one source line, and check the rendered HTML rather than
the source.

## The Music page's media (change: add-site-music-showcase)

The Music page (fr/en/es/it) shows a video of the app being played and six captures —
the iPad's, or the iPhone's on a window of 820 px or less — in the page's language, and declares a share preview so a link pasted in
a chat shows a picture. None of it is made by hand:

- **Captures and video** come from the Music capture harness (`apps/music/store/`, see
  its README). `yarn sync:music-media` copies them into `src/assets/music/<lang>/` (`yarn sync:music-media it`: one language alone, the others untouched); which
  files, and their alt texts, are declared once in `src/lib/music-media.ts`.
  `test/music-media.spec.ts` fails when a copy differs from its source, when a video is
  over 4 MB or 30 s or has no sound, or when a text is missing in a language. CI's `site`
  filter watches `apps/music/store/**`, so a refreshed capture that was not synced fails
  the pull request.
- **Share previews** (`src/assets/music/<lang>/share.png`) are generated from the staff
  capture by `yarn gen:music-share` (`yarn gen:music-share it` for one language) and committed, and passed as `Base.astro`'s `image`
  prop; `test/post-build/share-preview.spec.ts` checks every Music page's is in the build,
  on an absolute URL, and `head.spec.ts` that it is its own language's, at 1200×630.

## The Music page's look (change: restyle-music-page)

The Music page alone wears the app's colours and fonts, light or dark as the device asks; the
other pages keep the site's dark look. `Base.astro`'s `theme="music"` puts the class `music` on
the `<body>`, and `src/styles/music.css`, imported by `MusicPage.astro`, writes everything under
that class. The two fonts (`src/assets/fonts/`, SIL Open Font License, texts beside them) are the
app's, cut to the four languages' characters with `pyftsubset --layout-features='*'`. Windows and
Linux are the island `MusicDesktopInstall.vue`; `/account` keeps `MusicDownloadsIsland.vue`. The
approved drawing is in `design/site/music/`.

## Routes shipped clients depend on

Some routes here are not the site's to move. A Cymbra Music build already installed
on a device requests the path it was compiled with **for as long as it exists** — a
user on 1.30 will ask for `/cgu/` long after the site has been redesigned twice — and
a store listing field is read by reviewers and users without the site being consulted.
Neither can be updated retroactively.

The rule: a pinned route **may change what it serves, and may not move or disappear**.
Rewriting `/` from the Music landing page into the two-product hub was fine; deleting
`/en/privacy/` would not be. If one ever has to move, the `301` from the old path
ships in the *same* change, in `public/_redirects` — host-side, because a native app
opening an external browser never runs client-side script.

**The list lives in [`src/lib/pinned-routes.ts`](src/lib/pinned-routes.ts)**, with the
consumer pinning each route and where that consumer is declared. It is deliberately
not restated here: two copies drift, and a route list nobody trusts is the failure the
contract exists to prevent. `yarn check:routes` reads that file and asserts every
route survived `yarn build`; `site-check` runs it right after the build step, so a
deletion fails the pull request.

Adding a page does **not** pin it. A route joins the day a client or a listing field
starts requesting it, and the change that creates that consumer is the one that adds it
— `/suppression-compte/`, `/lingua/` and `/es/eliminar-cuenta/` joined with Lingua's
deletion link and its listings' Homepage / Marketing URL. The exception: a path about to be
compiled into a client is pinned ahead of it, from the day the page is published —
`/es/eliminar-cuenta/`, the leaving pages, and `/it/privacy/`, `/it/termini/`,
`/it/elimina-account/` and `/it/lingua/arrivederci/` (change `add-site-italian-locale`, D3).

Why this is worth a gate rather than a note: the site answers an unmatched path with
the **nearest `404.html`**, and until `pin-music-site-url-contract` there was none, so
every unknown path returned the home page with a `200`. A dead `/en/privacy/` would
have served French marketing copy to someone asking for the English privacy policy,
with a status code no uptime check would flag. `src/pages/404.astro`,
`src/pages/en/404.astro`, `src/pages/es/404.astro` and `src/pages/it/404.astro` cover the four
locales — the English, Spanish and Italian ones are copied to `dist/<locale>/404.html` by a small integration in
`astro.config.mjs` (`localised404()`), since Astro only gives the root `404.astro` its
special filename; `yarn check:routes` asserts the four files.

## Account pages (change: add-site-account-pages)

Two pages are **interactive islands** (Astro + Vue, `client:load`), everything
else stays static:

| Page (fr / en) | Island | Talks to |
|---|---|---|
| `/redeem`, `/en/redeem` | `RedeemIsland` — sign-in gate, `?code=` prefill, neutral refusals | `POST /web/plans/redeem` |
| `/account`, `/en/account` | `AccountIsland` — who is signed in (handle, sign-in methods), plan, betas, rights-end date, manage (web portal / store page), sign-out | `GET /web/account/me`, `GET /web/plans/me`, `/portal` |

Nothing is for sale (change: make-music-free): the former `/checkout` pages redirect to
the account page (`public/_redirects`), because Paddle keeps their addresses.

Sign-in (`SignInForm.vue`: email + Google + Apple) and the session come from the
shared **`packages/web-auth`** package (`@cymbra/web-auth`, Yarn `portal:`), the
same code as the back office: audience `web`, access token **in memory only**,
persistence through the backend's HttpOnly refresh cookie (re-minted on mount).
Field names of the plan JSON are the proto's (`src/lib/web-plans.ts`); errors are
mapped to fr/en/es/it copy in `src/lib/plan-view.ts` (`humanError`, `redeemError`) —
never shown raw.

Configuration is build-time `PUBLIC_*` env (`.env.example`): `PUBLIC_API_URL`,
`PUBLIC_GOOGLE_CLIENT_ID` / `PUBLIC_APPLE_CLIENT_ID` (a missing id hides that
button). Backend side: `https://cymbra.app` in
`CYMBRA_WEB_ORIGINS`, `web` in `CYMBRA_ALLOWED_AUDIENCES`, the site origin on the
Google web client and the Apple Services ID. Apple matches Return URLs exactly: the
Services ID lists what `appleReturnUrl` (`src/lib/plan-view.ts`) sends from each page
that mounts the sign-in — the page's path without its locale prefix or trailing slash —
`https://cymbra.app/redeem`, `/account`, `/suppression-compte`, `/delete-account`,
`/eliminar-cuenta` and `/elimina-account`.

The app links to neither page; versions published before make-music-free open
`/account` to manage a web subscription. The site sets no CSP today (a
follow-up with the reverse proxy / `_headers`); Google/Apple sign-in load their SDKs on demand.

## The Lingua leaving page (change: add-lingua-usage-counts)

`/lingua/au-revoir/`, `/en/lingua/goodbye/`, `/es/lingua/adios/` and `/it/lingua/arrivederci/` (`noindex`, pinned):
Chrome and Firefox open the page of Lingua's interface language when the extension is removed
while its anonymous counts are on, with `?b=<browser>&v=<major.minor>` and nothing else. The
island, `LeaveReasonIsland`, asks one question with six fixed answers and no free text. Loading
the page sends nothing to the backend (it is an ordinary page load from Cloudflare Pages); one tap
sends one `POST /web/lingua/leave` `{ reason, browser, version }` (no cookie, no `Authorization`),
disables the answers and thanks the reader whatever the backend answers — a failure is never
shown. A missing or malformed `b`/`v` is sent as `unknown`. State and call:
`src/composables/useLeaveReason.ts`, behind the client seam of `src/lib/lingua-leave.ts`
(`setLinguaLeaveClientForTest`). Without JavaScript the same answers are a plain form
(`leaveFormAction()`, hidden `lang`): the backend counts the answer and sends the browser back to
the page's `#merci` / `#thanks` / `#gracias` / `#grazie` block (`src/components/LeaveThanks.astro`, shown by
`.leave-done:target`). Backend side: `https://cymbra.app` in `CYMBRA_WEB_ORIGINS`, as for the
account pages, and **first** in that list: it is where the plain form is sent back to.

## Deploy

`.github/workflows/site-deploy.yml`: on a `site-vX.Y.Z` tag (release-please) or a
manual dispatch, builds `dist/` and uploads it with wrangler to the Cloudflare
Pages project named by the repo variable `CF_PAGES_SITE_PROJECT` (dormant until
set). CI gate: `.github/workflows/site-check.yml` (`yarn check` + `yarn test` +
`yarn build`) on PRs touching `apps/site/**` or `packages/web-auth/**`.

Deploy order (change `add-site-spanish-locale`): nothing links a Spanish page before it
is live. The site is deployed, and `https://cymbra.app/eliminar-cuenta` registered on the
Services ID, before any release of the extension or of Cymbra ID that links a Spanish
page. Italian (change `add-site-italian-locale`) the same way: the backend (its leaving
thanks, `thanks_path("it")`), then the site, and `https://cymbra.app/elimina-account` on the
Services ID, before the release of the extension's Italian interface (the Italian programme's
change 45) or of Cymbra ID's Italian e-mails (change 43).

Migration note: the old repo's Cloudflare Pages project was connected to
`NEETROF/cymbra-site` directly. Either point that project at this monorepo
(root directory `apps/site`, build `yarn build`, output `dist`) or let the
workflow above deploy with wrangler — then archive the old repo.

## Legal texts

`src/pages/{cgu,confidentialite}.md`, `src/pages/en/{terms,privacy}.md` and
`src/pages/es/{terminos,privacidad}.md` and `src/pages/it/{termini,privacy}.md` are the
published pages; the Spanish ones are translations of the French, reviewed by the owner; the
Italian ones are courtesy translations, reviewed by the Italian reviewer agent, the French
prevailing (see above). The product-specific drafts live in `docs/legal/` at the repo
root; keeping them in one place (a build step or a shared source) is a follow-up.

Each page's `updated` date is printed as its front matter writes it, `dd/mm/yyyy` in every
language: `src/layouts/Legal.astro` does not reformat it, so the English page shows
`08/10/2026` for 8 October 2026.
