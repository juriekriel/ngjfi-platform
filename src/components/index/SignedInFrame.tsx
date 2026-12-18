"use client";

/**
 * The signed-in view — one frame, two tabs (locked design, Sept 2026).
 *
 * After sign-in an organisation sees exactly two tabs: its own dashboard and
 * Collab Intelligence. Both render through THIS component, so they cannot
 * drift apart: the same three figures, the same J12 matrix / Heat map
 * switch (plus an Insights view where the caller passes one — the Collab
 * tab does, the org tab doesn't), the same overlay button and the same "What does this mean?" in the
 * same places. What differs between them is only the data passed in and the
 * scope row (rooms on the org tab; the whole Collab on the other).
 *
 * Rules this component holds, whatever it is given:
 *   - every score shows its n; "of those who have completed the Jesus Following Index";
 *   - the overlay is house-level only — callers pass allowed=false for a room;
 *   - the map colours a country only if the server returned it (the country
 *     gate, 2,000 by config, is enforced in collab_intelligence());
 *   - the Unengaged matrix (0047) is its own view, never overlaid, never
 *     drawn in the J12's colours, and unlocked only where the server says so.
 */
import { useEffect, useState } from "react";
import Link from "next/link";
import type { SupabaseClient } from "@supabase/supabase-js";
import ScoreMatrix, { MatrixLegend } from "@/components/index/ScoreMatrix";
import WorldHeatMap, { type MapCountry } from "@/components/index/WorldHeatMap";
import MapTierToggle from "@/components/index/MapTierToggle";
import ConsultDrawer, { ConsultButton } from "@/components/index/ConsultDrawer";
import UnengagedMatrix, { type UnengagedData } from "@/components/index/UnengagedMatrix";
import { TIER_LABEL, fig } from "@/lib/model";
import { resolvePanels, type Panels } from "@/lib/dashboardPanels";

type Matrix = Record<string, Record<string, number | null>>;

export type FrameFigures = {
  index: number | null;
  indexNote: string;
  /** Completions shown in the second figure — on the org tab, everyone, segmented in nNote (0047). */
  n: number | null;
  nNote: string;
  /** The J12's own n (followers) when it differs from `n`. */
  scoredN?: number | null;
  activeCountries: number | null;
  countryGate: number;
};

export type FrameProps = {
  sb: SupabaseClient;
  org: { slug: string; name: string };
  active: "org" | "collab";
  email: string | null;
  title: string;
  titleRight?: React.ReactNode;
  scope: React.ReactNode;
  figures: FrameFigures;
  matrix: Matrix | null;
  /** Shown in place of the matrix when there is nothing honest to draw. */
  empty?: { title: string; body: string } | null;
  overlay: {
    /** Short name in each cell's chip, e.g. "Collab" or the org's name. */
    label: string;
    /** Button text, e.g. "Overlay the Collab". */
    button: string;
    matrix: Matrix | null;
    allowed: boolean;
    /** Why the overlay is unavailable (shown when allowed is false or matrix is null). */
    reason: string;
  };
  /** False for demo previews, where there is no signed-in member to ask. */
  consultEnabled?: boolean;
  countries: MapCountry[];
  reached?: string[];
  scopeLine: string;
  /** Replaces the figures, toolbar and view — used by the Survey settings and Share views. */
  body?: React.ReactNode;
  /**
   * A third view beside J12 matrix / Heat map. Only rendered as a tab when
   * given — Collab Intelligence passes its reach & re-engagement insights.
   */
  insights?: React.ReactNode;
  /**
   * The Unengaged matrix for this scope (house or room) — a view beside the
   * J12, unlocked at the same floor. Omit to hide the tab (Collab tab).
   */
  unengaged?: UnengagedData | null;
  unengagedScopeLine?: string;
  /** Room name when a room is selected (org tab), for the consult snapshot. */
  roomName?: string | null;
  /** Which views and tools the organisation switched on (0054). Omit = everything. */
  panels?: Panels;
  children?: React.ReactNode;
};

export default function SignedInFrame(p: FrameProps) {
  const show = p.panels ?? resolvePanels(null);
  const firstView = show.matrix ? "matrix" : p.unengaged && show.unengaged ? "unengaged" : show.heatmap ? "heatmap" : "matrix";
  const [view, setView] = useState<"matrix" | "unengaged" | "heatmap" | "insights">(firstView);
  // A choice changed (or loaded) under us: never sit on a view that is switched off.
  useEffect(() => {
    if ((view === "matrix" && !show.matrix) || (view === "heatmap" && !show.heatmap) || (view === "unengaged" && !show.unengaged)) setView(firstView);
  }, [view, show.matrix, show.heatmap, show.unengaged, firstView]);
  const [tier, setTier] = useState("formation");
  const [overlayWanted, setOverlayWanted] = useState(true);
  const [consult, setConsult] = useState(false);
  // A ?consult=1 link (the Collab's "Understanding my results" email) opens
  // "What does this mean?" straight away — on the org tab, for a member.
  useEffect(() => {
    if (p.active !== "org" || p.consultEnabled === false) return;
    const params = new URLSearchParams(window.location.search);
    if (params.get("consult") !== "1") return;
    params.delete("consult");
    const q = params.toString();
    window.history.replaceState(null, "", `${window.location.pathname}${q ? `?${q}` : ""}${window.location.hash}`);
    setConsult(true);
  }, [p.active, p.consultEnabled]);

  const overlayUsable = p.overlay.allowed && p.overlay.matrix != null;
  const overlayOn = overlayUsable && overlayWanted && view === "matrix" && (p.panels?.overlay ?? true);
  const overlayHint = !p.overlay.allowed
    ? p.overlay.reason
    : p.overlay.matrix == null
      ? p.overlay.reason
      : view !== "matrix"
        ? "Overlay works on the matrix"
        : overlayOn
          ? "Showing both, cell by cell"
          : "";

  return (
    <div className="flex min-h-screen flex-col bg-paper-deep">
      <SignedInHeader sb={p.sb} org={p.org} active={p.active} email={p.email} />

      <main className="mx-auto flex w-full max-w-6xl flex-1 flex-col gap-5 px-5 py-7 sm:px-8">
        <section className="flex flex-col gap-3">
          <div className="flex flex-wrap items-baseline justify-between gap-3">
            <h1 className="text-[24px] font-bold leading-tight tracking-tight sm:text-[26px]">{p.title}</h1>
            {p.titleRight}
          </div>
          {p.scope}
        </section>

        {p.body ?? (
          <>
        {show.figures && <div className="grid gap-2.5 sm:grid-cols-3" data-tour="figures">
          <Figure label="J12 index" note={p.figures.indexNote} value={fig(p.figures.index)} accent={p.active === "org"} />
          <Figure label="Completed the Jesus Following Index" note={p.figures.nNote} value={p.figures.n == null ? "—" : p.figures.n.toLocaleString()} />
          <Figure
            label="Countries active on the map"
            note={`a country lights up at ${p.figures.countryGate.toLocaleString()} completions`}
            value={p.figures.activeCountries == null ? "—" : String(p.figures.activeCountries)}
          />
        </div>}

        <div className="flex flex-wrap items-center justify-between gap-3">
          <div role="group" aria-label="View" data-tour="views" className="inline-flex gap-1 rounded-xl bg-rule/70 p-1">
            {show.matrix && <Seg on={view === "matrix"} onClick={() => setView("matrix")}>J12 matrix</Seg>}
            {p.unengaged && show.unengaged && <Seg on={view === "unengaged"} onClick={() => setView("unengaged")}>Unengaged matrix</Seg>}
            {show.heatmap && <Seg on={view === "heatmap"} onClick={() => setView("heatmap")}>Heat map</Seg>}
            {p.insights && <Seg on={view === "insights"} onClick={() => setView("insights")}>Insights</Seg>}
          </div>
          <div className="flex flex-wrap items-center gap-2.5">
            {show.overlay && overlayHint && <span className="text-[13px] text-ink-2">{overlayHint}</span>}
            {p.consultEnabled !== false && show.consult && <ConsultButton onClick={() => setConsult(true)} />}
            {show.overlay && <button
              type="button"
              aria-pressed={overlayOn}
              data-tour="overlay"
              disabled={!overlayUsable || view !== "matrix"}
              onClick={() => setOverlayWanted((v) => !v)}
              className={`rounded-lg px-4 py-2.5 text-[14px] font-semibold ${
                !overlayUsable || view !== "matrix"
                  ? "cursor-not-allowed border border-dashed border-rule-2 bg-paper-deep text-muted"
                  : overlayOn
                    ? "border border-ink bg-ink text-paper"
                    : "border border-rule-2 bg-plate text-ink hover:border-ink"
              }`}
            >
              {p.overlay.button}
            </button>}
          </div>
        </div>

        <div data-tour="matrix" className="flex min-h-[420px] flex-col rounded-2xl border border-rule bg-plate px-4 py-5 shadow-sm sm:px-7 sm:py-6">
          {view === "insights" && p.insights ? (
            p.insights
          ) : view === "unengaged" && p.unengaged ? (
            <UnengagedMatrix data={p.unengaged} scopeLine={p.unengagedScopeLine ?? ""} />
          ) : p.empty ? (
            <div className="flex flex-1 flex-col items-center justify-center gap-2 text-center">
              <p className="text-[20px] font-semibold">{p.empty.title}</p>
              <p className="max-w-lg text-[14.5px] leading-relaxed text-ink-2">{p.empty.body}</p>
            </div>
          ) : view === "matrix" ? (
            <div className="flex flex-col gap-3">
              {p.matrix ? (
                <ScoreMatrix
                  matrix={p.matrix}
                  compare={overlayOn ? p.overlay.matrix : null}
                  compareLabel={overlayOn ? p.overlay.label : undefined}
                  showDelta={p.active === "org"}
                />
              ) : (
                <p className="py-16 text-center text-[14.5px] text-ink-2">Nothing to show yet.</p>
              )}
              <div className="flex flex-wrap items-center justify-between gap-3 pt-1">
                <span className="text-[13px] text-ink-2">{p.scopeLine}</span>
                <MatrixLegend />
              </div>
            </div>
          ) : (
            <div className="flex flex-col gap-4">
              <MapTierToggle tier={tier} onChange={setTier} className="rounded-full px-3.5 py-1.5 text-[13px]" />
              <WorldHeatMap countries={p.countries} tier={tier} reached={p.reached} gate={p.figures.countryGate} />
              <p className="text-[13px] leading-relaxed text-ink-2">
                {p.active === "org" && p.reached && p.reached.length > 0
                  ? `Outlined countries are where your links reached. They are colored once ${p.figures.countryGate.toLocaleString()} people there, through any organization, have completed the Jesus Following Index. Your responses count toward that.`
                  : `A country stays gray until ${p.figures.countryGate.toLocaleString()} people there have completed the Jesus Following Index. Each country is checked on its own.`}
              </p>
            </div>
          )}
        </div>

          </>
        )}

        {p.children}
      </main>

      <footer className="border-t border-rule bg-plate">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-2 px-5 py-4 sm:px-8">
          <span className="text-[13px] text-ink-2">Of those who have completed the Jesus Following Index · aggregates only, never an individual answer</span>
          <span className="font-mono text-[11.5px] text-ink-2">powered by The Jesus Following Index · jfindx.org</span>
        </div>
      </footer>

      {consult && (
        <ConsultDrawer
          sb={p.sb}
          orgSlug={p.org.slug}
          email={p.email}
          onClose={() => setConsult(false)}
          view={{
            tab: p.active,
            orgName: p.org.name,
            roomName: p.roomName ?? null,
            view,
            tier,
            tierLabel: TIER_LABEL[tier] ?? tier,
            overlay: overlayOn,
            n: view === "unengaged" && p.unengaged ? p.unengaged.n : p.figures.scoredN ?? p.figures.n,
          }}
        />
      )}
    </div>
  );
}

export function Figure({ label, note, value, accent = false }: { label: string; note: string; value: string; accent?: boolean }) {
  return (
    <div className="flex items-baseline justify-between gap-3 rounded-2xl border border-rule bg-plate px-4 py-4 sm:px-5">
      <div className="min-w-0">
        <p className="font-mono text-[11px] uppercase tracking-[0.06em] text-ink-2">{label}</p>
        <p className="mt-1 text-[13px] text-ink-2">{note}</p>
      </div>
      <span className={`shrink-0 text-[32px] font-bold tracking-tight ${accent ? "text-emerald-deep" : "text-ink"}`}>{value}</span>
    </div>
  );
}

export function Seg({ on, onClick, children }: { on: boolean; onClick: () => void; children: React.ReactNode }) {
  return (
    <button
      type="button"
      aria-pressed={on}
      onClick={onClick}
      className={`rounded-lg px-4 py-2 text-[14px] font-semibold ${on ? "bg-plate text-ink shadow-sm" : "text-ink-2 hover:text-ink"}`}
    >
      {children}
    </button>
  );
}

/**
 * The organisation's brand at the top — white-label means theirs — and the
 * two tabs (a third, Ministry Suite, only where suite_access() allows it). Branding is read from the organisation's public row (the
 * same columns the respondent survey already reads).
 */
export function SignedInHeader({
  sb,
  org,
  active,
  email,
}: {
  sb: SupabaseClient;
  org: { slug: string; name: string };
  active: "org" | "collab" | "suite";
  email: string | null;
}) {
  // Door 4 (0068): the Ministry Suite tab exists only for someone the database
  // lets in — platform administrators, or an invited organisation's team.
  // Before 0068 is applied the call fails and the tab simply isn't there.
  const [suiteOpen, setSuiteOpen] = useState(false);
  useEffect(() => {
    let live = true;
    sb.rpc("suite_access", { p_org_slug: org.slug }).then(
      ({ data }) => live && setSuiteOpen(Boolean((data as { allowed?: boolean } | null)?.allowed)),
      () => undefined,
    );
    return () => {
      live = false;
    };
  }, [sb, org.slug]);
  const [brand, setBrand] = useState<{ logo_url: string | null; brand_color: string | null; status?: string } | null>(null);

  useEffect(() => {
    sb.from("organisations")
      .select("logo_url,brand_color,status")
      .eq("slug", org.slug)
      .maybeSingle()
      .then(({ data }) => data && setBrand(data as { logo_url: string | null; brand_color: string | null; status?: string }));
  }, [sb, org.slug]);

  return (
    <header className="border-b border-rule bg-plate" style={{ paddingTop: "env(safe-area-inset-top, 0px)" }}>
      <div className="mx-auto flex max-w-6xl flex-wrap items-stretch justify-between gap-x-6 px-5 sm:px-8">
        <div className="flex flex-wrap items-stretch gap-x-8">
          <div className="flex items-center gap-3 py-3">
            {brand?.logo_url ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={brand.logo_url} alt="" className="h-9 w-9 rounded-lg object-contain" />
            ) : (
              <span
                aria-hidden
                className="flex h-9 w-9 items-center justify-center rounded-lg text-[16px] font-bold text-plate"
                style={{ background: brand?.brand_color || "rgb(var(--c-ink))" }}
              >
                {org.name.slice(0, 1)}
              </span>
            )}
            <span className="text-[17px] font-bold tracking-tight">{org.name}</span>
          </div>
          <nav aria-label="Dashboards" className="flex items-stretch gap-1">
            <Tab href={`/${org.slug}/dashboard`} on={active === "org"}><span className="sm:hidden">Dashboard</span><span className="hidden sm:inline">{org.name} dashboard</span></Tab>
            <Tab href="/intelligence" on={active === "collab"}><span className="sm:hidden">Collab</span><span className="hidden sm:inline">Collab Intelligence</span></Tab>
            {(suiteOpen || active === "suite") && (
              <Tab href={`/${org.slug}/suite`} on={active === "suite"}><span className="sm:hidden">Suite</span><span className="hidden sm:inline">Ministry Suite</span></Tab>
            )}
          </nav>
        </div>
        <div className="flex items-center gap-2 py-3">
          {/* Survey settings lives beside "+ New link" (RoomCards) — one entry
              point, not two. The header keeps a way home to the platform. */}
          {active !== "collab" && (
            <Link href="/" className="whitespace-nowrap px-3 py-2.5 text-[14px] font-semibold text-ink-2 no-underline hover:text-ink">
              ← Back to the Jesus Following Index
            </Link>
          )}
          {email && <span className="hidden rounded-lg border border-rule-2 px-3 py-2 text-[13px] text-ink-2 sm:inline">{email}</span>}
        </div>
      </div>
      {brand?.status === "pending" && (
        <div className="border-t border-rule bg-navy/10 px-5 py-2.5 text-center text-[13.5px] text-ink sm:px-8">
          <b>Waiting for approval.</b> Set up your links, branding and team now. The survey starts
          accepting responses once the Collab approves {org.name}.
        </div>
      )}
      {(brand?.status === "paused" || brand?.status === "closed") && (
        <div className="border-t border-rule bg-vermillion/10 px-5 py-2.5 text-center text-[13.5px] text-ink sm:px-8">
          <b>{brand.status === "paused" ? "Collection is paused." : "This organization is closed."}</b> The survey
          isn&apos;t accepting responses. Your results stay here.
        </div>
      )}
    </header>
  );
}

function Tab({ href, on, children }: { href: string; on: boolean; children: React.ReactNode }) {
  return (
    <Link
      href={href}
      aria-current={on ? "page" : undefined}
      className={`flex min-h-[48px] items-center whitespace-nowrap border-b-[3px] px-3.5 text-[15px] no-underline ${
        on ? "border-emerald font-bold text-ink" : "border-transparent font-semibold text-ink-2 hover:text-ink"
      }`}
    >
      {children}
    </Link>
  );
}
