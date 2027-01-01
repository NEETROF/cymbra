import { experimental_AstroContainer as AstroContainer } from "astro/container";
import { beforeAll, describe, expect, it } from "vitest";
import { LANGS } from "../../src/lib/i18n";
import { SHOTS, type ShotKey, VIDEO_COPY } from "../../src/lib/music-media";
import { MUSIC_TEXT } from "../../src/lib/music-text";
import MusicShot from "../../src/components/MusicShot.astro";
import MusicShowcase from "../../src/components/MusicShowcase.astro";

// The Music page's video, captures and words, as the build renders them (changes:
// add-site-music-showcase, restyle-music-page; spec site-music-page).

/** The few entities Astro writes in text and attributes. */
const decode = (s: string) =>
  s.replace(/&#39;|&#x27;/g, "'").replace(/&quot;/g, '"').replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&");

let container: AstroContainer;
beforeAll(async () => {
  container = await AstroContainer.create();
});

describe("MusicShowcase", () => {
  for (const lang of LANGS) {
    it(`${lang}: the video starts silent, off the first render, with a sound button in ${lang}`, async () => {
      const html = await container.renderToString(MusicShowcase, { props: { lang } });
      const video = html.match(/<video[^>]*>/)?.[0] ?? "";
      for (const attr of ["muted", "loop", "playsinline", 'preload="none"', "poster="]) {
        expect(video, attr).toContain(attr);
      }
      expect(video).not.toContain("autoplay");
      expect(html).toMatch(new RegExp(`<source src="[^"]*showcase[^"]*\\.mp4" type="video/mp4"`));
      expect(html).toContain(`data-listen="${VIDEO_COPY[lang].listen}"`);
      expect(html).toContain(`data-mute="${VIDEO_COPY[lang].mute}"`);
    });
  }
});

describe("MusicShot", () => {
  for (const lang of LANGS) {
    it(`${lang}: each capture is described, lazy, sized, and the iPhone's on a narrow window`, async () => {
      for (const shot of Object.keys(SHOTS) as ShotKey[]) {
        const html = decodeURIComponent(await container.renderToString(MusicShot, { props: { lang, shot, sizes: "50vw" } }));
        const img = html.match(/<img [^>]*>/)?.[0] ?? "";
        expect(decode(img.match(/alt="([^"]*)"/)?.[1] ?? "")).toBe(SHOTS[shot].alt[lang]);
        expect(img).toContain('loading="lazy"');
        expect(img).toMatch(/width="\d+" height="\d+"/);
        const sources = [...html.matchAll(/<source [^>]*>/g)].map((m) => m[0]);
        expect(sources.map((s) => s.includes('media="(max-width: 820px)"'))).toEqual([true, true, false, false]);
        expect(html).toContain("image/avif");
        expect(sources[0]).toContain("/phone/");
        expect(sources[2]).toContain("/tablet/");
        // Only this language's files.
        for (const other of LANGS.filter((l) => l !== lang)) expect(html).not.toContain(`/music/${other}/`);
      }
    });
  }
});

describe("MUSIC_TEXT", () => {
  it("says something everywhere, in every language, and never names a plan", () => {
    const words = (v: unknown): string[] => (typeof v === "string" ? [v] : Object.values(v as object).flatMap(words));
    for (const lang of LANGS) {
      const all = words(MUSIC_TEXT[lang]);
      for (const w of all) expect(w.trim()).not.toBe("");
      expect(all.join(" ")).not.toMatch(/premium|abonnement|subscri|suscripci|abbonament/i);
    }
  });
});
