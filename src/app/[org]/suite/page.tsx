"use client";

/**
 * The Ministry Suite (Door 4, migration 0068) — one place where a church or
 * ministry keeps the totals it already counts, beside its Jesus Following
 * Index results, and asks once a year why the numbers moved.
 *
 * Who gets in is decided only in the database (suite_access()): platform
 * administrators, or an organisation whose activity_suite_enabled flag is on.
 * Anyone else gets the same plain "not found" a missing page gets — the door
 * does not announce itself.
 *
 * Counts only. No field here takes a person; the note fields say so.
 */
import { useCallback, useEffect, useMemo, useState } from "react";
import Link from "next/link";
import type { SupabaseClient } from "@supabase/supabase-js";
import { getSupabaseBrowser } from "@/lib/supabaseClient";
import { SignedInHeader } from "@/components/index/SignedInFrame";
import { Footer, Masthead } from "@/components/site/Chrome";
import { DEMO_WORDS } from "@/components/site/DataLabel";
import { instrument } from "@/lib/instrument";
import { MUTED, TIERS, TIER_LABEL, delta as baseDelta } from "@/lib/model";
import {
  FLAT,
  KIND_LABEL,
  num,
  SECTION_LABEL,
  ageBandsFrom,
  countsPayload,
  coverageLine,
  indexUsable,
  pctChange,
  pctText,
  reflectionPrompts,
  sectionTotal,
  tierRows,
  tierTracks,
  trackReading,
  type Movement,
  type SuiteMeasure,
  type SuiteOverview,
  type SuiteYearsData,
  type TierTrack,
} from "@/lib/suite";

const MODEL = { tiers: TIERS, labels: TIER_LABEL };
/** The site's delta, except a move smaller than FLAT reads "held", not "▲ 0.0". */
const delta = (d: number | null | undefined) => (d != null && Math.abs(d) < FLAT ? { text: "held", colour: MUTED } : baseDelta(d));
const AGE_BANDS = ageBandsFrom(instrument.items as unknown as Parameters<typeof ageBandsFrom>[0]);

type Access = {
  allowed: boolean;
  admin_preview?: boolean;
  org?: { slug: string; short_name: string | null; name: string; is_demo: boolean };
};
type Series = { id: string; name: string; kind: "gathering" | "event" | "group"; cadence: string | null };
type Setup = { measures: SuiteMeasure[]; series: Series[] };
type View = "overview" | "alongside" | "record" | "reflection" | "setup";

const today = () => new Date().toISOString().slice(0, 10);

export default function SuitePage({ params }: { params: { org: string } }) {
  const sb = useMemo(() => getSupabaseBrowser(), []);
  const [state, setState] = useState<"loading" | "closed" | "open">("loading");
  const [access, setAccess] = useState<Access | null>(null);
  const [email, setEmail] = useState<string | null>(null);

  useEffect(() => {
    (async () => {
      if (!sb) return setState("closed");
      const { data: u } = await sb.auth.getUser();
      if (!u.user) return setState("closed");
      setEmail(u.user.email ?? null);
      const { data, error } = await sb.rpc("suite_access", { p_org_slug: params.org });
      const a = (data as Access | null) ?? { allowed: false };
      if (error || !a.allowed || !a.org) return setState("closed");
      setAccess(a);
      setState("open");
    })();
  }, [sb, params.org]);

  if (state === "loading")
    return <main className="mx-auto max-w-6xl px-5 py-16 text-[15px] text-muted sm:px-8">Loading…</main>;
  if (state === "closed" || !sb || !access?.org) return <NotFound />;
  return <Suite sb={sb} org={access.org} preview={Boolean(access.admin_preview)} email={email} />;
}

/** Exactly what a missing page says. Nothing about a door. */
function NotFound() {
  return (
    <div className="flex min-h-screen flex-col bg-paper">
      <Masthead />
      <main className="mx-auto w-full max-w-3xl flex-1 px-5 py-20 sm:px-8">
        <h1 className="text-[28px] font-bold tracking-tight">This page could not be found.</h1>
        <p className="mt-3 text-[15px] text-ink-2">
          <Link href="/" className="font-semibold">Go to the Jesus Following Index →</Link>
        </p>
      </main>
      <Footer />
    </div>
  );
}

function Suite({ sb, org, preview, email }: { sb: SupabaseClient; org: NonNullable<Access["org"]>; preview: boolean; email: string | null }) {
  const slug = org.slug;
  const [view, setView] = useState<View>("overview");
  const [year, setYear] = useState(new Date().getFullYear());
  const [ov, setOv] = useState<SuiteOverview | null>(null);
  const [setup, setSetup] = useState<Setup | null>(null);
  const [err, setErr] = useState<string | null>(null);

  const load = useCallback(async () => {
    const [o, s] = await Promise.all([
      sb.rpc("suite_overview", { p_org_slug: slug, p_year: year }),
      sb.rpc("suite_setup", { p_org_slug: slug }),
    ]);
    if (o.error || s.error) setErr((o.error ?? s.error)!.message);
    else setErr(null);
    if (o.data) setOv(o.data as SuiteOverview);
    if (s.data) setSetup(s.data as Setup);
  }, [sb, slug, year]);

  useEffect(() => {
    load();
  }, [load]);

  const tabs: { key: View; label: string }[] = [
    { key: "overview", label: "Overview" },
    { key: "alongside", label: "Counts and Index" },
    { key: "record", label: "Record counts" },
    { key: "reflection", label: "Reflection" },
    { key: "setup", label: "Setup" },
  ];

  return (
    <div className="flex min-h-screen flex-col bg-paper-deep">
      <SignedInHeader sb={sb} org={{ slug, name: org.name }} active="suite" email={email} />
      {preview && (
        <div className="border-b border-rule bg-violet/10 px-5 py-2.5 text-center text-[13.5px] text-ink sm:px-8">
          <b>Door 4 · administrator preview.</b> Only platform administrators can see this page. {org.name}&apos;s own team
          can&apos;t, until the Suite is opened to them from the Console.
        </div>
      )}
      {org.is_demo && (
        <div className="border-b border-rule bg-plate px-5 py-2 text-center text-[13px] text-ink-2 sm:px-8">{DEMO_WORDS}</div>
      )}

      <main className="mx-auto flex w-full max-w-6xl flex-1 flex-col gap-6 px-5 py-7 sm:px-8">
        <section className="flex flex-wrap items-end justify-between gap-3">
          <div>
            <p className="figcap">Ministry Suite · {year}</p>
            <h1 className="mt-1 text-[24px] font-bold leading-tight tracking-tight sm:text-[26px]">{org.name} · your year at a glance</h1>
            <p className="mt-1 max-w-measure text-[14px] text-ink-2">
              Counts are what your team recorded. Index results are reported only for those who have completed the Jesus Following Index.
            </p>
          </div>
          <label className="flex items-center gap-2 text-[13px] text-ink-2">
            Year
            <select value={year} onChange={(e) => setYear(Number(e.target.value))}
              className="rounded-lg border border-rule-2 bg-plate px-2.5 py-1.5 text-[14px] font-semibold text-ink">
              {[0, 1, 2].map((d) => new Date().getFullYear() - d).map((y) => <option key={y} value={y}>{y}</option>)}
            </select>
          </label>
        </section>

        <nav aria-label="Ministry Suite" className="flex flex-wrap gap-1 border-b border-rule">
          {tabs.map((t) => (
            <button key={t.key} type="button" onClick={() => setView(t.key)} aria-current={view === t.key ? "page" : undefined}
              className={`min-h-[44px] border-b-[3px] px-3.5 text-[15px] ${view === t.key ? "border-emerald font-bold text-ink" : "border-transparent font-semibold text-ink-2 hover:text-ink"}`}>
              {t.label}
            </button>
          ))}
          <Link href={`/${slug}/dashboard`} className="flex min-h-[44px] items-center px-3.5 text-[15px] font-semibold text-ink-2 no-underline hover:text-ink">
            Index results →
          </Link>
        </nav>

        {err && <p className="rounded-xl border border-vermillion/40 bg-vermillion/5 px-4 py-3 text-[14px] text-ink">{err}</p>}

        {!ov || !setup ? (
          <p className="text-[15px] text-muted">Loading…</p>
        ) : view === "overview" ? (
          <Overview ov={ov} onRecord={() => setView("record")} onReflect={() => setView("reflection")} sb={sb} slug={slug} onChanged={load} />
        ) : view === "alongside" ? (
          <Alongside sb={sb} slug={slug} year={year} onReflect={() => setView("reflection")} />
        ) : view === "record" ? (
          <Record sb={sb} slug={slug} setup={setup} onSaved={load} onSetup={() => setView("setup")} />
        ) : view === "reflection" ? (
          <Reflection sb={sb} slug={slug} ov={ov} onChanged={load} />
        ) : (
          <SetupView sb={sb} slug={slug} setup={setup} onChanged={load} />
        )}

        <footer className="mt-4 flex flex-wrap justify-between gap-2 border-t border-rule pt-4 text-[12.5px] text-muted">
          <span>Counts are recorded by your team and stay with your organization. Nothing here is about an individual.</span>
          <span>Powered by the Jesus Following Index</span>
        </footer>
      </main>
    </div>
  );
}

/* ── shared bits ─────────────────────────────────────────────────────── */

function Card({ title, right, children, className = "" }: { title?: string; right?: React.ReactNode; children: React.ReactNode; className?: string }) {
  return (
    <section className={`rounded-xl border border-rule bg-plate p-5 shadow-sm ${className}`}>
      {(title || right) && (
        <header className="mb-3 flex flex-wrap items-baseline justify-between gap-2">
          {title && <h2 className="text-[17px] font-bold tracking-tight">{title}</h2>}
          {right}
        </header>
      )}
      {children}
    </section>
  );
}

function Figure({ label, value, note, sub }: { label: string; value: string; note?: string; sub?: string }) {
  return (
    <div className="rounded-xl border border-rule bg-plate p-4 shadow-sm">
      <p className="figcap">{label}</p>
      <p className="tabular mt-1 text-[32px] font-bold leading-none">{value}</p>
      {note && <p className="mt-2 text-[13px] text-ink-2">{note}</p>}
      {sub && <p className="mt-1 text-[12.5px] text-muted">{sub}</p>}
    </div>
  );
}

const inputCls = "min-h-[44px] rounded-lg border border-rule-2 bg-plate px-3 text-[15px] text-ink";
const btnCls = "min-h-[44px] rounded-lg bg-ink px-4 text-[14px] font-semibold text-plate hover:opacity-90 disabled:opacity-50";
const btnQuiet = "min-h-[40px] rounded-lg border border-rule-2 bg-plate px-3 text-[13.5px] font-semibold text-ink-2 hover:border-ink hover:text-ink";

/* ── Overview ────────────────────────────────────────────────────────── */

function Overview({ ov, onRecord, onReflect, sb, slug, onChanged }: {
  ov: SuiteOverview; onRecord: () => void; onReflect: () => void; sb: SupabaseClient; slug: string; onChanged: () => void;
}) {
  const rows = tierRows(ov, MODEL);
  const idx = ov.index.this;
  const usable = indexUsable(idx);
  const responses = sectionTotal(ov, "responses");
  const responsesBefore = sectionTotal(ov, "responses", "prior");
  const coverage = coverageLine(ov);
  const nothingYet = ov.this.meetings === 0;

  return (
    <div className="flex flex-col gap-5">
      {nothingYet && (
        <Card>
          <p className="text-[15px] text-ink">Nothing recorded for {ov.year} yet.</p>
          <p className="mt-1 text-[14px] text-ink-2">Add your gatherings in Setup, then record each week&apos;s totals. It takes under a minute.</p>
          <button type="button" className={`${btnCls} mt-3`} onClick={onRecord}>Record counts</button>
        </Card>
      )}

      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Figure label="Avg weekly headcount" value={num(ov.this.avg_weekly_headcount)}
          note={pctText(pctChange(ov.this.avg_weekly_headcount, ov.prior.avg_weekly_headcount), ov.year_to_date)}
          sub={`Recorded by your team · ${ov.this.weeks_recorded} week${ov.this.weeks_recorded === 1 ? "" : "s"}`} />
        <Figure label="First-time guests" value={num(ov.this.totals.first_time_guests ?? null)}
          note={pctText(pctChange(ov.this.totals.first_time_guests, ov.prior.totals.first_time_guests), ov.year_to_date)} />
        <Figure label="Responses recorded" value={responses.toLocaleString()} note={pctText(pctChange(responses, responsesBefore), ov.year_to_date)}
          sub={ov.measures.filter((m) => m.section === "responses" && ov.this.totals[m.key]).map((m) => `${ov.this.totals[m.key]} ${m.label.toLowerCase()}`).join(" · ") || undefined} />
        <Figure label={`Jesus Following Index · ${ov.year}`} value={usable ? (idx.index as number).toFixed(1) : "—"}
          note={usable ? `n ${idx.n} · of those who have completed it` : `${idx.n ?? 0} of ${idx.min_group_n ?? 10} needed before a score`}
          sub="Scale 1–5" />
      </div>

      <div className="grid gap-5 lg:grid-cols-[1.7fr_1fr]">
        <div className="flex flex-col gap-5">
          <Card title="Your counts and the Jesus Following Index, tier by tier"
            right={<button type="button" className={btnQuiet} onClick={onReflect}>Reflect on the year →</button>}>
            <p className="mb-3 text-[13px] text-ink-2">
              Left: what you counted. Right: your Jesus Following Index tier score, 1–5, {usable ? `n ${idx.n}` : "not shown below the floor"}. Side by side, never divided.
            </p>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[560px] border-collapse text-[14px]">
                <thead>
                  <tr className="figcap text-left">
                    <th scope="col" className="border-b border-rule py-2 pr-2 font-normal">Tier</th>
                    <th scope="col" className="border-b border-rule px-2 py-2 font-normal">What you counted</th>
                    <th scope="col" className="w-[40%] border-b border-rule px-2 py-2 font-normal">Index tier score</th>
                  </tr>
                </thead>
                <tbody>
                  {rows.map((r) => {
                    const d = delta(r.scoreDelta);
                    return (
                      <tr key={r.tier}>
                        <th scope="row" className="border-b border-rule py-3 pr-2 text-left font-semibold">{TIER_LABEL[r.tier]}</th>
                        <td className="border-b border-rule px-2 py-3">
                          {r.measure ? (
                            <>
                              <span className="tabular text-[16px] font-bold">{num(r.count)}</span>{" "}
                              <span className="text-ink-2">{r.measure.label.toLowerCase()}</span>
                              <div className="text-[12px] text-muted">{pctText(r.countPct, ov.year_to_date)}</div>
                            </>
                          ) : (
                            <span className="text-muted">No measure tagged to this tier</span>
                          )}
                        </td>
                        <td className="border-b border-rule px-2 py-3">
                          {r.score == null ? (
                            <span className="text-muted">—</span>
                          ) : (
                            <div className="flex items-center gap-3">
                              <div className="h-2.5 flex-1 overflow-hidden rounded bg-paper-deep">
                                <div className="h-2.5 rounded bg-emerald" style={{ width: `${(r.score / 5) * 100}%` }} />
                              </div>
                              <span className="tabular w-8 font-bold">{r.score.toFixed(1)}</span>
                              <span className="tabular w-12 text-[12px]" style={{ color: d.colour }}>{d.text}</span>
                            </div>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          </Card>

          <Card title="Weekly headcount, with what you changed" right={<span className="figcap">Gatherings · {ov.year}</span>}>
            <WeeklyChart ov={ov} />
          </Card>
        </div>

        <div className="flex flex-col gap-5">
          <Card title="Recently recorded" right={<button type="button" className={btnQuiet} onClick={onRecord}>+ Record</button>}>
            {ov.recent.length ? (
              <ul className="flex flex-col gap-2 text-[14px]">
                {ov.recent.map((r) => (
                  <li key={`${r.series_id}-${r.date}`} className="flex justify-between gap-2">
                    <span>{r.series} · {new Date(r.date + "T00:00:00").toLocaleDateString(undefined, { day: "numeric", month: "short" })}</span>
                    <span className="tabular text-ink-2">{r.headcount != null ? `${r.headcount} present` : "recorded"}</span>
                  </li>
                ))}
              </ul>
            ) : (
              <p className="text-[14px] text-muted">Nothing recorded yet.</p>
            )}
          </Card>

          <Milestones ov={ov} sb={sb} slug={slug} onChanged={onChanged} />

          <Card title="How many took part">
            <p className="text-[14px] text-ink">{coverage ?? "Shown once you have both a headcount and an Index wave this year."}</p>
            <p className="mt-1.5 text-[12.5px] text-muted">This shows reach, not how representative the results are.</p>
          </Card>
        </div>
      </div>
    </div>
  );
}

function WeeklyChart({ ov }: { ov: SuiteOverview }) {
  const pts = ov.this.weekly;
  if (pts.length < 2) return <p className="text-[14px] text-muted">A line appears once two weeks of gatherings are recorded.</p>;
  const W = 720, H = 200, L = 40, R = 12, T = 16, B = 28;
  const t0 = Date.parse(`${ov.year}-01-01`), t1 = Date.parse(`${ov.year}-12-31`);
  const max = Math.max(...pts.map((p) => p.headcount)) * 1.1 || 1;
  const x = (d: string) => L + ((Date.parse(d) - t0) / (t1 - t0)) * (W - L - R);
  const y = (v: number) => T + (1 - v / max) * (H - T - B);
  const line = pts.map((p) => `${x(p.week).toFixed(1)},${y(p.headcount).toFixed(1)}`).join(" ");
  const months = ["Jan", "Apr", "Jul", "Oct"];
  return (
    <svg viewBox={`0 0 ${W} ${H}`} role="img" aria-label={`Weekly headcount across ${ov.year}, ${pts.length} weeks recorded, with ${ov.milestones.length} changes marked`} className="h-auto w-full">
      <line x1={L} x2={W - R} y1={H - B} y2={H - B} stroke="rgb(var(--c-rule))" />
      <text x={L - 6} y={y(max / 1.1) + 4} textAnchor="end" fontSize="11" fill="rgb(var(--c-muted))">{Math.round(max / 1.1)}</text>
      <text x={L - 6} y={H - B + 4} textAnchor="end" fontSize="11" fill="rgb(var(--c-muted))">0</text>
      {months.map((m, i) => (
        <text key={m} x={x(`${ov.year}-${String(i * 3 + 1).padStart(2, "0")}-01`)} y={H - 8} fontSize="11" fill="rgb(var(--c-muted))">{m}</text>
      ))}
      {ov.milestones.map((m) => (
        <g key={m.id}>
          <line x1={x(m.date)} x2={x(m.date)} y1={T} y2={H - B} stroke="rgb(var(--c-violet))" strokeDasharray="3 4" />
          <circle cx={x(m.date)} cy={T} r="4" fill="rgb(var(--c-violet))"><title>{m.title}</title></circle>
        </g>
      ))}
      <polyline points={line} fill="none" stroke="rgb(var(--c-emerald))" strokeWidth="2.5" strokeLinejoin="round" />
    </svg>
  );
}

function Milestones({ ov, sb, slug, onChanged }: { ov: SuiteOverview; sb: SupabaseClient; slug: string; onChanged: () => void }) {
  const [adding, setAdding] = useState(false);
  const [date, setDate] = useState(today());
  const [title, setTitle] = useState("");
  const [tier, setTier] = useState("");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  async function add() {
    setBusy(true);
    const { error } = await sb.rpc("suite_add_milestone", { p_org_slug: slug, p_date: date, p_title: title, p_note: null, p_tier: tier || null });
    setBusy(false);
    if (error) return setErr(error.message);
    setTitle("");
    setAdding(false);
    onChanged();
  }

  return (
    <Card title="What you changed" right={!adding && <button type="button" className={btnQuiet} onClick={() => setAdding(true)}>+ Add</button>}>
      {adding && (
        <div className="mb-4 flex flex-col gap-2 rounded-lg border border-rule p-3">
          <label className="flex flex-col gap-1 text-[13px] text-ink-2">What changed
            <input className={inputCls} value={title} maxLength={120} onChange={(e) => setTitle(e.target.value)} placeholder="Moved youth night to Fridays" />
          </label>
          <div className="grid grid-cols-2 gap-2">
            <label className="flex flex-col gap-1 text-[13px] text-ink-2">When
              <input type="date" className={inputCls} value={date} onChange={(e) => setDate(e.target.value)} />
            </label>
            <label className="flex flex-col gap-1 text-[13px] text-ink-2">Tier (optional)
              <select className={inputCls} value={tier} onChange={(e) => setTier(e.target.value)}>
                <option value="">None</option>
                {TIERS.map((t) => <option key={t} value={t}>{TIER_LABEL[t]}</option>)}
              </select>
            </label>
          </div>
          <p className="text-[12px] text-muted">Describe what you changed, never who. No names, please.</p>
          {err && <p className="text-[13px] text-vermillion">{err}</p>}
          <div className="flex gap-2">
            <button type="button" className={btnCls} disabled={busy || !title.trim()} onClick={add}>Save</button>
            <button type="button" className={btnQuiet} onClick={() => setAdding(false)}>Cancel</button>
          </div>
        </div>
      )}
      {ov.milestones.length ? (
        <ol className="flex flex-col gap-3 text-[14px]">
          {ov.milestones.map((m) => (
            <li key={m.id}>
              <span className="figcap">{new Date(m.date + "T00:00:00").toLocaleDateString(undefined, { month: "short", year: "numeric" })}{m.tier ? ` · ${TIER_LABEL[m.tier]}` : ""}</span>
              <div>{m.title}</div>
            </li>
          ))}
        </ol>
      ) : (
        !adding && <p className="text-[14px] text-muted">Note what you change as you go: it&apos;s how the year&apos;s numbers get explained later.</p>
      )}
    </Card>
  );
}

/* ── Counts and Index: several years side by side (0069) ──────────────── */

const MOVE_STYLE: Record<Movement, string> = {
  together: "bg-emerald/10 text-ink border-emerald/40",
  "both-held": "bg-paper-deep text-ink-2 border-rule",
  "counts-only": "bg-violet/10 text-ink border-violet/40",
  "index-only": "bg-violet/10 text-ink border-violet/40",
  apart: "bg-violet/10 text-ink border-violet/40",
  unknown: "bg-paper-deep text-muted border-rule",
};
const ASKS: Movement[] = ["counts-only", "index-only", "apart"];

function Alongside({ sb, slug, year, onReflect }: { sb: SupabaseClient; slug: string; year: number; onReflect: () => void }) {
  const [d, setD] = useState<SuiteYearsData | null>(null);
  const [err, setErr] = useState<string | null>(null);
  useEffect(() => {
    let live = true;
    sb.rpc("suite_years", { p_org_slug: slug, p_from: year - 2, p_to: year }).then(({ data, error }) => {
      if (!live) return;
      if (error) setErr(error.message);
      else setD(data as SuiteYearsData);
    });
    return () => {
      live = false;
    };
  }, [sb, slug, year]);

  if (err) return <p className="text-[14px] text-vermillion">{err}</p>;
  if (!d) return <p className="text-[15px] text-muted">Loading…</p>;

  const tracks = tierTracks(d, MODEL);
  const last = tracks.find((t) => t.last)?.last;
  const together = tracks.filter((t) => t.last?.move.kind === "together").length;
  const asks = tracks.filter((t) => t.last && ASKS.includes(t.last.move.kind));

  return (
    <div className="flex flex-col gap-5">
      <Card>
        <p className="figcap">How your counts and the Jesus Following Index moved{last ? ` · ${last.from} to ${last.to}` : ""}</p>
        <p className="mt-2 text-[19px] font-bold leading-snug tracking-tight">
          {last
            ? `${together} of 4 tiers moved together with what you counted. ${asks.length ? `${asks.map((t) => TIER_LABEL[t.tier]).join(" and ")} didn't: ${asks.map((t) => t.last!.move.label).join("; ")}.` : "None parted ways."}`
            : "Two years of counts and Index results are needed to compare."}
        </p>
        <p className="mt-2 max-w-measure text-[14px] text-ink-2">
          Each tier sets what you counted (bars, its own scale) beside the Jesus Following Index tier score of those who completed it (dots, 1–5).
          They are read side by side, never divided. Moving together doesn&apos;t prove one caused the other; moving apart is a question, not a verdict.
        </p>
        {d.year_to_date && (
          <p className="mt-1.5 text-[13px] text-muted">
            Counts run 1 January to {d.year_to_date} in every year, so a year still running is compared like with like. Index scores are each year&apos;s wave.
          </p>
        )}
        {asks.length > 0 && <button type="button" className={`${btnQuiet} mt-3`} onClick={onReflect}>Ask about it in Reflection →</button>}
      </Card>

      <div className="grid gap-5 lg:grid-cols-2">
        {tracks.map((t) => <TrackCard key={t.tier} t={t} ask={!!t.last && ASKS.includes(t.last.move.kind)} />)}
      </div>

      <Card title="What you changed, by year">
        <div className="grid gap-4 sm:grid-cols-3">
          {d.years.map((y) => {
            const ms = d.milestones.filter((m) => m.date.startsWith(String(y.year)));
            return (
              <div key={y.year}>
                <p className="figcap">{y.year}</p>
                {ms.length ? (
                  <ul className="mt-1.5 flex flex-col gap-1.5 text-[14px]">
                    {ms.map((m) => <li key={m.id}>{m.title}{m.tier && <span className="text-muted"> · {TIER_LABEL[m.tier]}</span>}</li>)}
                  </ul>
                ) : (
                  <p className="mt-1.5 text-[14px] text-muted">Nothing noted.</p>
                )}
              </div>
            );
          })}
        </div>
      </Card>
    </div>
  );
}

function TrackCard({ t, ask }: { t: TierTrack; ask: boolean }) {
  // Two bands on the same year columns: the Jesus Following Index tier score
  // (1–5) on top, what was counted below. Never drawn on one scale.
  const W = 440, L = 12, R = 12, IT = 44, IH = 54, CT = IT + IH + 58, CH = 60, H = CT + CH + 30;
  const n = t.points.length;
  const slot = (W - L - R) / n;
  const cx = (i: number) => L + slot * i + slot / 2;
  const maxC = Math.max(1, ...t.points.map((p) => p.count ?? 0));
  const barH = (v: number) => (v / maxC) * CH;
  const yS = (s: number) => IT + (1 - (s - 1) / 4) * IH;
  const scored = t.points.map((p, i) => ({ ...p, i })).filter((p) => p.score != null);
  const move = t.last?.move ?? { kind: "unknown" as Movement, label: "Not enough to compare" };
  return (
    <section className={`rounded-xl border bg-plate p-5 shadow-sm ${ask ? "border-violet/60 ring-1 ring-violet/30" : "border-rule"}`}>
      <header className="flex flex-wrap items-start justify-between gap-2">
        <div>
          <h2 className="text-[17px] font-bold tracking-tight">{TIER_LABEL[t.tier]}</h2>
          <p className="text-[13px] text-ink-2">{t.measure ? t.measure.label : "Nothing counted at this tier yet"}{t.measure?.rollup === "latest" ? " · latest count each year" : ""}</p>
        </div>
        <span className={`rounded-full border px-2.5 py-1 text-[12.5px] font-semibold ${MOVE_STYLE[move.kind]}`}>{move.label}</span>
      </header>
      <svg viewBox={`0 0 ${W} ${H}`} role="img" className="mt-3 h-auto w-full"
        aria-label={`${TIER_LABEL[t.tier]}: ${t.points.map((p) => `${p.year} counted ${p.count ?? "none"}, Index ${p.score?.toFixed(1) ?? "not shown"}`).join("; ")}`}>
        <text x={L} y={15} fontSize="13" fill="rgb(var(--c-violet-deeper))">Jesus Following Index · {TIER_LABEL[t.tier]} tier, 1–5</text>
        <line x1={L} x2={W - R} y1={IT + IH} y2={IT + IH} stroke="rgb(var(--c-rule))" strokeDasharray="2 3" />
        <text x={L} y={CT - 30} fontSize="13" fill="rgb(var(--c-ink-2))">{t.measure ? `What you counted · ${t.measure.label.toLowerCase()}` : "What you counted"}</text>
        <line x1={L} x2={W - R} y1={CT + CH} y2={CT + CH} stroke="rgb(var(--c-rule))" />
        {scored.length > 1 && (
          <polyline points={scored.map((p) => `${cx(p.i)},${yS(p.score!)}`).join(" ")} fill="none" stroke="rgb(var(--c-violet))" strokeWidth="2.5" />
        )}
        {t.points.map((p, i) => (
          <g key={p.year}>
            {p.score != null ? (
              <>
                <circle cx={cx(i)} cy={yS(p.score)} r="5" fill="rgb(var(--c-violet))" stroke="rgb(var(--c-plate))" strokeWidth="2" />
                <text x={cx(i)} y={yS(p.score) - 11} textAnchor="middle" fontSize="16" fontWeight="700" fill="rgb(var(--c-violet-deeper))">{p.score.toFixed(1)}</text>
              </>
            ) : (
              <text x={cx(i)} y={IT + IH / 2} textAnchor="middle" fontSize="13" fill="rgb(var(--c-muted))">{p.usable ? "no score" : `n ${p.n ?? 0}, too few`}</text>
            )}
            {p.count != null && (
              <>
                <rect x={cx(i) - slot * 0.22} y={CT + CH - barH(p.count)} width={slot * 0.44} height={barH(p.count)} rx="3" fill="rgb(var(--c-ink))" fillOpacity="0.16" />
                <text x={cx(i)} y={CT + CH - barH(p.count) - 7} textAnchor="middle" fontSize="15" fontWeight="600" fill="rgb(var(--c-ink))">{num(p.count)}</text>
              </>
            )}
            <text x={cx(i)} y={H - 7} textAnchor="middle" fontSize="13.5" fill="rgb(var(--c-muted))">{p.year}{p.n != null && p.score != null ? ` · n ${p.n}` : ""}</text>
          </g>
        ))}
      </svg>
      {t.moves.length > 1 && (
        <ol className="mt-2 flex flex-wrap gap-1.5" aria-label="Each year's change">
          {t.moves.map((m) => (
            <li key={m.to} className={`rounded-full border px-2.5 py-0.5 text-[12px] ${MOVE_STYLE[m.move.kind]}`}>
              <span className="tabular">{m.from}→{String(m.to).slice(2)}</span> · {m.move.label}
            </li>
          ))}
        </ol>
      )}
      <p className="mt-2 text-[13.5px] leading-relaxed text-ink">{trackReading(t, MODEL)}</p>
    </section>
  );
}

/* ── Record ──────────────────────────────────────────────────────────── */

function Record({ sb, slug, setup, onSaved, onSetup }: { sb: SupabaseClient; slug: string; setup: Setup; onSaved: () => void; onSetup: () => void }) {
  const [seriesId, setSeriesId] = useState(setup.series[0]?.id ?? "");
  const [date, setDate] = useState(today());
  const [values, setValues] = useState<Record<string, string>>({});
  const [note, setNote] = useState("");
  const [status, setStatus] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  // Load what was already recorded for this meeting, so a correction edits it.
  useEffect(() => {
    if (!seriesId || !date) return;
    let live = true;
    sb.rpc("suite_occurrence", { p_org_slug: slug, p_series_id: seriesId, p_date: date }).then(({ data }) => {
      if (!live) return;
      const d = data as { exists: boolean; note?: string | null; counts?: { measure: string; age_band: string; value: number }[] } | null;
      const v: Record<string, string> = {};
      for (const c of d?.counts ?? []) v[c.age_band ? `${c.measure}|${c.age_band}` : c.measure] = String(c.value);
      setValues(v);
      setNote(d?.note ?? "");
      setStatus(d?.exists ? "Already recorded: you're editing it." : null);
    });
    return () => {
      live = false;
    };
  }, [sb, slug, seriesId, date]);

  if (!setup.series.length)
    return (
      <Card>
        <p className="text-[15px]">Add a gathering, event or group first, so counts have somewhere to go.</p>
        <button type="button" className={`${btnCls} mt-3`} onClick={onSetup}>Go to Setup</button>
      </Card>
    );

  const sections = (["attendance", "responses", "groups"] as const).map((s) => ({ s, ms: setup.measures.filter((m) => m.section === s) }));
  const set = (k: string, v: string) => setValues((p) => ({ ...p, [k]: v.replace(/[^\d]/g, "") }));
  const headTotal = AGE_BANDS.reduce((s, b) => s + (Number(values[`headcount|${b.key}`]) || 0), 0);

  async function save() {
    let counts;
    try {
      counts = countsPayload(values);
    } catch (e) {
      return setStatus((e as Error).message);
    }
    setBusy(true);
    const { error } = await sb.rpc("suite_record", { p_org_slug: slug, p_series_id: seriesId, p_date: date, p_counts: counts, p_note: note || null });
    setBusy(false);
    if (error) return setStatus(error.message);
    setStatus(`Saved ${counts.length} count${counts.length === 1 ? "" : "s"}.`);
    onSaved();
  }

  return (
    <div className="mx-auto w-full max-w-xl">
      <Card>
        <div className="grid grid-cols-2 gap-3">
          <label className="flex flex-col gap-1 text-[13px] text-ink-2">Gathering, event or group
            <select className={inputCls} value={seriesId} onChange={(e) => setSeriesId(e.target.value)}>
              {setup.series.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
            </select>
          </label>
          <label className="flex flex-col gap-1 text-[13px] text-ink-2">Date
            <input type="date" className={inputCls} value={date} max={today()} onChange={(e) => setDate(e.target.value)} />
          </label>
        </div>

        {sections.map(({ s, ms }) =>
          ms.length ? (
            <fieldset key={s} className="mt-5">
              <legend className="mb-2 text-[15px] font-bold">{SECTION_LABEL[s]}</legend>
              <div className="flex flex-col gap-2">
                {ms.map((m) =>
                  m.by_age_band && AGE_BANDS.length ? (
                    <div key={m.key} className="rounded-lg border border-rule p-3">
                      <div className="mb-2 flex justify-between text-[14px]">
                        <span className="font-semibold">{m.label}</span>
                        {m.key === "headcount" && <span className="tabular text-ink-2">{headTotal} total</span>}
                      </div>
                      {AGE_BANDS.map((b) => (
                        <CountRow key={b.key} label={b.label} mono value={values[`${m.key}|${b.key}`] ?? ""} onChange={(v) => set(`${m.key}|${b.key}`, v)} />
                      ))}
                    </div>
                  ) : (
                    <CountRow key={m.key} label={m.label} value={values[m.key] ?? ""} onChange={(v) => set(m.key, v)} />
                  ),
                )}
              </div>
            </fieldset>
          ) : null,
        )}

        <label className="mt-5 flex flex-col gap-1 text-[14px] font-semibold">Anything change this week? <span className="text-[12.5px] font-normal text-muted">Optional. Totals and notes only, never names.</span>
          <textarea rows={2} maxLength={280} value={note} onChange={(e) => setNote(e.target.value)}
            className="rounded-lg border border-rule-2 bg-plate p-3 text-[14px] font-normal text-ink" />
        </label>

        <div className="mt-5 flex flex-wrap items-center gap-3">
          <button type="button" className={btnCls} disabled={busy || !seriesId} onClick={save}>{busy ? "Saving…" : "Save counts"}</button>
          {status && <span className="text-[13.5px] text-ink-2" role="status">{status}</span>}
        </div>
        <p className="mt-3 text-[12px] text-muted">Leave a field blank if you didn&apos;t count it. Blank is not zero.</p>
      </Card>
    </div>
  );
}

function CountRow({ label, value, onChange, mono = false }: { label: string; value: string; onChange: (v: string) => void; mono?: boolean }) {
  const n = Number(value) || 0;
  return (
    <div className="flex items-center justify-between gap-3">
      <span className={`text-[14px] ${mono ? "tabular text-ink-2" : ""}`}>{label}</span>
      <div className="flex items-center gap-1.5">
        <button type="button" aria-label={`One fewer: ${label}`} className="h-11 w-11 rounded-lg border border-rule-2 bg-plate text-[18px]" onClick={() => onChange(String(Math.max(0, n - 1)))}>−</button>
        <input inputMode="numeric" aria-label={label} value={value} onChange={(e) => onChange(e.target.value)}
          className="tabular h-11 w-16 rounded-lg border border-rule-2 bg-plate text-center text-[16px] font-semibold" />
        <button type="button" aria-label={`One more: ${label}`} className="h-11 w-11 rounded-lg border border-rule-2 bg-plate text-[18px]" onClick={() => onChange(String(n + 1))}>+</button>
      </div>
    </div>
  );
}

/* ── Reflection ──────────────────────────────────────────────────────── */

function Reflection({ sb, slug, ov, onChanged }: { sb: SupabaseClient; slug: string; ov: SuiteOverview; onChanged: () => void }) {
  const prompts = reflectionPrompts(ov, MODEL);
  const rows = tierRows(ov, MODEL);
  const thisN = ov.index.this.n ?? 0;
  const priorN = ov.index.prior.n ?? 0;
  // Headcount appears once, as a weekly average: a year's headcounts summed count the same people every week.
  const counted = ov.measures.filter((m) => m.key !== "headcount" && ((ov.this.totals[m.key] ?? 0) > 0 || (ov.prior.totals[m.key] ?? 0) > 0));
  const avgA = ov.prior.avg_weekly_headcount, avgB = ov.this.avg_weekly_headcount, avgP = pctChange(avgB, avgA);
  const pct = (p: number | null) => (p == null ? "—" : `${p > 0 ? "+" : ""}${p}%`);

  return (
    <div className="flex flex-col gap-5">
      <p className="max-w-measure text-[15px] text-ink-2">
        Your counts and the Jesus Following Index, year on year. The dashboard asks the questions; your team writes the answers. One church&apos;s numbers show patterns, not causes.
      </p>
      <div className="grid gap-5 lg:grid-cols-2">
        <Card title="What you counted" right={<span className="figcap">{ov.year_to_date ? `1 Jan to ${ov.year_to_date}, both years` : "Recorded by your team"}</span>}>
          <YearTable head="Measure" rows={[
            ...(avgA != null || avgB != null ? [{ k: "avg_headcount", label: "Avg weekly headcount", a: num(avgA), b: num(avgB), d: pct(avgP) }] : []),
            ...counted.map((m) => {
              const a = ov.prior.totals[m.key] ?? null, b = ov.this.totals[m.key] ?? null;
              return { k: m.key, label: m.label, a: num(a), b: num(b), d: pct(pctChange(b, a)) };
            }),
          ]} years={[ov.year - 1, ov.year]} />
        </Card>
        <Card title="The Jesus Following Index, by tier" right={<span className="figcap">{ov.year - 1} n {priorN} · {ov.year} n {thisN}</span>}>
          <YearTable head="Tier" rows={rows.map((r) => ({
            k: r.tier, label: TIER_LABEL[r.tier],
            a: r.scoreBefore == null ? "—" : r.scoreBefore.toFixed(1), b: r.score == null ? "—" : r.score.toFixed(1), d: delta(r.scoreDelta).text,
          }))} years={[ov.year - 1, ov.year]} />
          <p className="mt-2 text-[12.5px] text-muted">Of those who have completed the Jesus Following Index. A year below the floor shows no scores.</p>
        </Card>
      </div>

      <Card title="Questions for your team" right={<span className="figcap">Questions, not findings</span>}>
        <div className="flex flex-col divide-y divide-rule">
          {prompts.map((p) => (
            <PromptAnswer key={p.key} sb={sb} slug={slug} year={ov.year} promptKey={p.key} tag={p.tag} question={p.question}
              saved={ov.reflections[p.key] ?? ""} onSaved={onChanged} />
          ))}
        </div>
      </Card>
    </div>
  );
}

function YearTable({ head, rows, years }: { head: string; rows: { k: string; label: string; a: string; b: string; d: string }[]; years: number[] }) {
  if (!rows.length) return <p className="text-[14px] text-muted">Nothing recorded in either year yet.</p>;
  return (
    <table className="w-full border-collapse text-[14px]">
      <thead>
        <tr className="figcap text-right">
          <th scope="col" className="border-b border-rule py-2 text-left font-normal">{head}</th>
          <th scope="col" className="border-b border-rule px-2 py-2 font-normal">{years[0]}</th>
          <th scope="col" className="border-b border-rule px-2 py-2 font-normal">{years[1]}</th>
          <th scope="col" className="border-b border-rule py-2 font-normal">Change</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((r) => (
          <tr key={r.k} className="text-right">
            <th scope="row" className="border-b border-rule py-2.5 text-left font-medium">{r.label}</th>
            <td className="tabular border-b border-rule px-2 py-2.5 text-ink-2">{r.a}</td>
            <td className="tabular border-b border-rule px-2 py-2.5 font-bold">{r.b}</td>
            <td className="tabular border-b border-rule py-2.5 font-semibold">{r.d}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

function PromptAnswer({ sb, slug, year, promptKey, tag, question, saved, onSaved }: {
  sb: SupabaseClient; slug: string; year: number; promptKey: string; tag: string; question: string; saved: string; onSaved: () => void;
}) {
  const [text, setText] = useState(saved);
  const [state, setState] = useState<string | null>(null);
  useEffect(() => setText(saved), [saved]);
  async function save() {
    if (text === saved) return;
    const { error } = await sb.rpc("suite_save_reflection", { p_org_slug: slug, p_year: year, p_prompt_key: promptKey, p_answer: text });
    setState(error ? error.message : "Saved");
    if (!error) onSaved();
  }
  return (
    <div className="py-4 first:pt-0">
      <p className="figcap text-violet-deeper">{tag}</p>
      <p className="mt-1 text-[16px] font-semibold">{question}</p>
      <label className="mt-2 block text-[12.5px] text-ink-2">Your team&apos;s answer · no names, please
        <textarea rows={3} maxLength={2000} value={text} onChange={(e) => setText(e.target.value)} onBlur={save}
          className="mt-1 block w-full rounded-lg border border-rule-2 bg-plate p-3 text-[14px] text-ink" />
      </label>
      {state && <p className="mt-1 text-[12.5px] text-muted" role="status">{state}</p>}
    </div>
  );
}

/* ── Setup ───────────────────────────────────────────────────────────── */

function SetupView({ sb, slug, setup, onChanged }: { sb: SupabaseClient; slug: string; setup: Setup; onChanged: () => void }) {
  const [name, setName] = useState("");
  const [kind, setKind] = useState<Series["kind"]>("gathering");
  const [cadence, setCadence] = useState("weekly");
  const [mLabel, setMLabel] = useState("");
  const [mSection, setMSection] = useState<SuiteMeasure["section"]>("responses");
  const [mTier, setMTier] = useState("");
  const [mRollup, setMRollup] = useState<"sum" | "latest">("sum");
  const [err, setErr] = useState<string | null>(null);

  async function run(fn: string, args: Record<string, unknown>, after?: () => void) {
    const { error } = await sb.rpc(fn, args);
    if (error) return setErr(error.message);
    setErr(null);
    after?.();
    onChanged();
  }

  return (
    <div className="grid gap-5 lg:grid-cols-2">
      <Card title="Gatherings, events and groups">
        {setup.series.length ? (
          <ul className="mb-4 flex flex-col gap-2 text-[14px]">
            {setup.series.map((s) => (
              <li key={s.id} className="flex items-center justify-between gap-2">
                <span>{s.name} <span className="text-muted">· {KIND_LABEL[s.kind]}{s.cadence ? `, ${s.cadence}` : ""}</span></span>
                <button type="button" className={btnQuiet} onClick={() => run("suite_archive_series", { p_org_slug: slug, p_series_id: s.id })}>Archive</button>
              </li>
            ))}
          </ul>
        ) : (
          <p className="mb-4 text-[14px] text-muted">None yet. Add the things you count each week.</p>
        )}
        <div className="flex flex-col gap-2 rounded-lg border border-rule p-3">
          <input className={inputCls} placeholder="Youth night" value={name} maxLength={80} onChange={(e) => setName(e.target.value)} aria-label="Name" />
          <div className="grid grid-cols-2 gap-2">
            <select className={inputCls} value={kind} onChange={(e) => setKind(e.target.value as Series["kind"])} aria-label="Kind">
              <option value="gathering">Gathering</option>
              <option value="event">Event</option>
              <option value="group">Group</option>
            </select>
            <select className={inputCls} value={cadence} onChange={(e) => setCadence(e.target.value)} aria-label="How often">
              {["weekly", "fortnightly", "monthly", "once", "other"].map((c) => <option key={c} value={c}>{c}</option>)}
            </select>
          </div>
          <button type="button" className={btnCls} disabled={!name.trim()}
            onClick={() => run("suite_add_series", { p_org_slug: slug, p_name: name, p_kind: kind, p_cadence: cadence }, () => setName(""))}>Add</button>
        </div>
      </Card>

      <Card title="What you count">
        <p className="mb-3 text-[13px] text-ink-2">The defaults and their tier tags are proposals for researcher review. Add your own measures below.</p>
        <ul className="mb-4 flex flex-col gap-1.5 text-[14px]">
          {setup.measures.map((m) => (
            <li key={m.id} className="flex justify-between gap-2">
              <span>{m.label}{m.custom && <span className="text-muted"> · yours</span>}</span>
              <span className="text-ink-2">{SECTION_LABEL[m.section]}{m.tier ? ` · ${TIER_LABEL[m.tier]}` : ""}{m.rollup === "latest" ? " · snapshot" : ""}</span>
            </li>
          ))}
        </ul>
        <div className="flex flex-col gap-2 rounded-lg border border-rule p-3">
          <input className={inputCls} placeholder="Bible plan sign-ups" value={mLabel} maxLength={60} onChange={(e) => setMLabel(e.target.value)} aria-label="Measure name" />
          <div className="grid grid-cols-2 gap-2">
            <select className={inputCls} value={mSection} onChange={(e) => setMSection(e.target.value as SuiteMeasure["section"])} aria-label="Section">
              {(["attendance", "responses", "groups"] as const).map((s) => <option key={s} value={s}>{SECTION_LABEL[s]}</option>)}
            </select>
            <select className={inputCls} value={mTier} onChange={(e) => setMTier(e.target.value)} aria-label="Tier">
              <option value="">No tier</option>
              {TIERS.map((t) => <option key={t} value={t}>{TIER_LABEL[t]}</option>)}
            </select>
          </div>
          <select className={inputCls} value={mRollup} onChange={(e) => setMRollup(e.target.value as "sum" | "latest")} aria-label="How it adds up over a year">
            <option value="sum">Add up over the year (guests, commitments)</option>
            <option value="latest">Latest count (a snapshot, like people in groups)</option>
          </select>
          <button type="button" className={btnCls} disabled={!mLabel.trim()}
            onClick={() => run("suite_add_measure", { p_org_slug: slug, p_label: mLabel, p_section: mSection, p_tier: mTier || null, p_by_age_band: false, p_rollup: mRollup }, () => setMLabel(""))}>Add measure</button>
        </div>
      </Card>
      {err && <p className="text-[14px] text-vermillion lg:col-span-2">{err}</p>}
    </div>
  );
}
