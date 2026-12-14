/**
 * Launch plans (migration 0071): each organization's road from "signed up" to
 * "first survey out", worked out from what the platform already knows.
 *
 * Pure functions only — no network — so the console's checklist, the
 * "Get the ball rolling" email preview and the server route that sends it all
 * read the same facts the same way (tests/launch.test.ts).
 *
 * Everything here is about an ORGANIZATION and its adult staff: whether its
 * Org Administrator has signed in, whether it has affirmed consent, which
 * countries it has confirmed, and how many surveys were completed (a count).
 * Nothing about any respondent.
 */

export type LaunchSurvey = {
  link_id: string | null;
  name: string;
  state: "current" | "outdated" | "expired" | "revoked" | "none";
  countries: string[];
};

export type LaunchPlan = {
  target_date: string | null;
  launch_moment: string | null;
  planned_countries: string[];
  expected_reach: number | null;
  channel: string | null;
  blockers: string | null;
  collab_owner: string | null;
  next_touch: string | null;
  notes: string | null;
  updated_at?: string | null;
  updated_by?: string | null;
};

export type LaunchOrg = {
  org_id: string;
  slug: string;
  short_name: string;
  name: string;
  country: string | null;
  status: string;
  is_demo: boolean;
  created_at: string;
  org_admin: { email: string; name: string | null; source: "member" | "invite"; invited_at?: string } | null;
  team: number;
  org_consent: { attested: boolean; attested_at: string | null; current: boolean };
  surveys: LaunchSurvey[];
  test_links: number;
  tests_completed: number;
  completions: number;
  last_completion_on: string | null;
  min_group_n: number;
  plan: LaunchPlan | null;
  last_email: { sent_at: string; subject: string; template_key: string | null } | null;
};

export const EMPTY_PLAN: LaunchPlan = {
  target_date: null,
  launch_moment: null,
  planned_countries: [],
  expected_reach: null,
  channel: null,
  blockers: null,
  collab_owner: null,
  next_touch: null,
  notes: null,
};

export type StepKey = "admin" | "plan" | "consent" | "country" | "test" | "first" | "results";

export type LaunchStep = {
  key: StepKey;
  /** What the step is, as the organization would say it. */
  label: string;
  done: boolean;
  /** Half-way: e.g. invited but not signed in yet, or a country planned but not confirmed. */
  partial?: boolean;
  /** Where things stand, for the console. */
  detail: string;
  /** What to do next, in the email ("Sign in at…", "Confirm…"). */
  how: string;
  /** The page that does it, as a path on the site ('' when it's a conversation, not a page). */
  path: string;
  /** Who moves this step: the Collab (us) or the organization. */
  owner: "collab" | "org";
};

export type LaunchStage = "not_started" | "setting_up" | "ready" | "collecting" | "results";

export const STAGE_LABEL: Record<LaunchStage, string> = {
  not_started: "Not started",
  setting_up: "Setting up",
  ready: "Ready to launch",
  collecting: "Collecting",
  results: "First results",
};

const fmtDate = (iso: string) =>
  new Date(`${iso.slice(0, 10)}T12:00:00Z`).toLocaleDateString("en-US", { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });

/** "United States", "United States and Argentina", "Brazil, Kenya and Peru". */
export function joinNames(names: string[]): string {
  const n = [...new Set(names.filter(Boolean))];
  if (n.length <= 1) return n.join("");
  return `${n.slice(0, -1).join(", ")} and ${n[n.length - 1]}`;
}

/** Every country confirmed on any of the organization's surveys (codes). */
export function confirmedCountries(o: Pick<LaunchOrg, "surveys">): string[] {
  return [...new Set(o.surveys.filter((s) => s.state === "current" || s.state === "outdated").flatMap((s) => s.countries))];
}

/**
 * The checklist, in order. A step is done from facts in the database, never
 * ticked by hand — except the plan, which is the administrator's own record.
 * `countryName` turns a code into a name (the console passes the consent
 * reference; tests pass a small map).
 */
export function launchSteps(o: LaunchOrg, countryName: (code: string) => string = (c) => c): LaunchStep[] {
  const dash = `/${o.short_name}/dashboard`;
  const plan = o.plan ?? EMPTY_PLAN;
  const confirmed = confirmedCountries(o);
  const planned = plan.planned_countries ?? [];
  const missing = planned.filter((c) => !confirmed.includes(c));
  const names = (codes: string[]) => joinNames(codes.map((c) => (c.startsWith("OTHER:") ? c.slice(6) : countryName(c))));
  const minN = o.min_group_n || 10;

  const admin: LaunchStep = {
    key: "admin",
    label: "An Org Administrator has signed in",
    done: o.org_admin?.source === "member",
    partial: o.org_admin?.source === "invite",
    detail: !o.org_admin
      ? "Nobody is invited as Org Administrator yet."
      : o.org_admin.source === "invite"
        ? `${o.org_admin.email} is invited but hasn't signed in yet.`
        : `${o.org_admin.name || o.org_admin.email} is signed in${o.team > 1 ? `, with ${o.team - 1} more on the team` : ""}.`,
    how: o.org_admin
      ? "Sign in with your ministry email — a link arrives in your inbox, no password needed."
      : "Tell us who should look after the Jesus Following Index for your organization, and we'll send them an invitation.",
    path: o.org_admin ? "/access" : "",
    owner: o.org_admin ? "org" : "collab",
  };

  const hasPlan = Boolean(plan.target_date || plan.launch_moment);
  const planStep: LaunchStep = {
    key: "plan",
    label: "A launch moment is agreed",
    done: hasPlan,
    detail: hasPlan
      ? [plan.launch_moment, plan.target_date ? fmtDate(plan.target_date) : null].filter(Boolean).join(" · ")
      : "No date or moment agreed yet.",
    how: "Pick the moment your young people will take it — a camp, a youth night, a weekend — and we'll plan backwards from it with you.",
    path: "",
    owner: "collab",
  };

  const consent: LaunchStep = {
    key: "consent",
    label: "Consent affirmed for all our surveys",
    done: o.org_consent.current,
    partial: o.org_consent.attested && !o.org_consent.current,
    detail: o.org_consent.current
      ? `Affirmed${o.org_consent.attested_at ? ` on ${fmtDate(o.org_consent.attested_at)}` : ""}.`
      : o.org_consent.attested
        ? "Affirmed an earlier wording — needs re-affirming before adding a country."
        : "Not affirmed yet.",
    how: "Open “Edit your dashboard”, then Consent: read it and affirm, once, that you'll gather the consent your context requires for every survey you send.",
    path: `${dash}?view=settings`,
    owner: "org",
  };

  const country: LaunchStep = {
    key: "country",
    label: "A survey is confirmed for its first country",
    done: confirmed.length > 0,
    partial: confirmed.length > 0 && missing.length > 0,
    detail: confirmed.length
      ? `Confirmed for ${names(confirmed)}${missing.length ? `; still to confirm: ${names(missing)}` : ""}.`
      : planned.length
        ? `Planned for ${names(planned)}; none confirmed yet.`
        : "No country confirmed on any survey yet.",
    how: confirmed.length
      ? `Add ${names(missing)} to your survey: on its card press “+ Country” and confirm consent for that country.`
      : `On your survey's card press “Confirm consent”, then confirm it for ${planned.length ? names(planned.slice(0, 1)) : "the first country it will run in"}. You can add more countries later, one at a time.`,
    path: dash,
    owner: "org",
  };

  const test: LaunchStep = {
    key: "test",
    label: "Tried with a test link",
    done: o.tests_completed > 0 || o.completions > 0,
    partial: o.test_links > 0 && o.tests_completed === 0,
    detail:
      o.tests_completed > 0
        ? `${o.tests_completed} test run${o.tests_completed === 1 ? "" : "s"} completed.`
        : o.test_links > 0
          ? "A test link exists; nobody has finished it yet."
          : "No test link yet.",
    how: "Make a test link (+ Start a new survey → Test link) and take it yourself on your phone. Test answers are never counted.",
    path: dash,
    owner: "org",
  };

  const first: LaunchStep = {
    key: "first",
    label: "First real surveys completed",
    done: o.completions > 0,
    detail: o.completions > 0 ? `${o.completions} completed${o.last_completion_on ? `, the latest on ${fmtDate(o.last_completion_on)}` : ""}.` : "None yet.",
    how: "Share your survey's link or QR code at your launch moment. It takes about eight minutes on a phone, and works offline.",
    path: dash,
    owner: "org",
  };

  const results: LaunchStep = {
    key: "results",
    label: `${minN} completed — first results showing`,
    done: o.completions >= minN,
    partial: o.completions > 0 && o.completions < minN,
    detail:
      o.completions >= minN
        ? "Results are showing on the dashboard."
        : `${Math.max(0, minN - o.completions)} more to go before results appear (no score is shown for fewer than ${minN} people).`,
    how: `Once ${minN} young people have finished, your results appear on your dashboard, and the walkthrough shows how to read them.`,
    path: `${dash}?tour=1`,
    owner: "org",
  };

  return [admin, planStep, consent, country, test, first, results];
}

/** The first step not done, or null when every step is done. */
export function nextLaunchStep(steps: LaunchStep[]): LaunchStep | null {
  return steps.find((s) => !s.done) ?? null;
}

export function launchStage(o: LaunchOrg, steps = launchSteps(o)): LaunchStage {
  const by = Object.fromEntries(steps.map((s) => [s.key, s])) as Record<StepKey, LaunchStep>;
  if (by.results.done) return "results";
  if (by.first.done) return "collecting";
  if (by.admin.done && by.consent.done && by.country.done) return "ready";
  if (by.admin.done || by.admin.partial || by.plan.done || by.consent.done) return "setting_up";
  return "not_started";
}

/** Days until the target date (negative once it has passed), or null. */
export function daysToLaunch(plan: LaunchPlan | null, today = new Date()): number | null {
  if (!plan?.target_date) return null;
  const t = Date.parse(`${plan.target_date.slice(0, 10)}T00:00:00Z`);
  const d = Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate());
  return Math.round((t - d) / 86_400_000);
}

/** One organization's launch placeholders, filled. Their names and labels live in src/lib/comms.ts (LAUNCH_PLACEHOLDERS). */
export function launchVars(o: LaunchOrg, siteUrl: string, countryName: (code: string) => string = (c) => c): Record<string, string> {
  const site = siteUrl.replace(/\/+$/, "");
  const steps = launchSteps(o, countryName);
  const next = nextLaunchStep(steps);
  const plan = o.plan ?? EMPTY_PLAN;
  const planned = joinNames((plan.planned_countries ?? []).map((c) => (c.startsWith("OTHER:") ? c.slice(6) : countryName(c))));
  const date = plan.target_date ? fmtDate(plan.target_date) : "";
  const moment = plan.launch_moment ?? "";
  const when = moment && date ? ` before ${moment} on ${date}` : moment ? ` before ${moment}` : date ? ` by ${date}` : "";
  const planBits = [moment ? `at ${moment}` : "", date ? `on ${date}` : "", planned ? `in ${planned}` : ""].filter(Boolean).join(", ");
  return {
    launch_checklist: steps.map((s) => `- ${s.done ? "✓" : "○"} ${s.label}`).join("\n"),
    launch_next_step: next ? next.label : "You're all set — results are showing on your dashboard",
    launch_next_step_how: next ? next.how : "Open your dashboard to read them, and ask us anything with “What does this mean?”.",
    launch_next_step_url: `${site}${next?.path || `/${o.short_name}/dashboard`}`,
    launch_when: when,
    launch_plan_line: planBits ? `We have ${o.name} down to launch ${planBits}.` : "",
    launch_date: date,
    launch_moment: moment,
    launch_countries: planned,
  };
}

/** Plain text of the checklist — to paste into WhatsApp or a call note. */
export function launchSummaryText(o: LaunchOrg, siteUrl: string, countryName: (code: string) => string = (c) => c): string {
  const v = launchVars(o, siteUrl, countryName);
  return [`${o.name} — road to launch`, v.launch_checklist.replace(/^- /gm, ""), "", `Next: ${v.launch_next_step}`, v.launch_next_step_how, v.launch_next_step_url]
    .filter((l, i, a) => !(l === "" && a[i - 1] === ""))
    .join("\n");
}
