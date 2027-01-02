import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { PINNED_ROUTES, outputFileFor } from "../../src/lib/pinned-routes";

// Run after `yarn build` (see `vitest.build.config.ts`): a route a shipped client or
// a store listing points at must have survived the build. Deleting one of those pages
// fails the pull request here instead of being discovered in production — where the
// host answers `200` with the fallback page and nothing looks wrong.

const dist = resolve(__dirname, "../../dist");

describe("pinned routes survive the build", () => {
  it("has a build to check", () => {
    expect(
      existsSync(dist),
      "dist/ is missing — run `yarn build` before `yarn check:routes`",
    ).toBe(true);
  });

  it("produces a page for every pinned route", () => {
    // Report every missing route at once: fixing them one CI run at a time is how a
    // gate becomes something people route around.
    const missing = PINNED_ROUTES.filter((r) => !r.redirectTo).filter(
      (r) => !existsSync(resolve(dist, outputFileFor(r.path))),
    ).map((r) => `${r.path} → dist/${outputFileFor(r.path)} (pinned by ${r.pinnedBy})`);

    expect(missing, `pinned routes missing from the build:\n  ${missing.join("\n  ")}`).toEqual([]);
  });

  it("redirects every pinned route whose page is gone, to a page that exists", () => {
    const rules = readFileSync(resolve(dist, "_redirects"), "utf8")
      .split("\n")
      .filter((line) => line.startsWith("/"))
      .map((line) => line.split(/\s+/));
    for (const { path, redirectTo } of PINNED_ROUTES) {
      if (!redirectTo) continue;
      // Asked with and without the trailing slash; a page left in place would win.
      for (const from of [path, `${path}/`]) {
        expect(rules, from).toContainEqual([from, redirectTo, "301"]);
      }
      expect(existsSync(resolve(dist, outputFileFor(path))), path).toBe(false);
    }
    for (const [from, to] of rules) {
      if (to.startsWith("https://")) continue;
      expect(existsSync(resolve(dist, outputFileFor(to))), `${from} → ${to}`).toBe(true);
    }
  });

  it("sends the community address to a Discord invitation, not for good", () => {
    // Music opens `cymbra.app/discord` and can't be changed once installed. The
    // invitation can: a 302 keeps browsers from remembering the old one.
    const rules = readFileSync(resolve(dist, "_redirects"), "utf8")
      .split("\n")
      .map((line) => line.split(/\s+/));
    for (const from of ["/discord", "/discord/"]) {
      const rule = rules.find(([path]) => path === from);
      expect(rule?.[1], from).toMatch(/^https:\/\/discord\.gg\/\w+$/);
      expect(rule?.[2], from).toBe("302");
    }
  });

  it("ships a not-found page in each locale", () => {
    // Cloudflare Pages serves the nearest `404.html` up the requested path. Without
    // the English (Spanish, Italian) one, an unmatched `/en/...` (`/es/...`, `/it/...`)
    // answers in French;
    // without any, the host falls back to the home page with a 200 and the breakage is
    // invisible.
    for (const file of ["404.html", "en/404.html", "es/404.html", "it/404.html"]) {
      expect(existsSync(resolve(dist, file)), `dist/${file} is missing`).toBe(true);
    }
  });

  it("maps a route to the file Astro writes for it", () => {
    expect(outputFileFor("/")).toBe("index.html");
    expect(outputFileFor("/en/")).toBe("en/index.html");
    expect(outputFileFor("/account")).toBe("account/index.html");
    expect(outputFileFor("/en/account")).toBe("en/account/index.html");
  });
});
