import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";

// The layout's light / dark script (change: add-site-theme-switch), run in jsdom as the page runs it.

const layout = readFileSync(resolve(__dirname, "../src/layouts/Base.astro"), "utf8");
const script = layout.match(/<script is:inline>([\s\S]*?)<\/script>/)![1];

const root = document.documentElement;
let page = new AbortController();

/** Loads a page on a device that asks for light or dark; `change` turns the device's setting. */
function load(asksLight: boolean) {
  page.abort();
  page = new AbortController();
  const device = { matches: asksLight, listeners: [] as (() => void)[] };
  vi.stubGlobal("matchMedia", () => ({
    get matches() { return device.matches; },
    addEventListener: (_: string, listener: () => void) => device.listeners.push(listener),
  }));
  document.body.innerHTML = '<button class="theme-switch"><svg></svg></button><p></p>';
  const { signal } = page;
  const listen = (type: string, listener: EventListener) => window.addEventListener(type, listener, { signal });
  new Function("addEventListener", script)(listen);
  return (light: boolean) => {
    device.matches = light;
    device.listeners.forEach((listener) => listener());
  };
}
const click = (selector: string) => document.querySelector(selector)!.dispatchEvent(new MouseEvent("click", { bubbles: true }));

afterEach(() => {
  page.abort();
  localStorage.clear();
  delete root.dataset.theme;
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

describe("the site's look", () => {
  it("follows the device, and its changes, while the reader picked none", () => {
    const change = load(true);
    expect(root.dataset.theme).toBe("light");
    change(false);
    expect(root.dataset.theme).toBe("dark");
  });

  it("keeps the reader's pick on the next page, whatever the device asks", () => {
    load(true);
    click(".theme-switch svg");
    expect(root.dataset.theme).toBe("dark");
    const change = load(true);
    expect(root.dataset.theme).toBe("dark");
    change(true);
    expect(root.dataset.theme).toBe("dark");
    click(".theme-switch");
    expect(root.dataset.theme).toBe("light");
  });

  it("changes nothing on a click elsewhere, nor on a kept value it does not know", () => {
    localStorage.setItem("cymbra-theme", "sepia");
    load(false);
    click("p");
    expect(root.dataset.theme).toBe("dark");
    expect(localStorage.getItem("cymbra-theme")).toBe("sepia");
  });

  it("still switches the page when the browser keeps nothing", () => {
    const refuse = () => { throw new Error("refused"); };
    vi.spyOn(Storage.prototype, "getItem").mockImplementation(refuse);
    vi.spyOn(Storage.prototype, "setItem").mockImplementation(refuse);
    load(false);
    click(".theme-switch");
    expect(root.dataset.theme).toBe("light");
  });
});
