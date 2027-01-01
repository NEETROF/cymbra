import { describe, expect, it } from "vitest";
import { LANGS } from "../src/lib/i18n";
import {
  LINGUA_APP_STORE,
  LINGUA_CHROME_WEB_STORE,
  LINGUA_FIREFOX_ADDONS,
  LINGUA_FIREFOX_ANDROID,
  linguaStores,
  musicAppStores,
  MUSIC_DESKTOP_DOWNLOADS,
  MUSIC_APP_STORE,
  MUSIC_GOOGLE_PLAY,
} from "../src/lib/stores";

describe("store links", () => {
  it("points Music at the published listings", () => {
    const links = musicAppStores();
    expect(links.every((l) => l.live)).toBe(true);
    expect(links.map((l) => l.href)).toEqual([MUSIC_APP_STORE, MUSIC_GOOGLE_PLAY]);
    // The App Store record covers the three Apple platforms: one link, one label.
    expect(links[0].label).toContain("iOS");
    expect(links[0].label).toContain("macOS");
  });

  it("names each language's desktop downloads on its own Music page (change: add-music-download-page)", () => {
    expect(MUSIC_DESKTOP_DOWNLOADS).toEqual({ fr: "/music#telecharger", en: "/en/music#download", es: "/es/music#descargar", it: "/it/music#scarica" });
  });

  it("labels the channels in each site language", () => {
    // The Spanish labels (change: add-site-lingua-matrix-pages); the store names do not move.
    expect(linguaStores("es").map((l) => l.label)).toEqual(["Chrome", "Firefox (escritorio y Android)", "Safari (iPhone, iPad, Mac)"]);
    expect(linguaStores("fr")[1].label).toBe("Firefox (ordinateur et Android)");
    expect(linguaStores("en")[1].label).toBe("Firefox (desktop and Android)");
    // The Italian labels (change: add-site-italian-locale).
    expect(linguaStores("it").map((l) => l.label)).toEqual(["Chrome", "Firefox (computer e Android)", "Safari (iPhone, iPad, Mac)"]);
  });

  it("points Lingua at its three published listings, Safari's App Store record among them", () => {
    const links = linguaStores("fr");
    expect(links.every((l) => l.live)).toBe(true);
    expect(links.map((l) => l.href)).toEqual([LINGUA_CHROME_WEB_STORE, LINGUA_FIREFOX_ADDONS, LINGUA_APP_STORE]);
    expect(links[2].label).toContain("Safari");
  });

  it("names Firefox for Android, and says each Lingua button's store for the page's choice (change: add-site-lingua-showcase, D11)", () => {
    for (const lang of LANGS) {
      const links = linguaStores(lang);
      expect(links.map((l) => l.store)).toEqual(["chrome", "firefox", "safari"]);
      expect(links[1].label).toContain("Android");
      expect(links[1].androidHref).toBe(LINGUA_FIREFOX_ANDROID);
    }
    // Music's buttons choose nothing.
    expect(musicAppStores().every((l) => l.store === undefined && l.androidHref === undefined)).toBe(true);
  });
});
