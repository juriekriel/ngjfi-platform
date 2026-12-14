"use client";

/**
 * Door 4 — the Ministry Suite's entrance in the administrator Console
 * (migration 0068). Rendered only in the administrator view, and the list
 * itself comes from suite_admin_orgs(), which refuses anyone but a platform
 * administrator. Opening the Suite to an organisation's own team is one
 * flag, set here and logged nowhere else; until then only administrators
 * see it, as a preview.
 *
 * One reference Suite (0072): "Riverside Youth · Ministry Suite demo"
 * (/suite-demo), a single demo organization with its own demo Index results
 * and three years of counts — to look at and to show people. Not one per demo
 * organization.
 */
import { useCallback, useEffect, useState } from "react";
import Link from "next/link";
import type { SupabaseClient } from "@supabase/supabase-js";

type SuiteOrg = {
  slug: string;
  short_name: string | null;
  name: string;
  is_demo: boolean;
  enabled: boolean;
  series: number;
  last_recorded: string | null;
};

export function useSuiteOrgs(sb: SupabaseClient | null) {
  const [orgs, setOrgs] = useState<SuiteOrg[] | null>(null);
  const [missing, setMissing] = useState(false);
  const load = useCallback(async () => {
    if (!sb) return;
    const { data, error } = await sb.rpc("suite_admin_orgs");
    if (error) setMissing(true);
    else setOrgs((data as SuiteOrg[]) ?? []);
  }, [sb]);
  useEffect(() => {
    load();
  }, [load]);
  return { orgs, missing, reload: load };
}

export default function SuiteDoor({ sb, orgs, missing, reload }: { sb: SupabaseClient | null } & ReturnType<typeof useSuiteOrgs>) {
  const [err, setErr] = useState<string | null>(null);
  const [filter, setFilter] = useState("");
  const [demoBusy, setDemoBusy] = useState(false);
  const [demoNote, setDemoNote] = useState<string | null>(null);

  // 0072: ONE reference Suite, a demo organization of its own. The database
  // refuses anyone but an administrator, and only ever writes to that demo org.
  const REFERENCE = "suite-demo";
  const reference = orgs?.find((o) => o.slug === REFERENCE || o.short_name === REFERENCE) ?? null;

  async function build() {
    if (!sb) return;
    setDemoBusy(true);
    setDemoNote(null);
    const { data, error } = await sb.rpc("suite_reference_demo");
    setDemoBusy(false);
    if (error)
      return setDemoNote(/suite_reference_demo|schema cache|does not exist/i.test(error.message) ? "The reference Suite needs migration 0072 applied to this database." : error.message);
    const d = data as { name: string; years: number[]; index_surveys_added: number };
    setDemoNote(
      `${d.name}: three years of illustrative counts (${d.years?.[0]}–${d.years?.[1]})${d.index_surveys_added ? `, beside ${d.index_surveys_added} demo Index surveys` : ""}. Invented figures, sandbox only.`,
    );
    reload();
  }

  async function clearAll() {
    if (!sb) return;
    if (!window.confirm("Remove the illustrative Suite counts from every demo organization, the reference Suite included? (Its demo Index answers stay; delete_demo_data.sql removes those.)")) return;
    setDemoBusy(true);
    const { data, error } = await sb.rpc("suite_demo_clear");
    setDemoBusy(false);
    if (error) return setDemoNote(error.message);
    setDemoNote(`Removed the illustrative Suite counts from ${data as number} demo organizations.`);
    reload();
  }

  if (missing)
    return (
      <p className="text-[15px] leading-relaxed text-ink-2">
        The Suite isn&apos;t in this database yet. Apply migration <code>0068_activity_suite.sql</code>, then reload.
      </p>
    );
  if (!orgs) return <p className="text-[15px] text-muted">Loading…</p>;

  async function toggle(o: SuiteOrg) {
    if (!sb) return;
    const opening = !o.enabled;
    if (opening && !window.confirm(`Open the Ministry Suite to ${o.name}'s own team? Their verified members will see a Ministry Suite tab on their dashboard.`)) return;
    const { error } = await sb.rpc("suite_set_enabled", { p_org_slug: o.slug, p_enabled: opening });
    if (error) setErr(error.message);
    else reload();
  }

  const shown = orgs.filter((o) => !filter || o.name.toLowerCase().includes(filter.toLowerCase()));

  return (
    <div className="flex flex-col gap-4">
      <div className="rounded-xl border border-rule bg-violet/10 px-4 py-3 text-[13.5px] text-ink">
        <b>Administrators only.</b> No link to the Suite exists anywhere else on the site. An organization&apos;s own team sees it only
        after you open it to them below; until then each Suite is a preview only you can see.
      </div>
      <div className="flex flex-wrap items-center gap-3 rounded-xl border border-rule bg-plate px-4 py-3 shadow-sm">
        <div className="min-w-0 flex-1 text-[13.5px] text-ink-2">
          <b className="text-ink">Reference Suite.</b> One demo organization, <i>Riverside Youth · Ministry Suite demo</i>, filled with three years
          of illustrative gatherings, events, responses, groups, milestones and a reflection — beside its own demo Jesus Following Index results — so
          you can see, and show, what a completed Suite looks like. Invented figures, in the sandbox only.
          {reference && (
            <span className="mt-1 block text-[12.5px] text-muted">
              {reference.series ? `${reference.series} gatherings set up${reference.last_recorded ? ` · counts to ${reference.last_recorded}` : ""}` : "Not built yet"}
            </span>
          )}
        </div>
        {reference && reference.series > 0 && (
          <Link href={`/${REFERENCE}/suite`} className="rounded-md bg-gradient-to-r from-emerald via-emerald-deep to-emerald-deeper px-3 py-1.5 text-[12.5px] font-semibold text-plate no-underline hover:opacity-90">
            Open the reference Suite →
          </Link>
        )}
        <button type="button" disabled={demoBusy} onClick={build}
          className="rounded-md bg-ink px-3 py-1.5 text-[12.5px] font-semibold text-plate hover:opacity-90 disabled:opacity-50">
          {demoBusy ? "Working…" : reference && reference.series > 0 ? "Refresh" : "Build the reference Suite"}
        </button>
        {orgs.some((o) => o.is_demo && o.series > 0) && (
          <button type="button" disabled={demoBusy} onClick={clearAll}
            className="rounded-md border border-rule-2 px-2.5 py-1.5 text-[12.5px] font-semibold text-ink-2 hover:border-ink hover:text-ink disabled:opacity-50">
            Clear demo counts
          </button>
        )}
        {demoNote && <p className="w-full text-[13px] text-ink-2" role="status">{demoNote}</p>}
      </div>
      <input
        value={filter}
        onChange={(e) => setFilter(e.target.value)}
        placeholder="Find an organization"
        aria-label="Find an organization"
        className="min-h-[44px] max-w-sm rounded-lg border border-rule-2 bg-plate px-3 text-[15px]"
      />
      {err && <p className="text-[14px] text-vermillion">{err}</p>}
      <ul className="divide-y divide-rule rounded-xl border border-rule bg-plate">
        {shown.map((o) => (
          <li key={o.slug} className="flex flex-wrap items-center justify-between gap-3 px-4 py-3">
            <div>
              <div className="text-[15px] font-semibold">
                {o.name}
                {o.is_demo && <span className="ml-2 text-[12px] font-normal text-muted">demo</span>}
              </div>
              <div className="text-[12.5px] text-muted">
                {o.enabled ? "Open to their team" : "Admin preview only"} · {o.series} gathering{o.series === 1 ? "" : "s"} set up
                {o.last_recorded ? ` · last counts ${o.last_recorded}` : " · nothing recorded yet"}
              </div>
            </div>
            <span className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => toggle(o)}
                className="rounded-md border border-rule-2 px-2.5 py-1.5 text-[12.5px] font-semibold text-ink-2 hover:border-ink hover:text-ink"
              >
                {o.enabled ? "Close to their team" : "Open to their team"}
              </button>
              <Link
                href={`/${o.short_name || o.slug}/suite`}
                className="rounded-md bg-ink px-3 py-1.5 text-[12.5px] font-semibold text-plate no-underline hover:opacity-90"
              >
                Open Suite →
              </Link>
            </span>
          </li>
        ))}
      </ul>
    </div>
  );
}
