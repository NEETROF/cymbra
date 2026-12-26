import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { LANGS, type Lang } from "../../src/lib/i18n";
import { outputFileFor } from "../../src/lib/pinned-routes";

// Run after `yarn build` (see `vitest.build.config.ts`): each locale's deletion page and
// not-found page declare their language on `<html>`, and the deletion page mounts its
// island with that same language in its props — the island's dictionary (`i18n.ts`) is
// keyed on it, so a page saying `es` around an island told `en` would greet a Spanish
// reader in English (change: add-site-spanish-locale). Asserted on the built HTML: the
// layouts are `.astro`, which only the build renders.

const dist = resolve(__dirname, "../../dist");

const DELETION: Record<Lang, string> = {
  fr: "/suppression-compte",
  en: "/en/delete-account",
  es: "/es/eliminar-cuenta",
  it: "/it/elimina-account",
};
// Astro gives the root `404.astro` its special filename; `localised404()` copies the
// others to `dist/<locale>/404.html`, outside `outputFileFor`'s one-directory-per-page rule.
const NOT_FOUND: Record<Lang, string> = { fr: "404.html", en: "en/404.html", es: "es/404.html", it: "it/404.html" };

const read = (file: string) => readFileSync(resolve(dist, file), "utf8");

describe("each locale's pages say their language", () => {
  for (const lang of LANGS) {
    it(`${lang}: the deletion page is <html lang="${lang}"> and mounts its island in ${lang}`, () => {
      const html = read(outputFileFor(DELETION[lang]));
      expect(html).toContain(`<html lang="${lang}"`);
      // One island on the page, the deletion one, with `lang` serialised in its props
      // (`[0, value]` is Astro's encoding of a plain string).
      const islands = [...html.matchAll(/<astro-island [^>]*>/g)].map((m) => m[0]);
      expect(islands, `${DELETION[lang]} islands`).toHaveLength(1);
      expect(islands[0]).toContain("DeleteAccountIsland");
      expect(islands[0]).toContain(`props="{&quot;lang&quot;:[0,&quot;${lang}&quot;]}"`);
    });

    it(`${lang}: the not-found page is <html lang="${lang}">`, () => {
      expect(read(NOT_FOUND[lang])).toContain(`<html lang="${lang}"`);
    });
  }

  // The Lingua leaving page (change: add-lingua-usage-counts, D12): the question in the
  // page's language, its island told the same language, and kept out of search results like
  // the site's other utility pages. The answers are fixed: no field to type in.
  const LEAVING: Record<Lang, string> = {
    fr: "/lingua/au-revoir/",
    en: "/en/lingua/goodbye/",
    es: "/es/lingua/adios/",
    it: "/it/lingua/arrivederci/",
  };
  const QUESTION: Record<Lang, string> = {
    fr: "Pourquoi quittez-vous Cymbra Lingua ?",
    en: "Why are you leaving Cymbra Lingua?",
    es: "¿Por qué dejas Cymbra Lingua?",
    it: "Perché lasci Cymbra Lingua?",
  };
  /** The block the plain form is sent back to (`thanks_path` in backend/server/src/web_lingua.rs). */
  const THANKS: Record<Lang, string> = { fr: "merci", en: "thanks", es: "gracias", it: "grazie" };
  for (const lang of LANGS) {
    it(`${lang}: the leaving page asks its question in ${lang}, with six answers and no field`, () => {
      const html = read(outputFileFor(LEAVING[lang]));
      expect(html).toContain(`<html lang="${lang}"`);
      expect(html).toContain('<meta name="robots" content="noindex">');
      expect(html).toContain(`<h1>${QUESTION[lang]}</h1>`);
      const islands = [...html.matchAll(/<astro-island [^>]*>/g)].map((m) => m[0]);
      expect(islands, `${LEAVING[lang]} islands`).toHaveLength(1);
      expect(islands[0]).toContain("LeaveReasonIsland");
      expect(islands[0]).toContain(`&quot;lang&quot;:[0,&quot;${lang}&quot;]`);
      // Rendered as a plain form, so the answers work without JavaScript (review of #958).
      expect([...html.matchAll(/<button type="submit" name="reason" value="([a-z_]+)"/g)].map((m) => m[1])).toEqual([
        "not_using",
        "highlighting",
        "missing_language",
        "slow",
        "unclear",
        "other",
      ]);
      expect(html).toMatch(/<form method="post" action="[^"]+\/web\/lingua\/leave"/);
      // No field to type in: the only input is the page's language, hidden.
      expect(html).not.toMatch(/<textarea\b/);
      expect([...html.matchAll(/<input\b[^>]*\bname=[^>]*>/g)].map((m) => m[0])).toEqual([
        `<input type="hidden" name="lang" value="${lang}">`,
      ]);
      // The thanks the plain form is sent back to, hidden until targeted.
      expect(html).toContain(`<section id="${THANKS[lang]}" class="card leave-done" role="status">`);
    });
  }

  // The Spanish home and Music pages (change: extend-site-spanish-locale, D1): static
  // And the Italian ones (change: add-site-italian-locale, D4). They mount no island, but for
  // the Music page's desktop downloads (change: add-music-download-page), whose server render
  // is already the fallback.
  for (const lang of ["es", "it"]) {
    it(`${lang}: /${lang}/ is <html lang="${lang}"> and mounts no island`, () => {
      const html = read(outputFileFor(`/${lang}/`));
      expect(html).toContain(`<html lang="${lang}"`);
      expect(html).not.toContain("<astro-island");
    });
    it(`${lang}: /${lang}/music is <html lang="${lang}"> and mounts only the desktop downloads island`, () => {
      const html = read(outputFileFor(`/${lang}/music`));
      expect(html).toContain(`<html lang="${lang}"`);
      expect([...html.matchAll(/<astro-island\b[^>]*component-url="([^"]+)"/g)]).toHaveLength(1);
      expect(html).toContain('href="https://github.com/NEETROF/cymbra/releases"');
    });
  }
});
