import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { createPinia, setActivePinia } from "pinia";
import {
  type NewSoundFont,
  setRegeneratePreviewForTest,
  setUploadForTest,
  SOUNDFONTS_PAGE_SIZE,
  useSoundFontsStore,
} from "@/stores/soundfonts";
import { SoundFontUploadError } from "@/lib/errors";
import { setSoundFontForTest } from "@/lib/audio/soundfont";
import { Code, ConnectError } from "@connectrpc/connect";
import { setClientsForTest } from "@/lib/api";
import { makeFakeClients } from "./fakes";

interface SfState {
  list: unknown[];
  adminListCalls: number;
  updateCalls: unknown[];
  deleteCalls: unknown[];
  moderationCalls: unknown[];
  pricingCalls: unknown[];
}

/** Patch the fake `score` client with the SoundFont admin RPCs, recording calls. */
function withSoundfonts(clients: ReturnType<typeof makeFakeClients>["clients"], initial: unknown[] = []): SfState {
  const state: SfState = {
    list: [...initial],
    adminListCalls: 0,
    updateCalls: [],
    deleteCalls: [],
    moderationCalls: [],
    pricingCalls: [],
  };
  const score = clients.score as unknown as Record<string, (req: unknown) => Promise<unknown>>;
  score.adminListSoundFonts = async (req: unknown) => {
    state.adminListCalls++;
    const r = (req ?? {}) as { limit?: number; offset?: number; moderationStatus?: string };
    const status = r.moderationStatus ?? "";
    const filtered = status
      ? state.list.filter((f) => (((f as Record<string, unknown>).moderationStatus as string) || "pending") === status)
      : state.list;
    const offset = r.offset ?? 0;
    const limit = r.limit && r.limit > 0 ? r.limit : filtered.length;
    const page = filtered.slice(offset, offset + limit);
    const by = (s: string) =>
      state.list.filter((f) => (((f as Record<string, unknown>).moderationStatus as string) || "pending") === s).length;
    return {
      soundfonts: page,
      total: filtered.length,
      nextOffset: offset + page.length,
      totalCount: state.list.length,
      pendingCount: by("pending"),
      acceptedCount: by("accepted"),
      rejectedCount: by("rejected"),
    };
  };
  score.setSoundFontModerationStatus = async (req: unknown) => {
    state.moderationCalls.push(req);
    return {};
  };
  score.updateSoundFont = async (req: unknown) => {
    state.updateCalls.push(req);
    return {};
  };
  score.deleteSoundFont = async (req: unknown) => {
    state.deleteCalls.push(req);
    return {};
  };
  score.setSoundFontPricing = async (req: unknown) => {
    state.pricingCalls.push(req);
    return {};
  };
  return state;
}

function row(id: string, extra: Record<string, unknown> = {}) {
  return {
    id,
    label: id,
    objectKey: `${id}.sf2`,
    instrument: "piano",
    license: "CC0-1.0",
    attribution: "",
    sizeBytes: 0n,
    hasObject: true,
    ...extra,
  };
}

const file = new File([new Uint8Array([1, 2, 3])], "ydp.sf2");

describe("soundfonts store", () => {
  beforeEach(() => {
    setActivePinia(createPinia());
    setUploadForTest(async () => {}); // default no-op upload; overridden per test
    setRegeneratePreviewForTest(async () => {}); // default no-op; overridden per test
    setSoundFontForTest(null); // empty the shared font-bytes cache between cases
  });

  it("lists the admin catalog into a success state", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("upright-piano-kw")]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    await store.list();

    expect(sf.adminListCalls).toBe(1);
    expect(store.catalog.status).toBe("success");
    if (store.catalog.status === "success") expect(store.catalog.data).toHaveLength(1);
  });

  it("paginates the admin listing and tracks the total", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(
      clients,
      Array.from({ length: 30 }, (_, i) => row(`f${String(i).padStart(2, "0")}`)),
    );
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    await store.list({ status: "", offset: 0 });
    expect(store.total).toBe(30);
    if (store.catalog.status === "success") {
      expect(store.catalog.data).toHaveLength(SOUNDFONTS_PAGE_SIZE);
    }

    // Next page: only the remainder.
    await store.list({ offset: SOUNDFONTS_PAGE_SIZE });
    expect(store.offset).toBe(SOUNDFONTS_PAGE_SIZE);
    if (store.catalog.status === "success") {
      expect(store.catalog.data).toHaveLength(30 - SOUNDFONTS_PAGE_SIZE);
    }
  });

  it("passes the status filter to the server and resets the page", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients, [row("a", { moderationStatus: "accepted" }), row("b", { moderationStatus: "pending" })]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    await store.list({ status: "pending", offset: 0 });
    expect(store.total).toBe(1);
    if (store.catalog.status === "success") {
      expect(store.catalog.data.map((f) => f.id)).toEqual(["b"]);
    }
    // The KPI counts stay catalog-wide, not scoped to the pending filter.
    expect(store.counts).toEqual({ total: 2, pending: 1, accepted: 1, rejected: 0 });
  });

  it("adds a font via the upload seam then re-lists", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients);
    setClientsForTest(clients);
    const uploaded: NewSoundFont[] = [];
    setUploadForTest(async (font) => {
      uploaded.push(font);
      sf.list = [row(font.id, { label: font.label })]; // the re-list now returns it
    });
    const store = useSoundFontsStore();

    const outcome = await store.add({
      id: "ydp-grand",
      label: "YDP Grand",
      license: "CC-BY 3.0",
      attribution: "Roberto",
      instrument: "piano",
      model: "",
      file,
    });

    expect(outcome.status).toBe("success");
    expect(uploaded).toHaveLength(1);
    expect(uploaded[0].id).toBe("ydp-grand");
    // Re-listed after a successful add.
    expect(sf.adminListCalls).toBe(1);
    expect(store.catalog.status).toBe("success");
    if (store.catalog.status === "success") expect(store.catalog.data[0].id).toBe("ydp-grand");
  });

  it("edits metadata via updateSoundFont then re-lists", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand")]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.update({
      id: "ydp-grand",
      label: "YDP (edited)",
      license: "CC-BY 3.0",
      attribution: "Roberto",
      model: "grand",
    });

    expect(outcome.status).toBe("success");
    expect(sf.updateCalls).toEqual([
      { id: "ydp-grand", label: "YDP (edited)", license: "CC-BY 3.0", attribution: "Roberto", model: "grand" },
    ]);
    expect(sf.adminListCalls).toBe(1); // re-listed
  });

  it("removes a font via deleteSoundFont then re-lists", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand")]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.remove("ydp-grand");

    expect(outcome.status).toBe("success");
    expect(sf.deleteCalls).toEqual([{ id: "ydp-grand" }]);
    expect(sf.adminListCalls).toBe(1);
  });

  it("captures an upload failure in op (error state, no throw)", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    setUploadForTest(async () => {
      throw new Error("soundfont upload failed: HTTP 403");
    });
    const store = useSoundFontsStore();

    const outcome = await store.add({
      id: "x",
      label: "X",
      license: "CC0-1.0",
      attribution: "",
      instrument: "piano",
      model: "",
      file,
    });

    expect(outcome.status).toBe("error");
    expect(store.op.status).toBe("error");
  });

  it("maps a 409 upload conflict to an 'already exists' message", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    setUploadForTest(async () => {
      throw new SoundFontUploadError(409); // duplicate id or identical content
    });
    const store = useSoundFontsStore();

    const outcome = await store.add({
      id: "dup",
      label: "Dup",
      license: "CC0-1.0",
      attribution: "",
      instrument: "piano",
      model: "",
      file,
    });

    expect(outcome.status).toBe("error");
    // A clear, dedicated message — not the generic fallback.
    expect(store.op.status === "error" && /exist/i.test(store.op.error)).toBe(true);
  });

  // The typed family-mismatch refusal (change: add-drum-audio-channel): the server
  // verifies the declared family against the file's preset banks and refuses with
  // a typed reason. The store maps it — by code + message prefix, the flags
  // store's idiom — to a localized reason naming the declared family, on both
  // shapes the refusal can travel in.
  it("maps a family-mismatch refusal from the HTTP upload route to a localized reason", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    setUploadForTest(async () => {
      // The upload route's actual shape: 422 with a JSON refusal { code, message }.
      throw new SoundFontUploadError(
        422,
        JSON.stringify({
          code: "soundfont_family_mismatch",
          message: "soundfont_family_mismatch: declared 'percussion' but the font has no bank-128 (drum kit) presets",
        }),
      );
    });
    const store = useSoundFontsStore();

    const outcome = await store.add({
      id: "not-a-kit",
      label: "Not A Kit",
      license: "CC0-1.0",
      attribution: "",
      instrument: "percussion",
      model: "",
      file,
    });

    expect(outcome.status).toBe("error");
    // The reason names the DECLARED family, localized — never the raw string.
    expect(store.op.status === "error" && store.op.error).toContain("Drum kit");
    expect(store.op.status === "error" && store.op.error).not.toContain("soundfont_family_mismatch");
  });

  it("maps a family-mismatch refusal from a gRPC transport by code + message prefix", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    setUploadForTest(async () => {
      throw new ConnectError(
        "soundfont_family_mismatch: declared keyboard but no melodic presets",
        Code.FailedPrecondition,
      );
    });
    const store = useSoundFontsStore();

    const outcome = await store.add({
      id: "kit-only",
      label: "Kit Only",
      license: "CC0-1.0",
      attribution: "",
      instrument: "keyboard",
      model: "",
      file,
    });

    expect(outcome.status).toBe("error");
    expect(store.op.status === "error" && store.op.error).toContain("Keyboard");
    expect(store.op.status === "error" && store.op.error).not.toContain("soundfont_family_mismatch");
  });

  it("keeps mapping an ordinary 422 (no mismatch prefix) to the invalid-font message", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    setUploadForTest(async () => {
      throw new SoundFontUploadError(422, "not a soundfont");
    });
    const store = useSoundFontsStore();

    const outcome = await store.add({
      id: "junk",
      label: "Junk",
      license: "CC0-1.0",
      attribution: "",
      instrument: "keyboard",
      model: "",
      file,
    });

    expect(outcome.status).toBe("error");
    expect(store.op.status === "error" && /valid/i.test(store.op.error)).toBe(true);
  });

  it("captures a denied edit in op instead of throwing", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients, [row("ydp-grand")]);
    const score = clients.score as unknown as Record<string, () => Promise<never>>;
    score.updateSoundFont = () => Promise.reject(new Error("permission denied"));
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.update({ id: "ydp-grand", label: "x", license: "x", attribution: "", model: "" });

    expect(outcome.status).toBe("error");
  });

  it("accepts a font via setSoundFontModerationStatus then re-lists", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand", { moderationStatus: "pending" })]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.setModerationStatus("ydp-grand", "accepted");

    expect(outcome.status).toBe("success");
    expect(sf.moderationCalls).toEqual([{ id: "ydp-grand", status: "accepted" }]);
    expect(sf.adminListCalls).toBe(1); // re-listed after the decision
  });

  it("rejecting with a reason sends it with the evaluate call", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand", { moderationStatus: "pending" })]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.setModerationStatus("ydp-grand", "rejected", "blurry samples");

    expect(outcome.status).toBe("success");
    expect(sf.moderationCalls).toEqual([{ id: "ydp-grand", status: "rejected", reason: "blurry samples" }]);
  });

  it("maps a FailedPrecondition on accept to the 'generate a sample' hint", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients, [row("ydp-grand", { moderationStatus: "pending" })]);
    const score = clients.score as unknown as Record<string, () => Promise<never>>;
    // The server refuses acceptance until a preview sample exists.
    score.setSoundFontModerationStatus = () => Promise.reject(new ConnectError("no preview", Code.FailedPrecondition));
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.setModerationStatus("ydp-grand", "accepted");

    expect(outcome.status).toBe("error");
    // A dedicated hint, not the generic message.
    expect(store.op.status === "error" && /preview sample/i.test(store.op.error)).toBe(true);
  });

  it("captures a denied moderation decision in op instead of throwing", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients, [row("ydp-grand")]);
    const score = clients.score as unknown as Record<string, () => Promise<never>>;
    score.setSoundFontModerationStatus = () => Promise.reject(new Error("permission denied"));
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.setModerationStatus("ydp-grand", "rejected");

    expect(outcome.status).toBe("error");
    expect(store.op.status).toBe("error");
  });

  // --- Reward pricing (change: add-soundfont-reward-pricing) ---

  it("prices a font via setSoundFontPricing then re-lists", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand", { pointCost: 0, redeemable: true })]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.setPricing("ydp-grand", 250, true);

    expect(outcome.status).toBe("success");
    expect(sf.pricingCalls).toEqual([{ id: "ydp-grand", pointCost: 250, redeemable: true }]);
    expect(sf.adminListCalls).toBe(1); // re-listed so the row shows the new price
  });

  it("sends a zero cost to revert a font to free", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand", { pointCost: 250, redeemable: true })]);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    await store.setPricing("ydp-grand", 0, true);

    expect(sf.pricingCalls).toEqual([{ id: "ydp-grand", pointCost: 0, redeemable: true }]);
  });

  it("captures a denied pricing call in op instead of throwing", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand")]);
    const score = clients.score as unknown as Record<string, () => Promise<never>>;
    // Pricing is admin-only server-side; a moderator's call is refused.
    score.setSoundFontPricing = () => Promise.reject(new ConnectError("denied", Code.PermissionDenied));
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const outcome = await store.setPricing("ydp-grand", 250, true);

    expect(outcome.status).toBe("error");
    expect(store.op.status).toBe("error");
    // A refused write never re-lists (nothing changed).
    expect(sf.adminListCalls).toBe(0);
  });

  // --- Generate sample (change: add-soundfont-entitlement-previews) ---

  it("regeneratePreview flips the row's hasPreview optimistically without a re-list", async () => {
    const { clients } = makeFakeClients();
    const sf = withSoundfonts(clients, [row("ydp-grand", { hasPreview: false })]);
    setClientsForTest(clients);
    const called: string[] = [];
    setRegeneratePreviewForTest(async (id) => {
      called.push(id);
    });
    const store = useSoundFontsStore();
    await store.list(); // populate the catalog (adminListCalls = 1)

    const outcome = await store.regeneratePreview("ydp-grand");

    expect(outcome.status).toBe("success");
    expect(called).toEqual(["ydp-grand"]);
    expect(store.preview.status).toBe("success");
    expect(store.previewTarget).toBe("ydp-grand");
    // The row's control flips to a play button immediately — no second admin list
    // (re-reading has_preview right after the write could momentarily miss it).
    const flipped = store.catalog.status === "success" && store.catalog.data.find((f) => f.id === "ydp-grand");
    expect(flipped && flipped.hasPreview).toBe(true);
    expect(sf.adminListCalls).toBe(1);
  });

  it("previewClip fetches the preview route", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    const fetchMock = vi.fn(() => Promise.resolve(new Response(new Uint8Array([1, 2, 3]), { status: 200 })));
    vi.stubGlobal("fetch", fetchMock);
    const store = useSoundFontsStore();

    const bytes = await store.previewClip("ydp-grand");

    expect(bytes).toEqual(new Uint8Array([1, 2, 3]));
    expect(String((fetchMock.mock.calls[0] as unknown[])[0])).toContain("/soundfonts/ydp-grand/preview");
  });

  it("captures a preview regeneration failure in the preview state (no throw)", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    setRegeneratePreviewForTest(async () => {
      throw new Error("soundfont preview regeneration failed: HTTP 500");
    });
    const store = useSoundFontsStore();

    const outcome = await store.regeneratePreview("ydp-grand");

    expect(outcome.status).toBe("error");
    expect(store.preview.status).toBe("error");
    expect(store.previewTarget).toBe("ydp-grand");
  });

  // --- Preview data (used by the create/edit drawer's audition feature) ---

  it("publicList returns the server's downloadable catalog", async () => {
    const { clients } = makeFakeClients();
    const score = clients.score as unknown as Record<string, () => Promise<unknown>>;
    score.listSoundFonts = async () => ({
      soundfonts: [
        { id: "ydp-grand", label: "YDP Grand", license: "CC-BY 3.0", attribution: "R", instrument: "piano" },
      ],
    });
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const list = await store.publicList();

    expect(list).toHaveLength(1);
    expect(list[0].id).toBe("ydp-grand");
  });

  it("previewPieces queries accepted catalog scores", async () => {
    const { clients } = makeFakeClients({ hits: [{ id: "p1", title: "Bella Ciao" } as never] });
    withSoundfonts(clients);
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const pieces = await store.previewPieces("bella");

    expect(pieces).toHaveLength(1);
    expect(pieces[0].id).toBe("p1");
  });

  it("pieceBytes returns the MusicXML bytes for a catalog piece", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    const score = clients.score as unknown as Record<string, () => Promise<unknown>>;
    score.getCatalogScoreBytes = async () => ({ data: new Uint8Array([1, 2, 3]) });
    setClientsForTest(clients);
    const store = useSoundFontsStore();

    const bytes = await store.pieceBytes("p1");

    expect(bytes).toEqual(new Uint8Array([1, 2, 3]));
  });

  it("fontBytes fetches the stored font from the delivery route", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    const fetchMock = vi.fn(() => Promise.resolve(new Response(new Uint8Array([9, 8, 7]), { status: 200 })));
    vi.stubGlobal("fetch", fetchMock);
    const store = useSoundFontsStore();

    const bytes = await store.fontBytes("ydp-grand");

    expect(bytes).toEqual(new Uint8Array([9, 8, 7]));
    expect(String((fetchMock.mock.calls[0] as unknown[])[0])).toContain("/soundfonts/ydp-grand");
  });

  it("fontBytes downloads a font once — a second pick is served from cache", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    const fetchMock = vi.fn(() => Promise.resolve(new Response(new Uint8Array([9, 8, 7]), { status: 200 })));
    vi.stubGlobal("fetch", fetchMock);
    const store = useSoundFontsStore();

    const first = await store.fontBytes("ydp-grand");
    const second = await store.fontBytes("ydp-grand");

    expect(second).toEqual(first);
    expect(fetchMock).toHaveBeenCalledTimes(1); // tens of MB, downloaded once
  });

  it("remove evicts the deleted font's cached bytes", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients, [row("ydp-grand")]);
    setClientsForTest(clients);
    const cacheStore = new Map<string, Response>();
    vi.stubGlobal("caches", {
      open: async () => ({
        match: async (url: string) => cacheStore.get(url),
        put: async (url: string, resp: Response) => void cacheStore.set(url, resp),
        delete: async (url: string) => cacheStore.delete(url),
      }),
    });
    const fetchMock = vi.fn(() => Promise.resolve(new Response(new Uint8Array([1]), { status: 200 })));
    vi.stubGlobal("fetch", fetchMock);
    const store = useSoundFontsStore();
    await store.fontBytes("ydp-grand");
    expect(cacheStore.size).toBe(1);

    await store.remove("ydp-grand");

    // Nothing cached under a freed id: re-uploading a different font there must not
    // audition the deleted one's samples.
    expect(cacheStore.size).toBe(0);
    await store.fontBytes("ydp-grand");
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });

  it("fontBytes throws on a non-200 so the caller can surface it", async () => {
    const { clients } = makeFakeClients();
    withSoundfonts(clients);
    setClientsForTest(clients);
    vi.stubGlobal(
      "fetch",
      vi.fn(() => Promise.resolve(new Response("no", { status: 404 }))),
    );
    const store = useSoundFontsStore();

    await expect(store.fontBytes("missing")).rejects.toThrow();
  });
});

afterEach(() => {
  vi.unstubAllGlobals();
});
