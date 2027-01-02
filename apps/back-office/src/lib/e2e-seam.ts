import { Code, ConnectError } from "@connectrpc/connect";
import { setClientsForTest } from "@/lib/api";
import type { Clients } from "@/lib/transport";
import { setWebAuthClientForTest, WebAuthError, type WebAuthClient } from "@/lib/web-auth";
import { setRegeneratePreviewForTest, setUploadForTest } from "@/stores/soundfonts";
import { setRegenerateScorePreviewForTest } from "@/stores/catalog";
import { AttemptOutcome, CancelOutcome, JobState } from "@/gen/jobs_admin_pb";

// E2E test seam (loaded ONLY when VITE_E2E=1 — see main.ts). Playwright seeds
// `window.__CYMBRA_E2E__` with canned data via addInitScript before the app boots;
// this turns that data into fake Connect clients so every flow (routing, guards,
// stores, i18n, error mapping) runs in a real browser with no backend. The fakes
// only implement the methods the console calls, cast to the generated client types.

export interface E2EFailure {
  code: number;
  message: string;
}

export interface E2EData {
  /** What `signInLocal`/`signInOidc`/`refresh` return. */
  tokens?: { accessToken: string; refreshToken: string };
  /** Simulates the HttpOnly refresh cookie existing at boot: when true, the fake
   * web-auth `refresh` re-mints `tokens` (so a reload stays signed in); when false
   * it 401s (no session). `loginAs` in the e2e fixtures sets this. */
  session?: boolean;
  /** Artificial latency (ms) on the fake web-auth `refresh`, to mimic a real network
   * round-trip. Used to catch the boot-order race where the router's initial guard
   * could run before the cookie re-mint completed. */
  refreshDelayMs?: number;
  /** Rows returned by the list search (limit > 1). */
  hits?: Record<string, unknown>[];
  /** Per-status totals returned by the count-only stat queries (limit 1). */
  counts?: { pending?: number; accepted?: number; rejected?: number };
  /** Metadata for `getCatalogScore`; falls back to a matching/first hit. */
  hit?: Record<string, unknown> | null;
  /** Bytes for `getCatalogScoreBytes`. */
  bytes?: number[] | null;
  /** Audit rows for `listRoleGrants`. */
  grants?: Record<string, unknown>[];
  /** Curator reliability returned by `getCuratorReliability` (change: add-curation-
   * rewards). Fields mirror the proto (totalRatings, coverageContribution,
   * alignmentRate 0–1, settledCount, alignedCount). */
  reliability?: Record<string, unknown>;
  /** The account's stored language returned by `getAccount` (change: sync-account-
   * language-preference); `setLocale` writes it here so a re-read reflects it. */
  accountLocale?: string;
  /** The signed-in account's own identity, as `getAccount` returns it: what the sidebar
   * names. Absent handle + display name ⇒ the sidebar falls back to a short user id. */
  me?: { handle?: string; displayName?: string };
  /** Private user scores the takedown lookup returns (change:
   * add-private-score-catalog); a removal deletes from this list in place so a
   * re-search reflects it. */
  userScores?: Record<string, unknown>[];
  /** Accounts for the admin directory (`listAccounts`); roles are mutated in place
   * by grant/revoke so the UI reflects the change on re-list. */
  accounts?: DirectoryAccount[];
  /** SoundFont catalog rows for the admin management screen (change:
   * add-soundfont-back-office-management). Mutated in place by add/edit/delete. */
  soundfonts?: Record<string, unknown>[];
  /** Usage-analytics fixtures for the "Usage" console (change: add-feature-usage-
   * analytics): the distinct-users summary, the data-driven action list, and the
   * action breakdown. */
  usageSummary?: {
    totalUsers?: number;
    byPlatform?: { platform: string; users: number }[];
    byDeviceClass?: { deviceClass: string; users: number }[];
  };
  usageActions?: string[];
  usageBreakdown?: { action: string; variant?: string; events: number }[];
  /** Lingua ops-console fixtures (change: add-lingua-back-office): the aggregate tiles
   * + per-language breakdown. The per-day series are synthesised as a single day from the
   * tile totals so the line charts render. */
  linguaUsage?: {
    activeAccounts?: number;
    wordsLearned?: number;
    reviews?: number;
    wordsRead?: number;
    newWordsSeen?: number;
    byLanguage?: {
      language: string;
      activeAccounts: number;
      wordsLearned: number;
      reviews: number;
      wordsRead?: number;
      newWordsSeen?: number;
    }[];
  };
  /** « Traduction en ligne » daily totals (change: add-lingua-online-translation). */
  onlineTranslationUsage?: {
    day: string;
    provider: string;
    pair: string;
    answered: number;
    failed?: number;
    limited?: number;
    inputTokens?: number;
    outputTokens?: number;
    costMicroUsd: number;
  }[];
  /** The Lingua installation funnel (change: add-lingua-usage-counts): one row per installation
   * day (yyyy-mm-dd) and browser family. The fake sums the families the request's browser filter
   * keeps, so the filter is observable. */
  linguaFunnel?: {
    day: string;
    browser: string;
    installed: number;
    setUp?: number;
    firstAnalysis?: number;
    returnedDay1?: number;
    returnedDays7To13?: number;
    returnedDays30To59?: number;
    capped?: boolean;
  }[];
  /** The leaving reasons, one row per reason and browser family; summed like the funnel. */
  linguaLeaveReasons?: { reason: string; browser: string; count: number; capped?: boolean }[];
  /** Declared flag/config keys for the "Notifications" panel (change:
   * add-push-notifications), which is a filtered view over the flag registry.
   * Mutated in place by setFlag/setConfig/clearOverride so the panel's re-read
   * reflects the change. `value` is a bool for a flag, a number for an hour. */
  flags?: E2EFlag[];
  /** Plan console fixtures (change: add-premium-subscription): campaigns (mutated in
   * place by create/close), per-account plan data (mutated by grant/revoke/enrol —
   * keyed by user id; a handle lookup resolves through `accounts`), and the
   * deterministic clear-text codes `mintCodes` hands out. */
  campaigns?: E2ECampaign[];
  plans?: Record<string, E2EAccountPlan>;
  mintedCodes?: string[];
  /** Jobs console fixtures (change: add-admin-jobs-console): the queued jobs (a
   * successful cancellation removes one in place, so the re-read reflects it), the
   * registered kinds (`cancellable: false` = an erasure kind), the period figures
   * (`cancelled` is bumped by a cancellation) and when the attempt history starts. The
   * queue counts are DERIVED from `jobs`, so the cards and the table never disagree. */
  jobs?: E2EJob[];
  jobKinds?: {
    name: string;
    channel: string;
    cancellable: boolean;
    /** Change add-jobs-console-history: the schedules that enqueue the kind. */
    schedules?: { name: string; cron: string; timezone: string; enabled: boolean }[];
  }[];
  /** Change add-jobs-console-history: the finished attempts. The history lists them, and
   * the per-kind breakdown — and, when `jobPeriod` is not seeded, the period cards — are
   * DERIVED from them, so the two always agree. */
  jobAttempts?: E2EAttempt[];
  /** Simulate a server older than the breakdown: `by_kind` comes back empty. */
  jobByKindMissing?: boolean;
  jobPeriod?: {
    completed?: number;
    failedAttempts?: number;
    deadLettered?: number;
    cancelled?: number;
    avgRunMs?: number;
  };
  jobHistorySinceMs?: number;
  /** Force a method to reject with a ConnectError, keyed by method name. */
  fail?: Record<string, E2EFailure>;
  /** Force a method to reject with a ConnectError exactly ONCE (then succeed) —
   * used to exercise the silent refresh-and-retry path. Keyed by method name. */
  failOnce?: Record<string, E2EFailure>;
}

/** One queued job as the seam models it: the proto row with plain numbers and the state
 * by name. `cancellable` is derived like the server: not running, and a cancellable kind
 * (a kind absent from `jobKinds` is cancellable). */
export interface E2EJob {
  id: string;
  kind: string;
  channel?: string;
  state: "running" | "ready" | "scheduled" | "retry_wait" | "blocked" | "exhausted";
  attemptsMade?: number;
  attemptsLeft?: number;
  enqueuedAtMs: number;
  nextAttemptAtMs?: number;
  startedAtMs?: number;
}

/** One finished attempt as the seam models it (change: add-jobs-console-history). */
export interface E2EAttempt {
  jobId: string;
  kind: string;
  channel?: string;
  outcome: "succeeded" | "failed" | "abandoned";
  attempt?: number;
  finishedAtMs: number;
  /** Omitted for an abandoned attempt. */
  durationMs?: number;
}

/** One declared key as the e2e seam models it (a bool flag or an int config). */
export interface E2EFlag {
  key: string;
  app?: string;
  value: boolean | number;
  hasOverride?: boolean;
  editable?: boolean;
  /** `global` | `staff_only` | `premium_only` | `beta:<key>` (default global). */
  rolloutScope?: string;
}

/** One campaign as the seam models it (a subset of `CampaignMsg`). */
export interface E2ECampaign {
  key: string;
  name: string;
  kind: "premium_trial" | "feature";
  durationDays?: number;
  acceptsEnrolment?: boolean;
  enrollmentClosesAt?: string;
  closedAt?: string;
  /** `music` (the default, as the server stores an empty one) or `lingua`. */
  product?: "music" | "lingua";
}

/** One account's plan data: entitlement rows + memberships; the effective plan is
 * derived like the server does (any active row ⇒ premium; a trial-campaign row marks
 * the trial). */
export interface E2EAccountPlan {
  rows?: Record<string, unknown>[];
  memberships?: Record<string, unknown>[];
}

interface DirectoryAccount {
  userId: string;
  handle?: string;
  displayName?: string;
  /** Roles in the `music` scope (shorthand). Seeds may use this OR `rolesByScope`. */
  roles?: string[];
  /** Roles grouped by scope (`global`/`music`/`live`); scope-aware role admin. */
  rolesByScope?: Record<string, string[]>;
  /** Apps signed in to, with the last use as ISO time (change: add-directory-app-usage). */
  apps?: Record<string, string>;
  /** Sign-up as ISO time (change: add-directory-account-dates); a fixed date by default. */
  createdAt?: string;
}

declare global {
  interface Window {
    __CYMBRA_E2E__?: E2EData;
  }
}

/** Manual-QA fallback: when Playwright hasn't injected `window.__CYMBRA_E2E__`
 * (e.g. a human driving the VITE_E2E dev server), the seed may be placed in
 * `sessionStorage["cymbra.e2e-seed"]` (JSON) and survives the reload that boots
 * the app. Still e2e-only code — never bundled without VITE_E2E. */
function readSessionSeed(): E2EData | undefined {
  try {
    const raw = sessionStorage.getItem("cymbra.e2e-seed");
    return raw ? (JSON.parse(raw) as E2EData) : undefined;
  } catch {
    return undefined;
  }
}

export function installE2EClients(): void {
  const data: E2EData = window.__CYMBRA_E2E__ ?? readSessionSeed() ?? {};
  const hits = data.hits ?? [];
  const counts = { pending: 0, accepted: 0, rejected: 0, ...(data.counts ?? {}) };
  const tokens = data.tokens ?? { accessToken: "", refreshToken: "r" };
  // Mutable copy so add/edit/delete change the catalog the next list reflects.
  const soundfonts: Record<string, unknown>[] = (data.soundfonts ?? []).map((f) => ({ ...f }));
  // Takedown lookup rows (change: add-private-score-catalog). Mutable: a removal
  // splices the row out, so the view's re-search shows what is actually left.
  const userScores: Record<string, unknown>[] = (data.userScores ?? []).map((s) => ({ ...s }));
  // Mutable copy so a flag/config write changes what the next list returns.
  const flags: E2EFlag[] = (data.flags ?? []).map((f) => ({ ...f }));
  const findFlag = (key: string) => flags.find((f) => f.key === key);
  // Jobs console state (change: add-admin-jobs-console): the seeded arrays themselves, so
  // a cancellation removes the job and bumps the cancelled figure in place.
  const queuedJobs: E2EJob[] = (data.jobs ??= []);
  const derivePeriod = data.jobPeriod === undefined && data.jobAttempts !== undefined;
  const jobPeriod = (data.jobPeriod ??= {});
  const attempts: E2EAttempt[] = data.jobAttempts ?? [];
  const OUTCOMES: Record<E2EAttempt["outcome"], AttemptOutcome> = {
    succeeded: AttemptOutcome.SUCCEEDED,
    failed: AttemptOutcome.FAILED,
    abandoned: AttemptOutcome.ABANDONED,
  };
  type Window = { fromMs: bigint; toMs: bigint } | undefined;
  const inWindow = (w: Window, ms: number) => !w || (ms >= Number(w.fromMs) && ms < Number(w.toMs));
  /** The period figures of `rows`, computed like `admin_period_stats`. */
  const figures = (rows: E2EAttempt[]) => {
    const ok = rows.filter((a) => a.outcome === "succeeded");
    const runs = ok.map((a) => a.durationMs ?? 0);
    return {
      completed: BigInt(new Set(ok.map((a) => a.jobId)).size),
      failedAttempts: BigInt(rows.filter((a) => a.outcome === "failed").length),
      deadLettered: 0n,
      cancelled: 0n,
      avgRunMs: runs.length ? BigInt(Math.round(runs.reduce((x, y) => x + y, 0) / runs.length)) : undefined,
    };
  };
  const JOB_STATES: Record<E2EJob["state"], JobState> = {
    running: JobState.RUNNING,
    ready: JobState.READY,
    scheduled: JobState.SCHEDULED,
    retry_wait: JobState.RETRY_WAIT,
    blocked: JobState.BLOCKED,
    exhausted: JobState.EXHAUSTED,
  };
  const kindCancellable = (kind: string) => data.jobKinds?.find((k) => k.name === kind)?.cancellable ?? true;
  const optionalBig = (v: number | undefined) => (v === undefined ? undefined : BigInt(v));
  // Mutable per-scope copy so grant/revoke change roles in the right scope and the
  // next listAccounts reflects it. A seed's flat `roles` is treated as `music`.
  const byScope: {
    userId: string;
    handle?: string;
    displayName?: string;
    roles: Record<string, string[]>;
    apps: Record<string, string>;
    createdAt: string;
  }[] = (data.accounts ?? []).map((a) => {
    const roles: Record<string, string[]> = {};
    const src = a.rolesByScope ?? { music: a.roles ?? [] };
    for (const [scope, rs] of Object.entries(src)) roles[scope] = [...rs];
    return {
      userId: a.userId,
      handle: a.handle,
      displayName: a.displayName,
      roles,
      apps: a.apps ?? {},
      createdAt: a.createdAt ?? "2026-01-15T12:00:00Z",
    };
  });

  /** Append a row to the `role_grants` audit listing, as the server does on every
   *  grant/revoke — most recent first. Without it the console's history could not be
   *  observed to follow an action taken on the same screen. */
  function audit(req: { userId: string; scope: string; role: string }, action: "grant" | "revoke") {
    (data.grants ??= []).unshift({
      targetUserId: req.userId,
      scope: req.scope,
      role: req.role,
      action,
      actingAdmin: "u1",
      actingAdminHandle: "e2e-admin",
      at: Math.floor(Date.now() / 1000),
    });
  }

  /** Audited plan mutations per account, appended by each mutation as the server does,
   *  so the console's audit trail can be observed to follow the action. */
  const planAudit: Record<string, Record<string, unknown>[]> = {};
  const recordPlanAudit = (userId: string, action: string, targetRef: string | undefined, reason: string) => {
    (planAudit[userId] ??= []).push({
      action,
      actingAdmin: "u1",
      actingAdminHandle: "e2e-admin",
      targetRef,
      reason,
      at: Math.floor(Date.now() / 1000),
    });
  };

  // Plan console state (change: add-premium-subscription). Mutable copies so grant /
  // revoke / enrol / create / close change what the next lookup or list returns.
  const campaigns: E2ECampaign[] = (data.campaigns ?? []).map((c) => ({ acceptsEnrolment: true, ...c }));
  const plans: Record<string, { rows: Record<string, unknown>[]; memberships: Record<string, unknown>[] }> = {};
  for (const [uid, p] of Object.entries(data.plans ?? {})) {
    plans[uid] = {
      rows: (p.rows ?? []).map((r) => ({ ...r })),
      memberships: (p.memberships ?? []).map((m) => ({ ...m })),
    };
  }
  const planOf = (uid: string) => (plans[uid] ??= { rows: [], memberships: [] });
  /** Resolve `{userId, handle}` to a directory user id (handle → id via `accounts`). */
  const resolveUser = (req: { userId?: string; handle?: string }): string => {
    if (req.userId) return req.userId;
    const acc = byScope.find((a) => a.handle === req.handle);
    if (!acc) throw new ConnectError("account not found", Code.NotFound);
    return acc.userId;
  };
  const activeRows = (uid: string) =>
    planOf(uid).rows.filter((r) => (r.status ?? "active") === "active" && !r.revokedAt);
  const campaignByKey = (key: string) => campaigns.find((c) => c.key === key);
  const campaignById = (id: string | undefined) => campaigns.find((c) => c.key === id);
  const trialRow = (uid: string) =>
    activeRows(uid).find((r) => campaignById(r.campaignId as string | undefined)?.kind === "premium_trial");
  /** The effective plan snapshot the server would compute for an account. */
  const snapshotOf = (uid: string) => {
    const rows = activeRows(uid);
    const later = rows.reduce<Record<string, unknown> | null>((best, r) => {
      if (!best) return r;
      if (!r.endsAt) return r; // open-ended wins
      if (!best.endsAt) return best;
      return (r.endsAt as string) > (best.endsAt as string) ? r : best;
    }, null);
    const trial = trialRow(uid);
    const memberships = planOf(uid).memberships.filter((m) => !m.revokedAt);
    return {
      plan: later ? "premium" : "free",
      source: later?.source,
      endsAt: later?.endsAt,
      endsWithoutRenewal: !!later && later.source !== "apple" && later.source !== "google",
      trialCampaignKey: trial?.campaignId,
      trialCampaignName: trial ? campaignById(trial.campaignId as string)?.name : undefined,
      trialEndsAt: trial?.endsAt,
      betas: memberships.map((m) => ({
        campaignKey: m.campaignKey,
        campaignName: m.campaignName ?? campaignByKey(m.campaignKey as string)?.name ?? "",
        kind: m.kind,
        joinedAt: m.enrolledAt,
        endsAt: m.endsAt,
      })),
      managedOn: 0,
      canPurchaseHere: false,
      purchaseChannel: 0,
      products: [],
      unlocks: [],
    };
  };
  const nowIso = () => new Date().toISOString();

  function failIfSet(method: string): void {
    const f = data.fail?.[method];
    if (f) throw new ConnectError(f.message, f.code as Code);
  }

  // One-shot failures (consumed on first use) exercise the refresh-and-retry path:
  // the first call 401s, the interceptor refreshes via the cookie, then retries here
  // and succeeds.
  const failOnce = { ...(data.failOnce ?? {}) };
  function failOnceIfSet(method: string): void {
    const f = failOnce[method];
    if (f) {
      delete failOnce[method];
      throw new ConnectError(f.message, f.code as Code);
    }
  }

  const clients = {
    auth: {
      signInLocal: async () => {
        failIfSet("signInLocal");
        return tokens;
      },
      signInOidc: async () => {
        failIfSet("signInOidc");
        return tokens;
      },
      refresh: async () => tokens,
      revokeAccountSessions: async () => {
        failIfSet("revokeAccountSessions");
        return {};
      },
    },
    score: {
      searchCatalog: async (req: { moderationStatus?: string; limit?: number; offset?: number }) => {
        failOnceIfSet("searchCatalog");
        failIfSet("searchCatalog");
        // The header stat cards issue count-only queries (limit 1); return the
        // per-status total for those, and the row list for the real query.
        if ((req.limit ?? 50) <= 1) {
          const total = counts[(req.moderationStatus ?? "pending") as keyof typeof counts] ?? 0;
          return { hits: [], total, nextOffset: 0 };
        }
        // Real list query: paginate over the seeded rows exactly like the server, so
        // the offset/limit window (and the pager driven by `total`) can be exercised.
        const offset = req.offset ?? 0;
        const page = hits.slice(offset, offset + (req.limit ?? 50));
        return { hits: page, total: hits.length, nextOffset: offset + page.length };
      },
      setModerationStatus: async () => {
        failIfSet("setModerationStatus");
        return {};
      },
      getCatalogScore: async (req: { catalogId: string }) => {
        failIfSet("getCatalogScore");
        // A copy, like a real RPC deserializing a fresh message: callers rely on the
        // new identity to know the row changed (the seeded object is also the one the
        // list handed out, so returning it as-is would look like "nothing moved").
        return { ...(data.hit ?? hits.find((h) => h.id === req.catalogId) ?? hits[0] ?? {}) };
      },
      // Curatorial metadata edit (change: add-catalog-metadata-editing), reachable
      // from the detail page AND from review mode. Applied in place so a re-read
      // reflects it, like the server recomputing the row.
      updateCatalogScore: async (req: { scoreId: string } & Record<string, unknown>) => {
        failIfSet("updateCatalogScore");
        const { scoreId, ...edit } = req;
        const row = hits.find((h) => h.id === scoreId);
        if (row) Object.assign(row, edit);
        if (data.hit && data.hit.id === scoreId) Object.assign(data.hit, edit);
        return {};
      },
      // The mark of a score shipped in the app (change: include-catalogue-scores-in-music).
      setCatalogScoreIncluded: async (req: { scoreId: string; included: boolean }) => {
        failIfSet("setCatalogScoreIncluded");
        const row = hits.find((h) => h.id === req.scoreId);
        if (row) row.included = req.included;
        return {};
      },
      getCatalogScoreBytes: async () => {
        failIfSet("getCatalogScoreBytes");
        return { data: Uint8Array.from(data.bytes ?? [1, 2, 3]) };
      },
      // Read-only curator reliability (change: add-curation-rewards); moderator/admin
      // gated server-side. `failOnce`/`fail` exercise the retry and error-mapping paths.
      getCuratorReliability: async () => {
        failOnceIfSet("getCuratorReliability");
        failIfSet("getCuratorReliability");
        return (
          data.reliability ?? {
            totalRatings: 0,
            coverageContribution: 0,
            alignmentRate: 0,
            settledCount: 0,
            alignedCount: 0,
          }
        );
      },
      // Public catalog listing (preview font picker on review/detail).
      listSoundFonts: async () => ({ soundfonts: soundfonts.map(({ id, label, model }) => ({ id, label, model })) }),
      // SoundFont catalog admin (change: add-soundfont-back-office-management).
      adminSearchUserScores: async (req: { ownerId?: string; title?: string }) => {
        failIfSet("adminSearchUserScores");
        const needle = req.title?.toLowerCase();
        return {
          scores: userScores.filter(
            (s) =>
              (!req.ownerId || s.ownerId === req.ownerId) &&
              (!needle ||
                String(s.title ?? "")
                  .toLowerCase()
                  .includes(needle)),
          ),
        };
      },
      adminRemoveUserScore: async (req: { id: string; reason: string }) => {
        failIfSet("adminRemoveUserScore");
        const i = userScores.findIndex((s) => s.id === req.id);
        if (i >= 0) userScores.splice(i, 1);
        return {};
      },
      adminListSoundFonts: async () => {
        failIfSet("adminListSoundFonts");
        return { soundfonts: soundfonts.map((f) => ({ hasObject: true, ...f })) };
      },
      updateSoundFont: async (req: { id: string } & Record<string, unknown>) => {
        failIfSet("updateSoundFont");
        const f = soundfonts.find((s) => s.id === req.id);
        if (f) Object.assign(f, req);
        return {};
      },
      deleteSoundFont: async (req: { id: string }) => {
        failIfSet("deleteSoundFont");
        const i = soundfonts.findIndex((s) => s.id === req.id);
        if (i >= 0) soundfonts.splice(i, 1);
        return {};
      },
      // Reward pricing (change: add-soundfont-reward-pricing). Admin-only server-side;
      // kept on the row so a test can assert the price that was sent.
      setSoundFontPricing: async (req: { id: string; pointCost: number; redeemable: boolean }) => {
        failIfSet("setSoundFontPricing");
        const f = soundfonts.find((s) => s.id === req.id);
        if (f) {
          f.pointCost = req.pointCost;
          f.redeemable = req.redeemable;
        }
        return {};
      },
      // Moderation decision (change: add-soundfont-moderation). A rejection may
      // carry the moderator's reason (change: add-soundfont-uploader-attribution),
      // kept on the row so a test can assert it was sent.
      setSoundFontModerationStatus: async (req: { id: string; status: string; reason?: string }) => {
        failIfSet("setSoundFontModerationStatus");
        const f = soundfonts.find((s) => s.id === req.id);
        if (f) {
          f.moderationStatus = req.status;
          f.reviewReason = req.status === "rejected" ? req.reason : undefined;
        }
        return {};
      },
    },
    user: {
      grantRole: async (req: { userId: string; scope: string; role: string }) => {
        failIfSet("grantRole");
        const acc = byScope.find((a) => a.userId === req.userId);
        if (acc) {
          const rs = (acc.roles[req.scope] ??= []);
          if (!rs.includes(req.role)) rs.push(req.role);
        }
        audit(req, "grant");
        return {};
      },
      revokeRole: async (req: { userId: string; scope: string; role: string }) => {
        failIfSet("revokeRole");
        const acc = byScope.find((a) => a.userId === req.userId);
        if (acc && acc.roles[req.scope]) acc.roles[req.scope] = acc.roles[req.scope].filter((r) => r !== req.role);
        audit(req, "revoke");
        return {};
      },
      // Rows carrying a `targetUserId` belong to that account only, like the server's
      // per-account audit listing.
      listRoleGrants: async (req: { userId: string }) => ({
        grants: (data.grants ?? []).filter((g) => {
          const target = (g as { targetUserId?: string }).targetUserId;
          return !target || target === req.userId;
        }),
      }),
      getAccount: async () => {
        failIfSet("getAccount");
        return {
          userId: "u1",
          locale: data.accountLocale,
          handle: data.me?.handle,
          displayName: data.me?.displayName,
        };
      },
      setLocale: async (req: { locale: string }) => {
        failIfSet("setLocale");
        if (req.locale) data.accountLocale = req.locale; // reflect the write
        return { userId: "u1", locale: data.accountLocale };
      },
      listAccounts: async (req: {
        query: string;
        limit: number;
        offset: number;
        ids?: string[];
        apps?: string[];
        sort?: string;
        descending?: boolean;
      }) => {
        failIfSet("listAccounts");
        const q = (req.query ?? "").toLowerCase();
        // `ids` (pre-resolved by the plan service) narrows the directory like the server;
        // so does `apps` — an account must have used every listed app.
        const scoped = byScope
          .filter((a) => !req.ids?.length || req.ids.includes(a.userId))
          .filter((a) => (req.apps ?? []).every((app) => app in a.apps));
        const filtered = q
          ? scoped.filter(
              (a) => (a.handle ?? "").toLowerCase().includes(q) || (a.displayName ?? "").toLowerCase().includes(q),
            )
          : scoped;
        // Ordered like the server: by the sort key, a missing value last either way.
        const lastUse = (a: (typeof byScope)[number]) =>
          Object.values(a.apps).reduce<number | undefined>((m, at) => Math.max(m ?? 0, Date.parse(at)), undefined);
        const keyOf = (a: (typeof byScope)[number]): string | number | undefined => {
          switch (req.sort) {
            case "display_name":
              return a.displayName?.toLowerCase();
            case "created_at":
              return Date.parse(a.createdAt);
            case "last_sign_in":
              return lastUse(a);
            default:
              return a.handle?.toLowerCase();
          }
        };
        filtered.sort((x, y) => {
          const [kx, ky] = [keyOf(x), keyOf(y)];
          if (kx === undefined || ky === undefined) return (kx === undefined ? 1 : 0) - (ky === undefined ? 1 : 0);
          const c = kx < ky ? -1 : kx > ky ? 1 : 0;
          return req.descending ? -c : c;
        });
        const page = filtered.slice(req.offset ?? 0, (req.offset ?? 0) + (req.limit ?? 25)).map((a) => ({
          userId: a.userId,
          handle: a.handle,
          displayName: a.displayName,
          rolesByScope: Object.entries(a.roles).map(([scope, roles]) => ({ scope, roles })),
          apps: Object.entries(a.apps)
            .sort(([x], [y]) => x.localeCompare(y))
            .map(([app, at]) => ({ app, lastSeenAt: BigInt(Math.floor(Date.parse(at) / 1000)) })),
          createdAt: BigInt(Math.floor(Date.parse(a.createdAt) / 1000)),
        }));
        return { accounts: page, total: filtered.length };
      },
    },
    usage: {
      getUsersSummary: async () => {
        failIfSet("getUsersSummary");
        const s = data.usageSummary ?? {};
        return {
          totalUsers: BigInt(s.totalUsers ?? 0),
          byPlatform: (s.byPlatform ?? []).map((p) => ({ platform: p.platform, users: BigInt(p.users) })),
          byDeviceClass: (s.byDeviceClass ?? []).map((d) => ({ deviceClass: d.deviceClass, users: BigInt(d.users) })),
        };
      },
      getActionBreakdown: async () => {
        failIfSet("getActionBreakdown");
        return {
          rows: (data.usageBreakdown ?? []).map((r) => ({
            action: r.action,
            variant: r.variant ?? "",
            events: BigInt(r.events),
          })),
        };
      },
      listActions: async () => ({ actions: data.usageActions ?? [] }),
      getUsageSeries: async (req: { dimension: number }) => {
        failIfSet("getUsageSeries");
        const today = new Date().toISOString().slice(0, 10);
        const s = data.usageSummary ?? {};
        // Synthesise a single-day point per series so the line charts render.
        if (req.dimension === 0) {
          return {
            points: (s.byPlatform ?? []).map((p) => ({ day: today, series: p.platform, value: BigInt(p.users) })),
          };
        }
        if (req.dimension === 1) {
          return {
            points: (s.byDeviceClass ?? []).map((d) => ({ day: today, series: d.deviceClass, value: BigInt(d.users) })),
          };
        }
        return {
          points: (data.usageBreakdown ?? []).map((r) => ({ day: today, series: r.action, value: BigInt(r.events) })),
        };
      },
    },
    lingua: {
      adminGetLinguaUsage: async () => {
        failIfSet("adminGetLinguaUsage");
        const u = data.linguaUsage ?? {};
        return {
          activeAccounts: BigInt(u.activeAccounts ?? 0),
          wordsLearned: BigInt(u.wordsLearned ?? 0),
          reviews: BigInt(u.reviews ?? 0),
          wordsRead: BigInt(u.wordsRead ?? 0),
          newWordsSeen: BigInt(u.newWordsSeen ?? 0),
          byLanguage: (u.byLanguage ?? []).map((l) => ({
            language: l.language,
            activeAccounts: BigInt(l.activeAccounts),
            wordsLearned: BigInt(l.wordsLearned),
            reviews: BigInt(l.reviews),
            wordsRead: BigInt(l.wordsRead ?? 0),
            newWordsSeen: BigInt(l.newWordsSeen ?? 0),
          })),
        };
      },
      adminGetLinguaUsageSeries: async (req: { metric: number }) => {
        failIfSet("adminGetLinguaUsageSeries");
        const today = new Date().toISOString().slice(0, 10);
        const u = data.linguaUsage ?? {};
        // metric: 0 = words learned, 1 = reviews, 2 = words read, 3 = new words seen.
        const totals = [u.wordsLearned, u.reviews, u.wordsRead, u.newWordsSeen];
        const total = totals[req.metric] ?? u.wordsLearned;
        return { points: [{ day: today, value: BigInt(total ?? 0) }] };
      },
      adminGetOnlineTranslationUsage: async () => {
        failIfSet("adminGetOnlineTranslationUsage");
        const rows = data.onlineTranslationUsage ?? [];
        const sum = (f: (r: (typeof rows)[number]) => number) => BigInt(rows.reduce((t, r) => t + f(r), 0));
        return {
          rows: rows.map((r) => ({
            day: r.day,
            provider: r.provider,
            pair: r.pair,
            answered: BigInt(r.answered),
            failed: BigInt(r.failed ?? 0),
            limited: BigInt(r.limited ?? 0),
            inputTokens: BigInt(r.inputTokens ?? 0),
            outputTokens: BigInt(r.outputTokens ?? 0),
            costMicroUsd: BigInt(r.costMicroUsd),
          })),
          answered: sum((r) => r.answered),
          failed: sum((r) => r.failed ?? 0),
          limited: sum((r) => r.limited ?? 0),
          costMicroUsd: sum((r) => r.costMicroUsd),
        };
      },
      // Change add-lingua-usage-counts: per-installation-day sums over the families the filter
      // keeps, ascending by day like the service.
      adminGetUsageFunnel: async (req: { browser: string }) => {
        failIfSet("adminGetUsageFunnel");
        const rows = (data.linguaFunnel ?? []).filter((r) => !req.browser || r.browser === req.browser);
        const byDay = new Map<string, (typeof rows)[number][]>();
        for (const r of rows) byDay.set(r.day, [...(byDay.get(r.day) ?? []), r]);
        const total = (rs: typeof rows, f: (r: (typeof rows)[number]) => number | undefined) =>
          BigInt(rs.reduce((t, r) => t + (f(r) ?? 0), 0));
        return {
          days: [...byDay.entries()]
            .sort(([a], [b]) => a.localeCompare(b))
            .map(([day, rs]) => ({
              day,
              installed: total(rs, (r) => r.installed),
              setUp: total(rs, (r) => r.setUp),
              firstAnalysis: total(rs, (r) => r.firstAnalysis),
              returnedDay1: total(rs, (r) => r.returnedDay1),
              returnedDays7To13: total(rs, (r) => r.returnedDays7To13),
              returnedDays30To59: total(rs, (r) => r.returnedDays30To59),
              capped: rs.some((r) => r.capped),
            })),
        };
      },
      adminGetLeaveReasons: async (req: { browser: string }) => {
        failIfSet("adminGetLeaveReasons");
        const rows = (data.linguaLeaveReasons ?? []).filter((r) => !req.browser || r.browser === req.browser);
        const reasons = ["not_using", "highlighting", "missing_language", "slow", "unclear", "other"];
        return {
          reasons: reasons.map((reason) => ({
            reason,
            count: BigInt(rows.filter((r) => r.reason === reason).reduce((t, r) => t + r.count, 0)),
          })),
          capped: rows.some((r) => r.capped),
        };
      },
    },
    // Jobs console (change: add-admin-jobs-console). Global-admin only server-side; here
    // a cancellation mutates the seeded queue so the store's re-read reflects it.
    jobs: {
      adminListJobs: async (req: { state: JobState; kind: string; limit: number; offset: number }) => {
        failIfSet("adminListJobs");
        const rows = queuedJobs
          .filter((j) => (!req.state || JOB_STATES[j.state] === req.state) && (!req.kind || j.kind === req.kind))
          .sort((a, b) => a.enqueuedAtMs - b.enqueuedAtMs);
        const offset = req.offset ?? 0;
        return {
          jobs: rows.slice(offset, offset + (req.limit || 25)).map((j) => ({
            id: j.id,
            kind: j.kind,
            channel: j.channel ?? `e2e.${j.kind}`,
            state: JOB_STATES[j.state],
            attemptsMade: j.attemptsMade ?? 0,
            attemptsLeft: j.attemptsLeft ?? 0,
            enqueuedAtMs: BigInt(j.enqueuedAtMs),
            nextAttemptAtMs: optionalBig(j.nextAttemptAtMs),
            startedAtMs: optionalBig(j.startedAtMs),
            cancellable: kindCancellable(j.kind) && j.state !== "running",
          })),
          total: BigInt(rows.length),
        };
      },
      adminGetJobStats: async (req: { kind: string; window?: Window }) => {
        failIfSet("adminGetJobStats");
        const scoped = queuedJobs.filter((j) => !req.kind || j.kind === req.kind);
        const finished = attempts.filter(
          (a) => (!req.kind || a.kind === req.kind) && inWindow(req.window, a.finishedAtMs),
        );
        const kindsSeen = [...new Set(finished.map((a) => a.kind))].sort((a, b) => a.localeCompare(b));
        const byKind = data.jobByKindMissing
          ? []
          : kindsSeen.map((kind) => {
              const rows = finished.filter((a) => a.kind === kind);
              return {
                kind,
                period: figures(rows),
                lastFinishedAtMs: BigInt(Math.max(...rows.map((a) => a.finishedAtMs))),
              };
            });
        const count = (state: E2EJob["state"]) => BigInt(scoped.filter((j) => j.state === state).length);
        return {
          queue: {
            total: BigInt(scoped.length),
            running: count("running"),
            ready: count("ready"),
            scheduled: count("scheduled"),
            retryWait: count("retry_wait"),
            blocked: count("blocked"),
            exhausted: count("exhausted"),
          },
          period: derivePeriod
            ? figures(finished)
            : {
                completed: BigInt(jobPeriod.completed ?? 0),
                failedAttempts: BigInt(jobPeriod.failedAttempts ?? 0),
                deadLettered: BigInt(jobPeriod.deadLettered ?? 0),
                cancelled: BigInt(jobPeriod.cancelled ?? 0),
                avgRunMs: optionalBig(jobPeriod.avgRunMs),
              },
          historySinceMs: optionalBig(data.jobHistorySinceMs),
          byKind,
        };
      },
      adminListJobKinds: async () => {
        failIfSet("adminListJobKinds");
        return { kinds: (data.jobKinds ?? []).map((k) => ({ ...k, schedules: k.schedules ?? [] })) };
      },
      // Same shape as `admin_list_attempts`: finished in the window, newest first.
      adminListJobHistory: async (req: {
        window?: Window;
        kind: string;
        outcome: AttemptOutcome;
        limit: number;
        offset: number;
      }) => {
        failIfSet("adminListJobHistory");
        const rows = attempts
          .filter(
            (a) =>
              inWindow(req.window, a.finishedAtMs) &&
              (!req.kind || a.kind === req.kind) &&
              (!req.outcome || OUTCOMES[a.outcome] === req.outcome),
          )
          .sort((a, b) => b.finishedAtMs - a.finishedAtMs);
        const offset = req.offset ?? 0;
        return {
          attempts: rows.slice(offset, offset + (req.limit || 25)).map((a) => ({
            jobId: a.jobId,
            kind: a.kind,
            channel: a.channel ?? `e2e.${a.kind}`,
            outcome: OUTCOMES[a.outcome],
            attempt: a.attempt ?? 1,
            startedAtMs: BigInt(a.finishedAtMs - (a.durationMs ?? 0)),
            finishedAtMs: BigInt(a.finishedAtMs),
            durationMs: a.outcome === "abandoned" ? undefined : optionalBig(a.durationMs),
          })),
          total: BigInt(rows.length),
        };
      },
      // Same decision order as the server (D3): gone, then a protected kind (read from the
      // registry before touching the queue), then a running attempt.
      adminCancelJob: async (req: { jobId: string }) => {
        failIfSet("adminCancelJob");
        const i = queuedJobs.findIndex((j) => j.id === req.jobId);
        if (i < 0) return { outcome: CancelOutcome.GONE };
        if (!kindCancellable(queuedJobs[i].kind)) return { outcome: CancelOutcome.PROTECTED };
        if (queuedJobs[i].state === "running") return { outcome: CancelOutcome.RUNNING };
        queuedJobs.splice(i, 1);
        jobPeriod.cancelled = (jobPeriod.cancelled ?? 0) + 1;
        return { outcome: CancelOutcome.CANCELLED };
      },
    },
    flags: {
      listFlagDefinitions: async () => {
        failIfSet("listFlagDefinitions");
        return {
          definitions: flags.map((f) => {
            const isBool = typeof f.value === "boolean";
            const wire = isBool
              ? { kind: { case: "boolValue", value: f.value as boolean } }
              : { kind: { case: "intValue", value: BigInt(f.value as number) } };
            return {
              key: f.key,
              app: f.app ?? "all",
              valueType: isBool ? "bool" : "int",
              defaultValue: wire,
              effectiveValue: wire,
              hasOverride: f.hasOverride ?? false,
              rolloutScope: f.rolloutScope ?? "global",
              sensitive: false,
              doc: "",
              editable: f.editable ?? true,
              updatedBy: "",
              updatedAt: "",
            };
          }),
        };
      },
      listFlagChanges: async () => ({ changes: [] }),
      setFlag: async (req: { key: string; enabled: boolean; rolloutScope?: string }) => {
        failIfSet("setFlag");
        const f = findFlag(req.key);
        if (f) {
          f.value = req.enabled;
          f.hasOverride = true;
          if (req.rolloutScope) f.rolloutScope = req.rolloutScope;
        }
        return {};
      },
      setConfig: async (req: {
        key: string;
        value: { kind?: { case: string; value: unknown } };
        rolloutScope?: string;
      }) => {
        failIfSet("setConfig");
        const f = findFlag(req.key);
        if (f && req.value.kind?.case === "intValue") {
          f.value = Number(req.value.kind.value as bigint);
          f.hasOverride = true;
          if (req.rolloutScope) f.rolloutScope = req.rolloutScope;
        }
        return {};
      },
      clearOverride: async (req: { key: string }) => {
        failIfSet("clearOverride");
        const f = findFlag(req.key);
        if (f) f.hasOverride = false;
        return {};
      },
    },
    // Plan console (change: add-premium-subscription). Music-admin only server-side;
    // here every mutation is applied to the seeded state so the re-lookup / re-list
    // the store performs reflects it.
    plans: {
      listPlanAudit: async (req: { userId: string }) => ({
        entries: (planAudit[req.userId] ?? []).slice().reverse(),
      }),
      lookupAccountPlan: async (req: { userId: string; handle: string }) => {
        failIfSet("lookupAccountPlan");
        const uid = resolveUser(req);
        const p = planOf(uid);
        return {
          userId: uid,
          snapshot: snapshotOf(uid),
          rows: p.rows.map((r) => ({ ...r })),
          memberships: [...p.memberships],
          // The server builds this deep link from its own project id (D5); the
          // fake mirrors a configured aggregator so the link renders in e2e.
          aggregatorCustomerUrl: `https://app.revenuecat.com/customers/proj-e2e/${uid}`,
        };
      },
      getPlansForAccounts: async (req: { userIds: string[] }) => {
        failIfSet("getPlansForAccounts");
        return {
          badges: req.userIds.map((uid) => {
            const snap = snapshotOf(uid);
            return {
              userId: uid,
              plan: snap.plan,
              trial: !!snap.trialCampaignKey,
              endsAt: snap.endsAt,
              betaKeys: snap.betas.map((b) => b.campaignKey),
            };
          }),
        };
      },
      listAccountIdsByPlan: async (req: { plan: string; betaCampaignKey: string }) => {
        failIfSet("listAccountIdsByPlan");
        const ids = byScope
          .map((a) => a.userId)
          .filter((uid) => {
            const snap = snapshotOf(uid);
            const planOk =
              req.plan === "premium" ? snap.plan === "premium" : req.plan === "trial" ? !!snap.trialCampaignKey : true;
            const betaOk = req.betaCampaignKey ? snap.betas.some((b) => b.campaignKey === req.betaCampaignKey) : true;
            return planOk && betaOk;
          });
        return { userIds: ids };
      },
      grantPremium: async (req: {
        userId: string;
        handle: string;
        endsAt?: string;
        confirmOpenEnded: boolean;
        reason: string;
      }) => {
        failIfSet("grantPremium");
        if (!req.endsAt && !req.confirmOpenEnded) {
          throw new ConnectError("open-ended grant requires confirmation", Code.FailedPrecondition);
        }
        const uid = resolveUser(req);
        const row = {
          id: `e-${Date.now()}`,
          source: "admin",
          providerRef: "",
          startsAt: nowIso(),
          endsAt: req.endsAt,
          status: "active",
        };
        planOf(uid).rows.push(row);
        recordPlanAudit(uid, "grant", undefined, req.reason);
        return { row };
      },
      revokeEntitlement: async (req: { entitlementId: string; reason: string }) => {
        failIfSet("revokeEntitlement");
        for (const [uid, p] of Object.entries(plans)) {
          const r = p.rows.find((x) => x.id === req.entitlementId);
          if (r) {
            r.status = "revoked";
            r.revokedAt = nowIso();
            recordPlanAudit(uid, "revoke_entitlement", req.entitlementId, req.reason);
          }
        }
        return {};
      },
      enrolHandle: async (req: { userId: string; handle: string; campaignKey: string; reason: string }) => {
        failIfSet("enrolHandle");
        const uid = resolveUser(req);
        const c = campaignByKey(req.campaignKey);
        if (!c || c.closedAt) throw new ConnectError("campaign not open", Code.FailedPrecondition);
        const endsAt =
          c.kind === "premium_trial" && c.durationDays
            ? new Date(Date.now() + c.durationDays * 86_400_000).toISOString()
            : undefined;
        const membership = {
          campaignKey: c.key,
          campaignName: c.name,
          kind: c.kind,
          userId: uid,
          enrolledAt: nowIso(),
          endsAt,
          source: "admin",
        };
        planOf(uid).memberships.push(membership);
        recordPlanAudit(uid, "enrol", c.key, req.reason);
        if (c.kind === "premium_trial") {
          planOf(uid).rows.push({
            id: `e-${Date.now()}`,
            source: "admin",
            providerRef: "",
            campaignId: c.key,
            startsAt: nowIso(),
            endsAt,
            status: "active",
          });
        }
        return { membership };
      },
      revokeMembership: async (req: { userId: string; handle: string; campaignKey: string; reason: string }) => {
        failIfSet("revokeMembership");
        const uid = resolveUser(req);
        const m = planOf(uid).memberships.find((x) => x.campaignKey === req.campaignKey && !x.revokedAt);
        if (m) m.revokedAt = nowIso();
        recordPlanAudit(uid, "revoke_membership", req.campaignKey, req.reason);
        return {};
      },
      createCampaign: async (req: {
        key: string;
        name: string;
        kind: string;
        durationDays?: number;
        product?: string;
      }) => {
        failIfSet("createCampaign");
        if (campaignByKey(req.key)) throw new ConnectError("key taken", Code.AlreadyExists);
        const c: E2ECampaign = {
          key: req.key,
          name: req.name,
          kind: req.kind as E2ECampaign["kind"],
          durationDays: req.durationDays,
          acceptsEnrolment: true,
          product: req.product === "lingua" ? "lingua" : "music",
        };
        campaigns.push(c);
        return { campaign: { ...c, id: c.key, createdBy: "u1", createdAt: nowIso() } };
      },
      listCampaigns: async (req: { includeClosed: boolean }) => {
        failIfSet("listCampaigns");
        return {
          campaigns: campaigns
            .filter((c) => req.includeClosed || !c.closedAt)
            .map((c) => ({ product: "music", ...c, id: c.key, createdBy: "u1", createdAt: "2026-01-01T00:00:00Z" })),
        };
      },
      closeEnrollment: async (req: { campaignKey: string }) => {
        failIfSet("closeEnrollment");
        const c = campaignByKey(req.campaignKey);
        if (c) {
          c.acceptsEnrolment = false;
          c.enrollmentClosesAt = nowIso();
        }
        return {};
      },
      closeCampaign: async (req: { campaignKey: string }) => {
        failIfSet("closeCampaign");
        const c = campaignByKey(req.campaignKey);
        if (c) {
          c.acceptsEnrolment = false;
          c.closedAt = nowIso();
          for (const p of Object.values(plans)) {
            for (const m of p.memberships) if (m.campaignKey === c.key && !m.revokedAt) m.revokedAt = c.closedAt;
          }
        }
        return {};
      },
      mintCodes: async (req: { campaignKey: string; count: number }) => {
        failIfSet("mintCodes");
        const pool = data.mintedCodes ?? ["E2E-CODE-1", "E2E-CODE-2", "E2E-CODE-3"];
        return { codes: pool.slice(0, req.count) };
      },
      revokeCodes: async () => {
        failIfSet("revokeCodes");
        return { revoked: 0 };
      },
      listMembers: async (req: { campaignKey: string }) => {
        failIfSet("listMembers");
        const members: Record<string, unknown>[] = [];
        for (const [uid, p] of Object.entries(plans)) {
          for (const m of p.memberships) if (m.campaignKey === req.campaignKey) members.push({ ...m, userId: uid });
        }
        return { members };
      },
    },
  } as unknown as Clients;

  // Web-auth (cookie) fake: sign-in mints a token and "sets the cookie" (session on);
  // refresh re-mints only while a session exists; logout ends it. `data.session` seeds
  // the boot state (an existing HttpOnly cookie) so a reload silently re-mints.
  let session = data.session ?? false;
  // Reuse the same `fail` map as the gRPC fakes, translating the Connect code to the
  // HTTP status the real web-auth surface would return.
  const codeToHttp: Record<number, number> = { 16: 401, 7: 403, 5: 404, 9: 412, 3: 400, 8: 429, 14: 503 };
  function webAuthFail(method: string): void {
    const f = data.fail?.[method];
    if (f) throw new WebAuthError(codeToHttp[f.code] ?? 500, f.message);
  }
  const webAuthClient: WebAuthClient = {
    signInLocal: async () => {
      webAuthFail("signInLocal");
      session = true;
      return { accessToken: tokens.accessToken };
    },
    signInOidc: async () => {
      webAuthFail("signInOidc");
      session = true;
      return { accessToken: tokens.accessToken };
    },
    refresh: async () => {
      // Optional latency so the boot re-mint isn't instantaneous — exercises the
      // router-install boot order (the guard must wait for the session to resolve).
      if (data.refreshDelayMs) await new Promise((r) => setTimeout(r, data.refreshDelayMs));
      if (!session) throw new WebAuthError(401, "no session");
      return { accessToken: tokens.accessToken };
    },
    logout: async () => {
      session = false;
    },
  };

  // The `.sf2` upload is an HTTP route (not a gRPC client), so route it through the
  // same seed: a successful "upload" appends the font, which the next admin-list shows.
  setUploadForTest(async (font) => {
    if (data.fail?.upload) {
      const f = data.fail.upload;
      throw new ConnectError(f.message, f.code as Code);
    }
    soundfonts.push({
      id: font.id,
      label: font.label,
      objectKey: `${font.id}.sf2`,
      instrument: font.instrument,
      license: font.license,
      attribution: font.attribution,
      hasObject: true,
    });
  });

  // "Generate sample" is likewise an HTTP route (change:
  // add-soundfont-entitlement-previews). A successful regeneration flips the font's
  // `has_preview` so the next admin-list turns its "Generate sample" slot into a play
  // button (mirroring the server storing the preview object).
  setRegeneratePreviewForTest(async (id) => {
    if (data.fail?.regeneratePreview) {
      const f = data.fail.regeneratePreview;
      throw new ConnectError(f.message, f.code as Code);
    }
    const f = soundfonts.find((s) => s.id === id);
    if (f) f.hasPreview = true;
  });

  // The score audio teaser's "Generate sample" is an HTTP route too (change:
  // add-score-daily-access-rewards). A successful regeneration flips the piece's
  // `hasPreview` (mirroring the server stamping the row's marker) so the detail view's
  // slot becomes a play button.
  setRegenerateScorePreviewForTest(async (id) => {
    if (data.fail?.regenerateScorePreview) {
      const f = data.fail.regenerateScorePreview;
      throw new ConnectError(f.message, f.code as Code);
    }
    const h = hits.find((x) => x.id === id);
    if (h) h.hasPreview = true;
    if (data.hit && data.hit.id === id) data.hit.hasPreview = true;
  });

  setClientsForTest(clients);
  setWebAuthClientForTest(webAuthClient);
}
