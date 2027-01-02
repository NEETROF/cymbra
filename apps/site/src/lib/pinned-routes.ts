// The routes cymbra.app must keep serving, and who pins each one.
//
// This file is the SINGLE source (change: pin-music-site-url-contract). The build
// gate (`yarn check:routes`) reads it, and `README.md` points at it instead of
// restating the list — two copies would drift, and a route list nobody trusts is
// the failure this contract exists to prevent.
//
// The obligation comes from the consumers, not from the site. A Music build already
// installed on a device requests the path it was compiled with for as long as it
// exists: a user on 1.30 will ask for `/cgu/` long after the site is redesigned. A
// store listing field is read by reviewers and users without the site being
// consulted. Neither can be updated retroactively.
//
// A pinned route MAY change what it serves; it may NOT move or disappear. If one
// ever has to move, the redirect from the old path ships in the same change
// (`public/_redirects` — host-side, because a native app opening an external
// browser never runs client-side script).
//
// Adding a page does NOT pin it. A route joins this list on the day a shipped
// client or a store listing field starts pointing at it — which is the only moment
// anyone knows the pin exists. One exception: a path is pinned AHEAD of a client about
// to compile it, from the day the page is published, so that `check:routes` refuses a
// build that drops it before that client ships — as `/es/eliminar-cuenta/`, the leaving
// pages and the four Italian pages below were (change: add-site-italian-locale, D3).

export interface PinnedRoute {
  /** The path as the consumer requests it. */
  path: string;
  /** What breaks if it stops resolving. */
  pinnedBy: string;
  /** Where that consumer is declared, so the claim is checkable. */
  source: string;
  /** The page that replaced this one, through a line of `public/_redirects`. */
  redirectTo?: string;
}

export const PINNED_ROUTES: PinnedRoute[] = [
  // Compiled into shipped Music binaries — the ones that can never be fixed.
  { path: "/cgu/", pinnedBy: "Music — Terms of Service, fr locale", source: "apps/music/lib/services/legal_links.dart" },
  { path: "/confidentialite/", pinnedBy: "Music — Privacy Policy, fr locale; and the fr privacy URL of both listings", source: "apps/music/lib/services/legal_links.dart" },
  { path: "/en/terms/", pinnedBy: "Music — Terms of Service, every other locale", source: "apps/music/lib/services/legal_links.dart" },
  { path: "/en/privacy/", pinnedBy: "Music — Privacy Policy, every other locale; and the en/it/es privacy URL of both listings", source: "apps/music/lib/services/legal_links.dart" },
  { path: "/account", pinnedBy: "Music — managing a web subscription", source: "Music builds published before make-music-free (their subscription screen)" },

  // The former web checkout. Nothing is sold any more (change: make-music-free), but
  // Paddle keeps these addresses for the payments it already took: both send to the
  // account page, where a running web subscription is managed.
  { path: "/checkout", pinnedBy: "Paddle checkout page", source: "Paddle's default payment link (apps/music/store/SUBSCRIPTIONS.md)", redirectTo: "/account" },
  { path: "/checkout/done", pinnedBy: "Paddle return URL after payment", source: "apps/music/store/SUBSCRIPTIONS.md", redirectTo: "/account" },

  // Handed out as links; an access code that 404s is a support ticket.
  { path: "/redeem", pinnedBy: "Access-code links given to users", source: "apps/music/store/SUBSCRIPTIONS.md" },

  // Store console fields. Editing these is a listing change, not a build.
  { path: "/support/", pinnedBy: "App Store Connect support URL, fr", source: "App Store Connect — per platform × locale" },
  { path: "/en/support/", pinnedBy: "App Store Connect support URL, en/it/es", source: "App Store Connect — per platform × locale" },
  { path: "/en/delete-account/", pinnedBy: "Play data-deletion URL, and Apple's account-deletion requirement; and Lingua's deletion link for the English interface, and for a browser in a language the site has no deletion page in (French, Spanish and Italian each have theirs since enable-lingua-italian-speakers)", source: "Play Console — app content; apps/lingua-extension/src/account/locale.ts — `deleteAccountUrl` (re-exported by src/account/flow.ts)" },
  { path: "/music/", pinnedBy: "Marketing URL (ASC) / Website (Play), fr", source: "App Store Connect + Play Console" },
  { path: "/en/music/", pinnedBy: "Marketing URL (ASC) / Website (Play), en/it/es", source: "App Store Connect + Play Console" },
  { path: "/es/soporte/", pinnedBy: "App Store Connect support URL, es, from the redesigned app on", source: "apps/music/store/copy/es.md" },
  { path: "/it/assistenza/", pinnedBy: "App Store Connect support URL, it, from the redesigned app on", source: "apps/music/store/copy/it.md" },
  { path: "/es/music/", pinnedBy: "Marketing URL (ASC) / Website (Play), es, from the redesigned app on", source: "apps/music/store/copy/es.md" },
  { path: "/it/music/", pinnedBy: "Marketing URL (ASC) / Website (Play), it, from the redesigned app on", source: "apps/music/store/copy/it.md" },

  // Compiled into shipped Lingua builds and their listings' fields (change:
  // add-site-spanish-locale). The extension opens the deletion page of the reader's
  // interface language; the listings' Homepage / Marketing URL is the Lingua page.
  { path: "/suppression-compte/", pinnedBy: "Lingua — deletion link, French interface; and the App Review notes", source: "apps/lingua-extension/src/account/locale.ts — `deleteAccountUrl` (re-exported by src/account/flow.ts); apps/lingua-apple/STORE-LISTING.md" },
  { path: "/es/eliminar-cuenta/", pinnedBy: "Lingua — deletion link, Spanish interface", source: "apps/lingua-extension/src/account/locale.ts — `deleteAccountUrl`, where localise-lingua-account-onboarding (change 17) moves it and keys it on the interface language" },
  { path: "/lingua/", pinnedBy: "Lingua — Homepage of the Chrome Web Store and AMO listings, Marketing URL (ASC)", source: "apps/lingua-extension/STORE-LISTING.md; apps/lingua-apple/STORE-LISTING.md" },

  // The leaving page each interface language registers as its uninstall address (change:
  // add-lingua-usage-counts, D12). Chrome and Firefox open it after the extension is gone,
  // so no update can ever change the path an installed build asks for.
  { path: "/lingua/au-revoir/", pinnedBy: "Lingua — uninstall page, compiled into Chromium and Firefox builds (French interface)", source: "apps/lingua-extension/src/usage/counts.ts — `LEAVING_PAGES`, registered by `setUninstallURL` (add-lingua-usage-counts, D12)" },
  { path: "/en/lingua/goodbye/", pinnedBy: "Lingua — uninstall page, compiled into Chromium and Firefox builds (English interface)", source: "apps/lingua-extension/src/usage/counts.ts — `LEAVING_PAGES`, registered by `setUninstallURL` (add-lingua-usage-counts, D12)" },
  { path: "/es/lingua/adios/", pinnedBy: "Lingua — uninstall page, compiled into Chromium and Firefox builds (Spanish interface)", source: "apps/lingua-extension/src/usage/counts.ts — `LEAVING_PAGES`, registered by `setUninstallURL` (add-lingua-usage-counts, D12)" },

  // The Italian pages, pinned ahead of the clients that compile them (change:
  // add-site-italian-locale, D3): the extension's Italian interface (change 45 of the
  // Italian programme, enable-lingua-italian-speakers) and Cymbra ID's Italian e-mails
  // (change 43). The Italian Lingua page is the it-IT App Store listing's Marketing URL
  // (add-lingua-italian-audience-listings, change 46), pinned with the build that lists en-it.
  { path: "/it/lingua/", pinnedBy: "Lingua — Marketing URL of the it-IT App Store listing (change 46)", source: "apps/lingua-apple/STORE-LISTING.md" },
  { path: "/it/termini/", pinnedBy: "Cymbra ID e-mail footer, it (change 43)", source: "backend/platform/src/email_template/mod.rs" },
  { path: "/it/privacy/", pinnedBy: "Cymbra ID e-mail footer, it (change 43); Lingua — privacy link, Italian interface (change 45)", source: "backend/platform/src/email_template/mod.rs; apps/lingua-extension/src/translate/online.ts — `PRIVACY_POLICY_URLS`" },
  { path: "/it/elimina-account/", pinnedBy: "Lingua — deletion link, Italian interface (change 45)", source: "apps/lingua-extension/src/account/locale.ts — `deleteAccountUrl`" },
  { path: "/it/lingua/arrivederci/", pinnedBy: "Lingua — uninstall page, compiled into Chromium and Firefox builds (Italian interface, change 45)", source: "apps/lingua-extension/src/usage/counts.ts — `LEAVING_PAGES`, registered by `setUninstallURL` (add-lingua-usage-counts, D12)" },

  // Rendered into Cymbra ID e-mails (change: localise-cymbra-id-email-legal-links).
  // An e-mail already sent keeps the links it was rendered with, like a shipped
  // build: a Spanish recipient may open these months later.
  { path: "/es/terminos/", pinnedBy: "Cymbra ID e-mail footer, es", source: "backend/platform/src/email_template/mod.rs" },
  { path: "/es/privacidad/", pinnedBy: "Cymbra ID e-mail footer, es", source: "backend/platform/src/email_template/mod.rs" },

  // The locale roots. Entry point for everything else, and the previous value of
  // the listings' website field.
  { path: "/", pinnedBy: "Locale root — entry point for every other surface", source: "cymbra.app" },
  { path: "/en/", pinnedBy: "Locale root — entry point for every other surface", source: "cymbra.app" },
];

/**
 * The file an Astro static build is expected to produce for [path].
 *
 * Astro writes one directory per page with an `index.html` inside, so `/cgu/` and
 * `/account` (which consumers request without the trailing slash) both land on
 * `<dir>/index.html`; the site root is `index.html`.
 */
export function outputFileFor(path: string): string {
  const trimmed = path.replace(/^\/+/, "").replace(/\/+$/, "");
  return trimmed.length ? `${trimmed}/index.html` : "index.html";
}
