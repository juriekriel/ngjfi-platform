import { strict as assert } from "node:assert";
import { test } from "node:test";
import { readFileSync } from "node:fs";
import { daysToLaunch, joinNames, launchStage, launchSteps, launchSummaryText, launchVars, nextLaunchStep, type LaunchOrg } from "../src/lib/launch.ts";
import { LAUNCH_PLACEHOLDERS, renderEmail, unknownPlaceholders, usesLaunch } from "../src/lib/comms.ts";

const names: Record<string, string> = { US: "United States", AR: "Argentina", BR: "Brazil" };
const cn = (c: string) => names[c] ?? c;

const base: LaunchOrg = {
  org_id: "o1",
  slug: "word-of-life",
  short_name: "word-of-life",
  name: "Word of Life Fellowship",
  country: null,
  status: "active",
  is_demo: false,
  created_at: "2026-11-01T00:00:00Z",
  org_admin: null,
  team: 0,
  org_consent: { attested: false, attested_at: null, current: false },
  surveys: [{ link_id: null, name: "Your survey", state: "none", countries: [] }],
  test_links: 0,
  tests_completed: 0,
  completions: 0,
  last_completion_on: null,
  min_group_n: 10,
  plan: null,
  last_email: null,
};

test("a brand-new organization: not started, and the first step is the Collab's", () => {
  const steps = launchSteps(base, cn);
  assert.equal(steps.length, 7);
  assert.equal(launchStage(base), "not_started");
  const next = nextLaunchStep(steps)!;
  assert.equal(next.key, "admin");
  assert.equal(next.owner, "collab");
});

test("invited but not signed in is half-way, and the email says how to sign in", () => {
  const o = { ...base, org_admin: { email: "pastor@wol.org", name: null, source: "invite" as const } };
  const s = launchSteps(o, cn)[0];
  assert.equal(s.done, false);
  assert.equal(s.partial, true);
  assert.match(s.detail, /invited but hasn't signed in/);
  assert.equal(launchStage(o), "setting_up");
});

test("signed in + affirmed + one country confirmed = ready to launch; planned countries still to confirm are named", () => {
  const o: LaunchOrg = {
    ...base,
    org_admin: { email: "lead@wol.org", name: "Ana", source: "member" },
    team: 2,
    org_consent: { attested: true, attested_at: "2026-12-01T00:00:00Z", current: true },
    surveys: [{ link_id: null, name: "Your survey", state: "current", countries: ["US"] }],
    plan: { target_date: "2027-01-20", launch_moment: "Winter camp", planned_countries: ["US", "AR"], expected_reach: 300,
            channel: null, blockers: null, collab_owner: "Ulrich", next_touch: null, notes: null },
  };
  const steps = launchSteps(o, cn);
  assert.equal(launchStage(o, steps), "ready");
  const country = steps.find((s) => s.key === "country")!;
  assert.equal(country.done, true);
  assert.equal(country.partial, true);
  assert.match(country.detail, /Confirmed for United States; still to confirm: Argentina/);
  assert.equal(nextLaunchStep(steps)!.key, "test");
});

test("completions move it to collecting, then first results at the minimum group", () => {
  const live = { ...base, org_admin: { email: "a@b.org", name: null, source: "member" as const }, completions: 3 };
  assert.equal(launchStage(live), "collecting");
  assert.match(launchSteps(live).find((s) => s.key === "results")!.detail, /7 more to go/);
  assert.equal(launchStage({ ...live, completions: 10 }), "results");
});

test("the placeholders: checklist, next step, plan line — and nothing when there is no plan", () => {
  const o: LaunchOrg = { ...base, org_admin: { email: "lead@wol.org", name: "Ana", source: "member" },
    plan: { target_date: "2027-01-20", launch_moment: "Winter camp", planned_countries: ["US", "AR"], expected_reach: null,
            channel: null, blockers: null, collab_owner: null, next_touch: null, notes: null } };
  const v = launchVars(o, "https://jfindx.org/", cn);
  for (const p of LAUNCH_PLACEHOLDERS) assert.ok(p.key in v, p.key);
  assert.match(v.launch_checklist, /^- ✓ An Org Administrator has signed in$/m);
  assert.match(v.launch_checklist, /^- ○ Consent affirmed for all our surveys$/m);
  assert.equal(v.launch_next_step, "Consent affirmed for all our surveys");
  assert.equal(v.launch_next_step_url, "https://jfindx.org/word-of-life/dashboard?view=settings");
  assert.equal(v.launch_when, " before Winter camp on January 20, 2027");
  assert.equal(v.launch_plan_line, "We have Word of Life Fellowship down to launch at Winter camp, on January 20, 2027, in United States and Argentina.");
  const none = launchVars(base, "https://jfindx.org", cn);
  assert.equal(none.launch_when, "");
  assert.equal(none.launch_plan_line, "");
});

test("the seeded template renders for one organization with no blanks left and no empty paragraph", () => {
  const sql = readFileSync(new URL("../supabase/migrations/0071_launch_plans.sql", import.meta.url), "utf8");
  const body = /\$t\$([\s\S]*?)\$t\$/.exec(sql)![1];
  const subject = "{{org_name}}: your next step to a first survey";
  assert.deepEqual(unknownPlaceholders(body), []);
  assert.ok(usesLaunch(body));
  const e = renderEmail({ subject, body }, { email: "lead@wol.org", name: "Ana", org_name: base.name, org_slug: base.short_name },
    "https://jfindx.org", "Jurie", null, launchVars(base, "https://jfindx.org", cn));
  assert.deepEqual(e.missing, []);
  assert.equal(e.subject, "Word of Life Fellowship: your next step to a first survey");
  assert.match(e.html, /<ul[^>]*><li[^>]*>○ An Org Administrator has signed in<\/li>/);
  assert.doesNotMatch(e.html, /<p style="margin:0 0 16px;"><\/p>/);
  assert.doesNotMatch(e.text, /\n\n\n/);
});

test("helpers", () => {
  assert.equal(joinNames(["A", "B", "C"]), "A, B and C");
  assert.equal(daysToLaunch({ ...base, plan: null }.plan), null);
  assert.equal(daysToLaunch({ target_date: "2027-01-10" } as never, new Date("2027-01-01T15:00:00Z")), 9);
  assert.match(launchSummaryText(base, "https://jfindx.org", cn), /^Word of Life Fellowship — road to launch\n○ An Org Administrator/);
});

test("the launch board never shows respondent detail: the lib reads counts and staff facts only", () => {
  const src = readFileSync(new URL("../src/lib/launch.ts", import.meta.url), "utf8");
  assert.doesNotMatch(src, /age_band|gender|raw_value|normalized/);
});
