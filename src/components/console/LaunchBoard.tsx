"use client";

/**
 * Administrator → B · Surveys out: each organization's road to launch
 * (migration 0071).
 *
 * One row per organization with where it stands (Not started → Setting up →
 * Ready to launch → Collecting → First results) and its next step. Opening a
 * row shows:
 *
 *   Road to launch   the checklist, worked out from the database by
 *                    src/lib/launch.ts — never ticked by hand
 *   Launch plan      the administrator's own record: the moment and date,
 *                    countries, reach, channel, what's in the way, who walks
 *                    with them, the next check-in, notes
 *   Get the ball     the "Get the ball rolling" email, written for THIS
 *   rolling          organization from its checklist and plan, previewed
 *                    exactly as it will arrive; send it to their Org
 *                    Administrator, or copy the checklist for WhatsApp.
 *
 * The board comes from admin_launch_board(), which refuses anyone but a
 * platform administrator. Counts only; nothing about any respondent.
 */
import { useCallback, useEffect, useMemo, useState, type ReactNode } from "react";
import Link from "next/link";
import type { SupabaseClient } from "@supabase/supabase-js";
import { renderEmail, type CommsTemplate } from "@/lib/comms";
import {
  EMPTY_PLAN,
  STAGE_LABEL,
  daysToLaunch,
  launchStage,
  launchSteps,
  launchSummaryText,
  launchVars,
  nextLaunchStep,
  type LaunchOrg,
  type LaunchPlan,
  type LaunchStage,
} from "@/lib/launch";
import { CONSENT_COUNTRIES_SORTED, countryName } from "@/lib/consentCountries";

const TEMPLATE_KEY = "launch_ball_rolling";
const STAGES: LaunchStage[] = ["not_started", "setting_up", "ready", "collecting", "results"];

const STAGE_DOT: Record<LaunchStage, string> = {
  not_started: "rgb(var(--c-muted))",
  setting_up: "rgb(var(--c-amber))",
  ready: "rgb(var(--c-navy))",
  collecting: "rgb(var(--c-green))",
  results: "rgb(var(--c-green))",
};

const shortDate = (iso: string) =>
  new Date(iso.length === 10 ? `${iso}T12:00:00Z` : iso).toLocaleDateString(undefined, { day: "numeric", month: "short", year: "numeric" });

export function useLaunchBoard(sb: SupabaseClient | null) {
  const [orgs, setOrgs] = useState<LaunchOrg[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const load = useCallback(async () => {
    if (!sb) return;
    const { data, error } = await sb.rpc("admin_launch_board", { p_include_sandbox: false });
    if (error)
      setError(/admin_launch_board|schema cache|does not exist/i.test(error.message) ? "The launch board needs migration 0071 applied to this database." : error.message);
    else {
      setError(null);
      setOrgs((data as LaunchOrg[]) ?? []);
    }
  }, [sb]);
  useEffect(() => {
    load();
  }, [load]);
  return { orgs, error, reload: load };
}

export default function LaunchBoard({
  sb,
  board,
  controls,
}: {
  sb: SupabaseClient | null;
  board: ReturnType<typeof useLaunchBoard>;
  /** The Open / Pause / Shut down switch, from the console. */
  controls: (o: LaunchOrg) => ReactNode;
}) {
  const { orgs, error, reload } = board;
  const [open, setOpen] = useState<string | null>(null);
  const [only, setOnly] = useState<LaunchStage | "all">("all");
  const [template, setTemplate] = useState<CommsTemplate | null>(null);

  useEffect(() => {
    if (!sb) return;
    sb.rpc("admin_comms_templates").then(({ data }) =>
      setTemplate(((data as CommsTemplate[]) ?? []).find((t) => t.key === TEMPLATE_KEY) ?? null),
    );
  }, [sb]);

  const rows = useMemo(
    () =>
      (orgs ?? []).map((o) => {
        const steps = launchSteps(o, countryName);
        return { o, steps, stage: launchStage(o, steps), next: nextLaunchStep(steps) };
      }),
    [orgs],
  );
  const counts = useMemo(() => Object.fromEntries(STAGES.map((s) => [s, rows.filter((r) => r.stage === s).length])) as Record<LaunchStage, number>, [rows]);

  if (error) return <p className="text-[14px] text-vermillion">{error}</p>;
  if (!orgs) return <p className="text-[15px] text-muted">Loading…</p>;
  if (!orgs.length) return <p className="text-[15px] leading-relaxed text-ink-2">No organizations yet.</p>;

  const shown = rows.filter((r) => only === "all" || r.stage === only);

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap gap-2" role="group" aria-label="Show organizations by stage">
        <Chip on={only === "all"} onClick={() => setOnly("all")}>All · {rows.length}</Chip>
        {STAGES.map((s) => (
          <Chip key={s} on={only === s} onClick={() => setOnly(only === s ? "all" : s)} dot={STAGE_DOT[s]}>
            {STAGE_LABEL[s]} · {counts[s]}
          </Chip>
        ))}
      </div>

      <ul className="divide-y divide-rule rounded-xl border border-rule bg-plate shadow-sm">
        {shown.map(({ o, steps, stage, next }) => {
          const isOpen = open === o.org_id;
          const days = daysToLaunch(o.plan);
          return (
            <li key={o.org_id} className="px-4 py-3.5">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <button type="button" onClick={() => setOpen(isOpen ? null : o.org_id)} aria-expanded={isOpen} className="min-w-0 flex-1 text-left">
                  <span className="block text-[16px] font-semibold text-ink">{o.name}</span>
                  <span className="mt-0.5 flex flex-wrap items-center gap-x-2 gap-y-1 text-[13px] text-ink-2">
                    <span className="inline-flex items-center gap-1.5">
                      <span aria-hidden className="h-2 w-2 rounded-full" style={{ background: STAGE_DOT[stage] }} />
                      {STAGE_LABEL[stage]}
                    </span>
                    <Progress steps={steps.map((s) => (s.done ? 2 : s.partial ? 1 : 0))} />
                    {next && <span>Next: {next.label}</span>}
                    {days != null && <span>· {days > 0 ? `${days} days to launch` : days === 0 ? "launch day" : `launch was ${-days} days ago`}</span>}
                    <span className="tabular">· {o.completions.toLocaleString()} completed{o.country ? ` · ${o.country}` : ""}</span>
                  </span>
                </button>
                <span className="flex flex-wrap items-center gap-2">
                  {controls(o)}
                  <button
                    type="button"
                    onClick={() => setOpen(isOpen ? null : o.org_id)}
                    className={`rounded-md px-3 py-1 text-[12.5px] font-semibold ${isOpen ? "bg-ink text-plate" : "bg-gradient-to-r from-emerald via-emerald-deep to-emerald-deeper text-plate"}`}
                  >
                    {isOpen ? "Close" : "Launch plan"}
                  </button>
                  <Link
                    href={`/${o.short_name}/dashboard`}
                    className="rounded-md border border-rule-2 px-2.5 py-1 text-[12.5px] font-semibold text-ink-2 no-underline hover:border-ink hover:text-ink"
                  >
                    Dashboard
                  </Link>
                </span>
              </div>
              {isOpen && <LaunchPanel sb={sb} o={o} steps={steps} template={template} onSaved={reload} />}
            </li>
          );
        })}
      </ul>
      <p className="text-[12.5px] text-muted">
        Each checklist is read from the platform itself — sign-in, consent, countries confirmed, test runs, completions (counts only). Only the
        launch plan is typed by you.
      </p>
    </div>
  );
}

function Chip({ on, onClick, dot, children }: { on: boolean; onClick: () => void; dot?: string; children: ReactNode }) {
  return (
    <button
      type="button"
      aria-pressed={on}
      onClick={onClick}
      className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-[13px] font-semibold ${on ? "border-ink bg-ink text-plate" : "border-rule-2 bg-plate text-ink-2 hover:border-ink hover:text-ink"}`}
    >
      {dot && <span aria-hidden className="h-2 w-2 rounded-full" style={{ background: dot }} />}
      {children}
    </button>
  );
}

/** Seven small marks: done, half-way, to do. */
function Progress({ steps }: { steps: (0 | 1 | 2)[] }) {
  const done = steps.filter((s) => s === 2).length;
  return (
    <span className="inline-flex items-center gap-0.5" aria-label={`${done} of ${steps.length} steps done`}>
      {steps.map((s, i) => (
        <span
          key={i}
          aria-hidden
          className="h-1.5 w-3 rounded-full"
          style={{ background: s === 2 ? "rgb(var(--c-green))" : s === 1 ? "rgb(var(--c-amber))" : "rgb(var(--c-rule))" }}
        />
      ))}
      <span className="ml-1 tabular text-[12px]">{done}/{steps.length}</span>
    </span>
  );
}

function LaunchPanel({
  sb,
  o,
  steps,
  template,
  onSaved,
}: {
  sb: SupabaseClient | null;
  o: LaunchOrg;
  steps: ReturnType<typeof launchSteps>;
  template: CommsTemplate | null;
  onSaved: () => void;
}) {
  return (
    <div className="mt-4 grid gap-4 lg:grid-cols-2">
      <section className="rounded-xl border border-rule bg-paper-deep/50 p-4">
        <h3 className="text-[15px] font-bold">Road to launch</h3>
        <ol className="mt-3 flex flex-col gap-2.5">
          {steps.map((s) => (
            <li key={s.key} className="flex items-start gap-2.5">
              <span
                aria-hidden
                className="mt-0.5 flex h-5 w-5 flex-none items-center justify-center rounded-full text-[11px] font-bold"
                style={{
                  background: s.done ? "rgb(var(--c-green))" : s.partial ? "rgb(var(--c-amber))" : "transparent",
                  color: s.done || s.partial ? "white" : "rgb(var(--c-muted))",
                  border: s.done || s.partial ? "none" : "1.5px solid rgb(var(--c-rule-2))",
                }}
              >
                {s.done ? "✓" : s.partial ? "½" : ""}
              </span>
              <span className="min-w-0">
                <span className="block text-[14px] font-semibold leading-snug">
                  {s.label}
                  <span className="ml-2 text-[11.5px] font-normal text-muted">{s.owner === "collab" ? "us" : "them"}</span>
                </span>
                <span className="block text-[13px] leading-snug text-ink-2">{s.detail}</span>
              </span>
            </li>
          ))}
        </ol>
      </section>

      <PlanForm sb={sb} o={o} onSaved={onSaved} />

      <div className="lg:col-span-2">
        <BallRolling sb={sb} o={o} template={template} onSent={onSaved} />
      </div>
    </div>
  );
}

function PlanForm({ sb, o, onSaved }: { sb: SupabaseClient | null; o: LaunchOrg; onSaved: () => void }) {
  const [p, setP] = useState<LaunchPlan>({ ...EMPTY_PLAN, ...(o.plan ?? {}) });
  const [q, setQ] = useState("");
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState<string | null>(null);
  const set = <K extends keyof LaunchPlan>(k: K, v: LaunchPlan[K]) => setP((x) => ({ ...x, [k]: v }));

  async function save() {
    if (!sb) return;
    setBusy(true);
    setNote(null);
    const { error } = await sb.rpc("admin_save_launch_plan", { p_org_slug: o.short_name, p_plan: p });
    setBusy(false);
    if (error) return setNote(error.message);
    setNote("Saved.");
    onSaved();
  }

  const input = "mt-1 w-full rounded-md border border-rule-2 bg-plate px-2.5 py-1.5 text-[14px]";
  const lbl = "block text-[13px] font-semibold text-ink-2";
  const matches = q.trim()
    ? CONSENT_COUNTRIES_SORTED.filter((c) => c.country.toLowerCase().includes(q.trim().toLowerCase()) && !p.planned_countries.includes(c.country_code)).slice(0, 8)
    : [];

  return (
    <section className="rounded-xl border border-rule bg-plate p-4">
      <h3 className="text-[15px] font-bold">Launch plan</h3>
      <p className="mt-0.5 text-[12.5px] text-muted">
        Your record of the plan agreed with {o.name}.{o.plan?.updated_at ? ` Last saved ${shortDate(o.plan.updated_at)}${o.plan.updated_by ? ` by ${o.plan.updated_by}` : ""}.` : ""}
      </p>
      <div className="mt-3 grid gap-3 sm:grid-cols-2">
        <label className="sm:col-span-2">
          <span className={lbl}>Launch moment</span>
          <input className={input} value={p.launch_moment ?? ""} onChange={(e) => set("launch_moment", e.target.value)} placeholder="e.g. Winter camp, a youth Sunday" />
        </label>
        <label>
          <span className={lbl}>Target date</span>
          <input type="date" className={input} value={p.target_date ?? ""} onChange={(e) => set("target_date", e.target.value || null)} />
        </label>
        <label>
          <span className={lbl}>Young people to invite (rough)</span>
          <input
            type="number"
            min={0}
            className={input}
            value={p.expected_reach ?? ""}
            onChange={(e) => set("expected_reach", e.target.value === "" ? null : Number(e.target.value))}
          />
        </label>
        <div className="sm:col-span-2">
          <span className={lbl}>Countries planned</span>
          {p.planned_countries.length > 0 && (
            <ul className="mt-1.5 flex flex-wrap gap-1.5">
              {p.planned_countries.map((c) => (
                <li key={c}>
                  <button
                    type="button"
                    onClick={() => set("planned_countries", p.planned_countries.filter((x) => x !== c))}
                    className="rounded-full border border-ink bg-paper-deep px-2.5 py-0.5 text-[12.5px] font-semibold"
                    aria-label={`Remove ${countryName(c)}`}
                  >
                    {countryName(c)} ×
                  </button>
                </li>
              ))}
            </ul>
          )}
          <input className={input} value={q} onChange={(e) => setQ(e.target.value)} placeholder="Add a country…" aria-label="Add a planned country" />
          {matches.length > 0 && (
            <ul className="mt-1 rounded-md border border-rule bg-plate">
              {matches.map((c) => (
                <li key={c.country_code}>
                  <button
                    type="button"
                    onClick={() => {
                      set("planned_countries", [...p.planned_countries, c.country_code]);
                      setQ("");
                    }}
                    className="block w-full px-2.5 py-1.5 text-left text-[13.5px] hover:bg-paper-deep"
                  >
                    {c.country}
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>
        <label className="sm:col-span-2">
          <span className={lbl}>How the link will be shared</span>
          <input className={input} value={p.channel ?? ""} onChange={(e) => set("channel", e.target.value)} placeholder="e.g. QR code on screen at camp; WhatsApp to leaders" />
        </label>
        <label className="sm:col-span-2">
          <span className={lbl}>What&apos;s in the way</span>
          <textarea rows={2} className={input} value={p.blockers ?? ""} onChange={(e) => set("blockers", e.target.value)} placeholder="In their words" />
        </label>
        <label>
          <span className={lbl}>Collab person walking with them</span>
          <input className={input} value={p.collab_owner ?? ""} onChange={(e) => set("collab_owner", e.target.value)} />
        </label>
        <label>
          <span className={lbl}>Next check-in</span>
          <input type="date" className={input} value={p.next_touch ?? ""} onChange={(e) => set("next_touch", e.target.value || null)} />
        </label>
        <label className="sm:col-span-2">
          <span className={lbl}>Notes</span>
          <textarea rows={3} className={input} value={p.notes ?? ""} onChange={(e) => set("notes", e.target.value)} />
        </label>
      </div>
      <div className="mt-3 flex items-center gap-3">
        <button type="button" disabled={busy} onClick={save} className="rounded-lg bg-ink px-4 py-2 text-[14px] font-semibold text-plate disabled:opacity-50">
          {busy ? "Saving…" : "Save plan"}
        </button>
        {note && <span className={`text-[13px] ${note === "Saved." ? "text-ink-2" : "text-vermillion"}`} role="status">{note}</span>}
      </div>
      <p className="mt-2 text-[12px] text-muted">Staff planning only — never anything about a young person.</p>
    </section>
  );
}

function BallRolling({ sb, o, template, onSent }: { sb: SupabaseClient | null; o: LaunchOrg; template: CommsTemplate | null; onSent: () => void }) {
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);
  const site = typeof window !== "undefined" ? window.location.origin : "https://jfindx.org";
  const admin = o.org_admin;
  const preview =
    template && admin
      ? renderEmail(template, { email: admin.email, name: admin.name, org_name: o.name, org_slug: o.short_name }, site, "", null, launchVars(o, site, countryName))
      : null;

  async function send() {
    if (!sb || !template || !admin) return;
    if (!window.confirm(`Send “${preview?.subject}” to ${admin.email}?`)) return;
    setBusy(true);
    setNote(null);
    const { data: s } = await sb.auth.getSession();
    const res = await fetch("/api/admin/comms", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${s.session?.access_token ?? ""}` },
      body: JSON.stringify({
        mode: "single",
        template_key: template.key,
        subject: template.subject,
        body: template.body,
        recipients: [{ email: admin.email, org_id: o.org_id }],
        include_invited: true,
      }),
    });
    const j = (await res.json().catch(() => ({}))) as { sent?: number; error?: string };
    setBusy(false);
    if (!res.ok || j.error) return setNote(j.error ?? `Couldn't send (${res.status}).`);
    setNote(`Sent to ${admin.email}.`);
    onSent();
  }

  async function copy() {
    try {
      await navigator.clipboard.writeText(launchSummaryText(o, site, countryName));
      setCopied(true);
      setTimeout(() => setCopied(false), 1600);
    } catch {
      setNote("Couldn't copy — select the text instead.");
    }
  }

  return (
    <section className="rounded-xl border border-rule bg-plate p-4">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <h3 className="text-[15px] font-bold">Get the ball rolling</h3>
        <span className="text-[12.5px] text-muted">
          {o.last_email ? `Last email ${shortDate(o.last_email.sent_at)}: “${o.last_email.subject}”` : "No email sent yet"}
        </span>
      </div>
      {!template ? (
        <p className="mt-2 text-[13.5px] text-ink-2">The “Get the ball rolling” template isn&apos;t in this database yet (migration 0071).</p>
      ) : !admin ? (
        <p className="mt-2 text-[13.5px] text-ink-2">
          {o.name} has no Org Administrator to write to yet. Invite one from Console → Organizations, networks &amp; people, then come back.
        </p>
      ) : (
        <>
          <p className="mt-1 text-[13px] text-ink-2">
            To {admin.email}
            {admin.source === "invite" ? " (invited, not signed in yet)" : ""} · written from {o.name}&apos;s own checklist and plan. Edit the wording
            for everyone in Communication → Templates.
          </p>
          <div className="mt-3 rounded-lg border border-rule bg-paper-deep/50 px-4 py-3">
            <p className="text-[14px] font-semibold">{preview?.subject}</p>
            <pre className="mt-2 whitespace-pre-wrap font-sans text-[13.5px] leading-relaxed text-ink">{preview?.text.split("\n—\n")[0].replace(/^- /gm, "• ")}</pre>
          </div>
          {preview && preview.missing.length > 0 && (
            <p className="mt-2 text-[13px] text-vermillion">Can&apos;t fill: {preview.missing.map((m) => `{{${m}}}`).join(", ")}</p>
          )}
        </>
      )}
      <div className="mt-3 flex flex-wrap items-center gap-2">
        {template && admin && (
          <button
            type="button"
            disabled={busy || Boolean(preview?.missing.length)}
            onClick={send}
            className="rounded-lg bg-gradient-to-r from-emerald via-emerald-deep to-emerald-deeper px-4 py-2 text-[14px] font-semibold text-plate disabled:opacity-50"
          >
            {busy ? "Sending…" : "Send to their Org Administrator"}
          </button>
        )}
        <button type="button" onClick={copy} className="rounded-lg border border-rule-2 px-3 py-2 text-[13.5px] font-semibold text-ink-2 hover:border-ink hover:text-ink">
          {copied ? "Copied" : "Copy checklist as text"}
        </button>
        {note && <span className="text-[13px] text-ink-2" role="status">{note}</span>}
      </div>
    </section>
  );
}
