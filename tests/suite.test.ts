import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { TIERS, TIER_LABEL } from "../src/lib/model.ts";
import {
  ageBandsFrom,
  countsPayload,
  coverageLine,
  pctChange,
  reflectionPrompts,
  tierRows,
  type SuiteOverview,
} from "../src/lib/suite.ts";

const MODEL = { tiers: TIERS, labels: TIER_LABEL };
const read = (p: string) => readFileSync(p, "utf8");

const measures: SuiteOverview["measures"] = [
  { id: "1", key: "headcount", label: "Headcount", section: "attendance", tier: "exposure", by_age_band: true, custom: false },
  { id: "2", key: "first_time_guests", label: "First-time guests", section: "attendance", tier: "exposure", by_age_band: false, custom: false },
  { id: "3", key: "commitments", label: "First-time commitments", section: "responses", tier: "response", by_age_band: false, custom: false },
  { id: "4", key: "people_in_groups", label: "People in groups", section: "groups", tier: "formation", by_age_band: false, custom: false },
  { id: "5", key: "group_leaders", label: "Group leaders", section: "groups", tier: "multiplication", by_age_band: false, custom: false },
];

function overview(over: Partial<SuiteOverview> = {}): SuiteOverview {
  return {
    year: 2026,
    measures,
    this: { year: 2026, meetings: 50, totals: { headcount: 15600, first_time_guests: 486, commitments: 41, people_in_groups: 168, group_leaders: 19 }, avg_weekly_headcount: 312, weeks_recorded: 50, weekly: [] },
    prior: { year: 2025, meetings: 48, totals: { headcount: 13150, first_time_guests: 371, commitments: 39, people_in_groups: 150, group_leaders: 16 }, avg_weekly_headcount: 274, weeks_recorded: 48, weekly: [] },
    index: {
      this: { n: 138, suppressed: false, min_group_n: 10, index: 3.4, tiers: { exposure: 4.1, response: 3.5, formation: 3.2, multiplication: 2.4 } },
      prior: { n: 104, suppressed: false, min_group_n: 10, index: 3.2, tiers: { exposure: 4.0, response: 3.5, formation: 2.9, multiplication: 2.3 } },
    },
    milestones: [{ id: "m", date: "2026-06-01", title: "Mentoring track launched", note: null, tier: "formation" }],
    recent: [],
    reflections: {},
    ...over,
  };
}

test("tier rows pick a tagged measure with a count, beside the Index tier", () => {
  const rows = tierRows(overview(), MODEL);
  assert.deepEqual(rows.map((r) => r.tier), [...TIERS]);
  assert.equal(rows[0].measure?.key, "first_time_guests", "a summed headcount is never a tier count");
  assert.equal(rows[1].count, 41);
  assert.equal(rows[2].scoreDelta, 0.3);
  assert.equal(pctChange(486, 371), 31);
  assert.equal(pctChange(5, 0), null, "no base, no percentage");
});

test("a suppressed Index year shows no tier scores at all", () => {
  const o = overview();
  o.index.this = { n: 6, suppressed: true, min_group_n: 10, index: null, tiers: { exposure: 4 } };
  const rows = tierRows(o, MODEL);
  assert.ok(rows.every((r) => r.score === null && r.scoreDelta === null));
  const p = reflectionPrompts(o, MODEL);
  assert.ok(p.some((x) => x.key === "index_not_yet" && x.question.includes("6 of 10")));
});

test("prompts are questions raised by named patterns, always with one open question", () => {
  const p = reflectionPrompts(overview(), MODEL);
  const keys = p.map((x) => x.key);
  assert.ok(keys.includes("exposure_up_response_flat"), "guests up, response held");
  assert.match(p[0].question, /^First-time guests rose 31%/);
  assert.ok(keys.includes("formation_moved"), "formation is the biggest move");
  assert.ok(keys.includes("multiplication_lowest"), "lowest tier with activity counted");
  assert.equal(keys.at(-1), "open_year");
  for (const x of p) assert.ok(x.question.trim().endsWith("?"), `"${x.key}" is a question`);
  assert.equal(new Set(keys).size, keys.length, "keys are unique (answers are saved by key)");
});

test("nothing divides a count by an Index figure", () => {
  const src = read("src/lib/suite.ts");
  assert.doesNotMatch(src, /conversion/i);
  assert.match(coverageLine(overview()) ?? "", /^138 completed the Jesus Following Index, against 312/);
  for (const x of reflectionPrompts(overview(), MODEL)) assert.doesNotMatch(x.question, /\bbecause\b|caused by|led to/i);
});

test("age bands come from the instrument, minus the bands that end the survey", () => {
  const inst = JSON.parse(read("src/data/instrument.v7.json"));
  const bands = ageBandsFrom(inst.items);
  assert.ok(bands.length >= 1);
  assert.ok(!bands.some((b) => b.key === "under_13" || b.key === "over_30"));
  const lib = read("src/lib/suite.ts");
  assert.doesNotMatch(lib, /13_17|18_22|23_30/, "no age band typed in the Suite");
});

test("counts payload keeps blanks out and refuses anything but whole numbers", () => {
  assert.deepEqual(countsPayload({ "headcount|13_17": "64", commitments: "2", baptisms: "" }), [
    { measure: "headcount", age_band: "13_17", value: 64 },
    { measure: "commitments", age_band: "", value: 2 },
  ]);
  assert.throws(() => countsPayload({ headcount: "1.5" }));
  assert.throws(() => countsPayload({ headcount: "-3" }));
});

test("the Suite door is admin-only by default and leaves no person column", () => {
  const sql = read("supabase/migrations/0068_activity_suite.sql");
  assert.match(sql, /activity_suite_enabled boolean not null default false/);
  assert.match(sql, /my_role\(\) = 'admin'/);
  assert.doesNotMatch(sql, /\b(email|phone|birth\w*|first_name|last_name)\s+(text|date)/i);
  assert.doesNotMatch(sql, /insert into (public\.)?(sessions|responses)\b/i, "the Suite never writes respondent data");
  const page = read("src/app/[org]/suite/layout.tsx");
  assert.match(page, /index: false/, "never indexed");
  const migrations = readdirSync("supabase/migrations").filter((f) => /^\d{4}_/.test(f)).sort();
  assert.equal(migrations.at(-1), "0068_activity_suite.sql", "0068 is the newest migration");
});
