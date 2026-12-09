import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { TIERS, TIER_LABEL } from "../src/lib/model.ts";
import {
  ageBandsFrom,
  countsPayload,
  coverageLine,
  movement,
  tierTracks,
  trackReading,
  type SuiteYearsData,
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
  assert.match(p.find((x) => x.key === "exposure_up_response_flat")!.question, /^First-time guests rose 31%/);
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
  const migrations = readdirSync("supabase/migrations");
  assert.ok(migrations.includes("0068_activity_suite.sql"));
});



test("movement describes how a count and its tier moved, and never explains why", () => {
  assert.equal(movement(12, 0.2).kind, "together");
  assert.equal(movement(-8, -0.1).kind, "together");
  assert.equal(movement(13, 0.01).kind, "counts-only");
  assert.equal(movement(2, 0.3).kind, "index-only");
  assert.equal(movement(15, -0.2).kind, "apart");
  assert.equal(movement(1, 0.0).kind, "both-held");
  assert.equal(movement(null, 0.2).kind, "unknown");
  for (const [c, d] of [[12, 0.2], [13, 0], [2, 0.3], [15, -0.2], [0, 0]] as const)
    assert.doesNotMatch(movement(c, d).label, /because|caused|led to|so that/i);
});

test("tier tracks line counts up with Index tiers across years; suppressed years show no score", () => {
  const base = overview();
  const d: SuiteYearsData = {
    measures,
    milestones: [],
    years: [
      { year: 2024, counts: { ...base.prior, year: 2024, totals: { first_time_guests: 300, commitments: 30 } }, index: { n: 6, suppressed: true, min_group_n: 10, index: null, tiers: {} } },
      { year: 2025, counts: base.prior, index: base.index.prior },
      { year: 2026, counts: base.this, index: base.index.this },
    ],
  };
  const tracks = tierTracks(d, MODEL);
  const exp = tracks.find((t) => t.tier === "exposure")!;
  assert.equal(exp.measure?.key, "first_time_guests", "never the summed headcount");
  assert.deepEqual(exp.points.map((p) => p.count), [300, 371, 486]);
  assert.equal(exp.points[0].score, null, "suppressed year: no score");
  assert.equal(exp.last?.move.kind, "together", "guests +31%, Exposure +0.1");
  assert.equal(exp.moves.length, 2, "one change per pair of years");
  assert.equal(exp.moves[0].move.kind, "unknown", "the suppressed year can't be compared");
  assert.equal(tracks.find((t) => t.tier === "response")!.last?.move.kind, "counts-only", "commitments +5%, Response held");
  assert.match(trackReading(exp, MODEL), /^2025 to 2026: First-time guests up 31% \(371 → 486\)\. The Exposure tier rose \(4\.0 → 4\.1, n 104 → 138\)\.$/);
});

test("a tier whose count and Index score part ways raises its own question", () => {
  const o = overview();
  o.this.totals.commitments = 38; // down from 39: held, while Response rises
  o.index.this.tiers.response = 3.7;
  const p = reflectionPrompts(o, MODEL);
  const q = p.find((x) => x.key === "response_parted");
  assert.ok(q, "response_parted raised");
  assert.match(q!.question, /^First-time commitments held \(39 → 38\), while the Response tier rose \(3\.5 → 3\.7\)\. What is shaping response that your counts don't see\?$/);
});

test("a parted-ways question cites a change noted under that tier", () => {
  const o = overview();
  o.this.totals.commitments = 38;
  o.index.this.tiers.response = 3.7;
  o.milestones.push({ id: "r", date: "2026-03-08", title: "Summer camp moved to a smaller venue", note: null, tier: "response" });
  const q = reflectionPrompts(o, MODEL).find((x) => x.key === "response_parted")!;
  assert.match(q.question, /You noted "Summer camp moved to a smaller venue" this year\. What is shaping/);
});
