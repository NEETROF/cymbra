// Generates the share preview of each Music page (change: add-site-music-showcase, D5):
// `yarn gen:music-share` (`yarn gen:music-share it` for one language). A 1200×630 image per language — the page's headline over
// the iPad staff capture, in the app's light colours and fonts — written to `src/assets/music/<lang>/share.png`
// and committed, so the build stays a pure copy. Vite gives the built file a content
// hash, so a new image is a new URL and no chat app keeps showing the old one.

import { mkdirSync, mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { LANGS, isLang, type Lang } from "../src/lib/i18n.ts";
import {
  CAPTURE_SOURCES,
  MEDIA_DIR,
  SHARE_COPY,
  SHARE_FILE,
  SHARE_HEIGHT,
  SHARE_WIDTH,
} from "../src/lib/music-media.ts";

const site = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const store = resolve(site, "../music/store");
const W = SHARE_WIDTH;
const H = SHARE_HEIGHT;
/** The app's own fonts, read from the app: the page's woff2 are for browsers. */
const fonts = resolve(site, "../music/assets/fonts");
// Named to fontconfig before sharp loads it: its own `fontfile` is ignored where there is no
// fontconfig setup (macOS), and the text would silently fall back to another font.
const fontconfig = resolve(mkdtempSync(resolve(tmpdir(), "music-share-")), "fonts.conf");
writeFileSync(fontconfig, `<fontconfig><dir>${fonts}</dir><cachedir>${dirname(fontconfig)}</cachedir></fontconfig>`);
process.env.FONTCONFIG_FILE = fontconfig;
process.env.PANGOCAIRO_BACKEND = "fontconfig";
const { default: sharp } = await import("sharp");
const MARGIN = 64;

const escape = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

/** One line or paragraph of text as an image, in one of the app's fonts. */
async function text(words: string, font: { name: string; weight: number; px: number; color: string }) {
  const { name, weight, px, color } = font;
  const { data, info } = await sharp({
    text: {
      // 72 dpi: one point is one pixel. Pango's sizes are in 1024ths of a point.
      text: `<span foreground="${color}" font_weight="${weight}" size="${px * 1024}">${escape(words)}</span>`,
      font: name,
      width: 940, // no word alone on the headline's second line
      dpi: 72,
      rgba: true,
    },
  })
    .png()
    .toBuffer({ resolveWithObject: true });
  return { input: data, height: info.height };
}

/** The part of the staff capture (2752×2064) on the score's paper, both staves in its middle. */
const PAPER = { left: 44, top: 430, width: 2664 };

// The languages to make, every one by default: `yarn gen:music-share it` makes Italian's
// files alone, so that adding a language moves none of the others' (change:
// add-site-italian-locale, D4).
const asked = process.argv.slice(2);
for (const arg of asked) {
  if (!isLang(arg)) throw new Error(`not a site language: ${arg} (one of ${LANGS.join(", ")})`);
}
const langs: readonly Lang[] = asked.length ? (asked as Lang[]) : LANGS;

for (const lang of langs) {
  const { headline, sub } = SHARE_COPY[lang];
  const capture = resolve(store, CAPTURE_SOURCES.tablet, lang, "03_staff.png");
  const out = resolve(site, MEDIA_DIR, lang, SHARE_FILE);
  mkdirSync(dirname(out), { recursive: true });
  const title = await text(headline, { name: "Bricolage Grotesque", weight: 800, px: 58, color: "#1d1726" });
  const line = await text(sub, { name: "Instrument Sans", weight: 500, px: 28, color: "#5d5369" });
  const subTop = 52 + title.height + 18;
  const bandTop = subTop + line.height + 40;
  const bandHeight = H - bandTop;
  const band = await sharp(capture)
    .extract({ ...PAPER, height: Math.round((bandHeight * PAPER.width) / W) })
    .resize({ width: W, height: bandHeight, fit: "fill" })
    .toBuffer();
  await sharp({ create: { width: W, height: H, channels: 3, background: "#e8e4ee" } })
    .composite([
      { input: title.input, left: MARGIN, top: 52 },
      { input: line.input, left: MARGIN, top: subTop },
      { input: band, left: 0, top: bandTop },
    ])
    .png({ compressionLevel: 9, palette: true })
    .toFile(out);
  console.log(`${lang}: ${out}`);
}
