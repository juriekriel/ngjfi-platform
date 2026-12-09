/**
 * The Ministry Suite (Door 4, migration 0068) — the pure part.
 *
 * Everything here is arithmetic and wording over what suite_overview() returns,
 * so it can be tested without a database. Three rules it holds:
 *   - counts and Index scores sit side by side; nothing divides one by the
 *     other, and nothing claims a cause;
 *   - the reflection prompts are QUESTIONS, never findings;
 *   - age bands come from the live instrument's age question, never typed here.
 */
import type { Tier } from "./model";

/** The tier order and labels, passed in from src/lib/model (kept in one place there). */
export type SuiteModel = { tiers: readonly Tier[]; labels: Record<string, string> };

export type SuiteMeasure = {
  id: string;
  key: string;
  label: string;
  section: "attendance" | "responses" | "groups";
  tier: Tier | null;
  by_age_band: boolean;
  /** 'sum' adds a year up; 'latest' takes each gathering's last count (a snapshot). 0069. */
  rollup?: "sum" | "latest";
  custom: boolean;
};

export type SuiteYear = {
  year: number;
  meetings: number;
  totals: Record<string, number>;
  avg_weekly_headcount: number | null;
  weeks_recorded: number;
  weekly: { week: string; headcount: number }[];
};

export type SuiteIndexYear = {
  n: number | null;
  suppressed: boolean | null;
  min_group_n: number | null;
  index: number | null;
  tiers: Partial<Record<Tier, number | null>>;
};

export type SuiteMilestone = { id: string; date: string; title: string; note: string | null; tier: Tier | null };

export type SuiteOverview = {
  year: number;
  /** Set while the year is running ("9 Dec"): last year is then read to the same date (0069). */
  year_to_date?: string | null;
  measures: SuiteMeasure[];
  this: SuiteYear;
  prior: SuiteYear;
  index: { this: SuiteIndexYear; prior: SuiteIndexYear };
  milestones: SuiteMilestone[];
  recent: { series_id: string; series: string; kind: string; date: string; headcount: number | null }[];
  reflections: Record<string, string>;
};

export const SECTION_LABEL: Record<SuiteMeasure["section"], string> = {
  attendance: "Attendance",
  responses: "Responses",
  groups: "Groups and pathways",
};

export const KIND_LABEL: Record<string, string> = { gathering: "Gathering", event: "Event", group: "Group" };

/** Whole-percent change, or null when there is no base to compare with. */
export function pctChange(now: number | null | undefined, before: number | null | undefined): number | null {
  if (now == null || before == null || before === 0) return null;
  return Math.round(((now - before) / before) * 100);
}

export function pctText(p: number | null, toDate?: string | null): string {
  const when = toDate ? `last year to ${toDate}` : "last year";
  if (p == null) return "no earlier year to compare";
  if (p === 0) return `no change on ${when}`;
  return `${p > 0 ? "up" : "down"} ${Math.abs(p)}% on ${when}`;
}

/** An Index tier or score difference on the 1–5 scale, or null. */
export function scoreDelta(now: number | null | undefined, before: number | null | undefined): number | null {
  if (now == null || before == null) return null;
  return Math.round((now - before) * 100) / 100;
}

/** Below this, a move on the 1–5 scale is read as "held steady". */
export const FLAT = 0.05;
/** At or above this, a move is worth asking about on its own. */
export const NOTABLE = 0.15;

/** The Jesus Following Index side is only usable when the server did not suppress it. */
export function indexUsable(y: SuiteIndexYear | null | undefined): boolean {
  return !!y && y.suppressed === false && y.index != null;
}

export type TierRow = {
  tier: Tier;
  measure: SuiteMeasure | null;
  count: number | null;
  countBefore: number | null;
  countPct: number | null;
  score: number | null;
  scoreBefore: number | null;
  scoreDelta: number | null;
};

/**
 * One row per tier: the first measure tagged to that tier that has a count
 * this year (in the measures' own order), beside the Jesus Following Index tier score.
 */
export function tierRows(o: SuiteOverview, model: SuiteModel): TierRow[] {
  const nowOk = indexUsable(o.index.this);
  const beforeOk = indexUsable(o.index.prior);
  return model.tiers.map((tier) => {
    // A year's headcounts summed count the same people every week, so the
    // headcount is never a tier's count; it is shown as an average elsewhere.
    const tagged = o.measures.filter((m) => m.tier === tier && m.key !== "headcount");
    const measure = tagged.find((m) => (o.this.totals[m.key] ?? 0) > 0) ?? tagged[0] ?? null;
    const count = measure ? o.this.totals[measure.key] ?? null : null;
    const countBefore = measure ? o.prior.totals[measure.key] ?? null : null;
    const score = nowOk ? o.index.this.tiers[tier] ?? null : null;
    const scoreBefore = beforeOk ? o.index.prior.tiers[tier] ?? null : null;
    return {
      tier,
      measure,
      count,
      countBefore,
      countPct: pctChange(count, countBefore),
      score,
      scoreBefore,
      scoreDelta: scoreDelta(score, scoreBefore),
    };
  });
}

/** Total of every measure in a section, this year and last. */
export function sectionTotal(o: SuiteOverview, section: SuiteMeasure["section"], which: "this" | "prior" = "this"): number {
  return o.measures
    .filter((m) => m.section === section && m.key !== "headcount" && m.key !== "first_time_guests")
    .reduce((s, m) => s + (o[which].totals[m.key] ?? 0), 0);
}

export type Prompt = { key: string; tag: string; question: string };

/**
 * Patterns turned into questions for the team. Simple, published rules —
 * each prompt says which pattern raised it — and always one open question.
 */
export function reflectionPrompts(o: SuiteOverview, model: SuiteModel): Prompt[] {
  const TIER_LABEL = model.labels;
  const rows = tierRows(o, model);
  const out: Prompt[] = [];
  const fmt = (v: number) => v.toFixed(1);

  // 0. Within one tier, the count and the Jesus Following Index score parted ways this year.
  for (const r of rows) {
    if (!r.measure || r.countPct == null || r.scoreDelta == null || r.score == null || r.scoreBefore == null) continue;
    const m = movement(r.countPct, r.scoreDelta);
    if (m.kind !== "counts-only" && m.kind !== "index-only" && m.kind !== "apart") continue;
    const cd = countDirection(r.countPct);
    const counted = `${r.measure.label} ${cd === "held" ? "held" : cd === "up" ? `rose ${r.countPct}%` : `fell ${Math.abs(r.countPct)}%`} (${num(r.countBefore)} → ${num(r.count)})`;
    const id = indexDirection(r.scoreDelta);
    const scored = `the ${TIER_LABEL[r.tier]} tier ${id === "held" ? "held" : id === "up" ? "rose" : "fell"} (${fmt(r.scoreBefore)} → ${fmt(r.score)})`;
    const noted = o.milestones.filter((x) => x.tier === r.tier);
    const lead = noted.length ? ` You noted "${noted[noted.length - 1].title}" this year.` : "";
    out.push({
      key: `${r.tier}_parted`,
      tag: `${TIER_LABEL[r.tier]} · ${m.label.toLowerCase()}`,
      question:
        m.kind === "index-only"
          ? `${counted}, while ${scored}.${lead} What is shaping ${TIER_LABEL[r.tier].toLowerCase()} that your counts don't see?`
          : m.kind === "counts-only"
            ? `${counted}, while ${scored}.${lead} What would it take for that activity to show in how people answer?`
            : `${counted}, while ${scored}.${lead} What might explain them moving in opposite directions?`,
    });
  }

  // 1. A count rose at one tier while the next tier's Index score held or fell.
  for (let i = 0; i < rows.length - 1; i++) {
    const a = rows[i];
    const b = rows[i + 1];
    if (a.measure && a.countPct != null && a.countPct >= 10 && b.scoreDelta != null && b.scoreDelta <= FLAT && b.score != null) {
      const held = Math.abs(b.scoreDelta) < FLAT ? `held at ${fmt(b.score)}` : `fell to ${fmt(b.score)}`;
      out.push({
        key: `${a.tier}_up_${b.tier}_flat`,
        tag: `${TIER_LABEL[a.tier]} ↑ · ${TIER_LABEL[b.tier]} ${Math.abs(b.scoreDelta) < FLAT ? "flat" : "↓"}`,
        question: `${a.measure.label} rose ${a.countPct}% this year, but the ${TIER_LABEL[b.tier]} tier ${held}. What happened for people between ${TIER_LABEL[a.tier].toLowerCase()} and ${TIER_LABEL[b.tier].toLowerCase()}?`,
      });
    }
  }

  // 2. The largest Index tier move, if it is notable — tied to any milestones.
  const moves = rows.filter((r) => r.scoreDelta != null && Math.abs(r.scoreDelta) >= NOTABLE);
  if (moves.length) {
    const big = moves.reduce((x, y) => (Math.abs(y.scoreDelta!) > Math.abs(x.scoreDelta!) ? y : x));
    const dir = big.scoreDelta! > 0 ? "rose" : "fell";
    const ms = o.milestones.filter((m) => m.tier === big.tier || m.tier == null);
    const hint = ms.length
      ? ` You noted ${ms.length === 1 ? `"${ms[0].title}"` : `${ms.length} changes`} this year.`
      : ` You haven't noted a change under ${TIER_LABEL[big.tier]} this year.`;
    out.push({
      key: `${big.tier}_moved`,
      tag: `${TIER_LABEL[big.tier]} ${big.scoreDelta! > 0 ? "↑" : "↓"} · biggest move`,
      question: `The ${TIER_LABEL[big.tier]} tier ${dir} by ${Math.abs(big.scoreDelta!).toFixed(2)}, your biggest move this year.${hint} What do you think changed?`,
    });
  }

  // 3. The lowest tier, where the team still counted activity at that tier.
  const scored = rows.filter((r) => r.score != null);
  if (scored.length) {
    const low = scored.reduce((x, y) => (y.score! < x.score! ? y : x));
    if (low.measure && (low.count ?? 0) > 0) {
      out.push({
        key: `${low.tier}_lowest`,
        tag: `${TIER_LABEL[low.tier]} · lowest tier`,
        question: `You counted ${low.count!.toLocaleString()} (${low.measure.label.toLowerCase()}), yet ${TIER_LABEL[low.tier]} is your lowest tier at ${fmt(low.score!)}. What would it take for that activity to reach this tier?`,
      });
    }
  }

  // 4. No usable Index this year: a question about taking part, not a score.
  if (!indexUsable(o.index.this)) {
    const n = o.index.this.n ?? 0;
    const floor = o.index.this.min_group_n ?? 10;
    out.push({
      key: "index_not_yet",
      tag: "Index · not enough yet",
      question: `${n} of ${floor} people needed have completed the Jesus Following Index this year, so there are no scores to set beside your counts. What would help more young people take part?`,
    });
  }

  // 5. Always one open question.
  out.push({
    key: "open_year",
    tag: "Open question",
    question: "What changed most in your ministry this year, and why do you think it did?",
  });
  return out;
}

/** A count with thousands separators, or an em dash. Never a zero standing in for "not counted". */
export function num(n: number | null | undefined): string {
  return n == null ? "—" : n.toLocaleString("en-US");
}

/** Index completions beside an average week: reach, never representativeness. */
export function coverageLine(o: SuiteOverview): string | null {
  const n = o.index.this.n;
  const avg = o.this.avg_weekly_headcount;
  if (n == null || !avg) return null;
  return `${n.toLocaleString()} completed the Jesus Following Index, against ${avg.toLocaleString()} you counted on an average week.`;
}

/** Age bands a headcount can be split by: the instrument's own, minus those that end the survey. */
export type AgeBand = { key: string; label: string };
export function ageBandsFrom(
  items: { session_field?: string; options?: { value: string; text: Record<string, string> | { en: string }; ends_survey?: boolean }[] }[],
): AgeBand[] {
  const age = items.find((i) => i.session_field === "age_band");
  return (age?.options ?? [])
    .filter((o) => !o.ends_survey)
    .map((o) => ({ key: o.value, label: (o.text as { en: string }).en ?? o.value }));
}

/** Counts in the shape suite_record() takes. Blank fields are left out, never sent as zero. */
export function countsPayload(
  values: Record<string, string>,
): { measure: string; age_band: string; value: number }[] {
  const out: { measure: string; age_band: string; value: number }[] = [];
  for (const [k, raw] of Object.entries(values)) {
    const v = raw.trim();
    if (v === "") continue;
    const n = Number(v);
    if (!Number.isInteger(n) || n < 0) throw new Error("Counts must be whole numbers, zero or more.");
    const [measure, age_band = ""] = k.split("|");
    out.push({ measure, age_band, value: n });
  }
  return out;
}

/* ── Alongside the Jesus Following Index: several years at once (0069) ──── */

export type SuiteYearsData = {
  measures: SuiteMeasure[];
  /** Set when the current year is in view: every year's counts run 1 January to this date (0069). */
  year_to_date?: string | null;
  years: { year: number; counts: SuiteYear; index: SuiteIndexYear }[];
  milestones: SuiteMilestone[];
};

/** Below this, a count's change is read as "held" (whole percent). */
export const COUNT_FLAT_PCT = 5;

export type Direction = "up" | "down" | "held" | "unknown";
export type Movement = "together" | "apart" | "counts-only" | "index-only" | "both-held" | "unknown";

export function countDirection(pct: number | null): Direction {
  if (pct == null) return "unknown";
  return pct >= COUNT_FLAT_PCT ? "up" : pct <= -COUNT_FLAT_PCT ? "down" : "held";
}
export function indexDirection(d: number | null): Direction {
  if (d == null) return "unknown";
  return d >= FLAT ? "up" : d <= -FLAT ? "down" : "held";
}

/** How a count and its Index tier moved between two years. Describes; never explains. */
export function movement(countPct: number | null, scoreD: number | null): { kind: Movement; label: string } {
  const c = countDirection(countPct);
  const i = indexDirection(scoreD);
  if (c === "unknown" || i === "unknown") return { kind: "unknown", label: "Not enough to compare" };
  if (c === "held" && i === "held") return { kind: "both-held", label: "Both held steady" };
  if (c === i) return { kind: "together", label: "Moved together" };
  if (i === "held") return { kind: "counts-only", label: "Counts moved, Index held" };
  if (c === "held") return { kind: "index-only", label: "Index moved, counts held" };
  return { kind: "apart", label: "Moved apart" };
}

export type TierTrack = {
  tier: Tier;
  measure: SuiteMeasure | null;
  points: { year: number; count: number | null; score: number | null; n: number | null; usable: boolean }[];
  /** Every year-to-year change, oldest first. */
  moves: TierMove[];
  /** The latest change (the last of moves), or null with one year only. */
  last: TierMove | null;
};
export type TierMove = { from: number; to: number; countPct: number | null; scoreDelta: number | null; move: { kind: Movement; label: string } };

/**
 * One track per tier across the years: what was counted (the first measure
 * tagged to the tier that has data in any year; never the summed headcount)
 * beside the Jesus Following Index tier score, and how the last two years moved.
 */
export function tierTracks(d: SuiteYearsData, model: SuiteModel): TierTrack[] {
  return model.tiers.map((tier) => {
    const tagged = d.measures.filter((m) => m.tier === tier && m.key !== "headcount");
    const measure = tagged.find((m) => d.years.some((y) => (y.counts.totals[m.key] ?? 0) > 0)) ?? tagged[0] ?? null;
    const points = d.years.map((y) => {
      const usable = indexUsable(y.index);
      return {
        year: y.year,
        count: measure ? y.counts.totals[measure.key] ?? null : null,
        score: usable ? y.index.tiers[tier] ?? null : null,
        n: y.index.n,
        usable,
      };
    });
    const moves: TierMove[] = points.slice(1).map((b, i) => {
      const a = points[i];
      const countPct = pctChange(b.count, a.count);
      const sd = scoreDelta(b.score, a.score);
      return { from: a.year, to: b.year, countPct, scoreDelta: sd, move: movement(countPct, sd) };
    });
    return { tier, measure, points, moves, last: moves.at(-1) ?? null };
  });
}

/** One sentence per tier, in plain words, for the reading under each track. */
export function trackReading(t: TierTrack, model: SuiteModel): string {
  if (!t.last) return "One year so far: the comparison starts next year.";
  const { from, to, countPct, scoreDelta: sd } = t.last;
  const a = t.points[t.points.length - 2];
  const b = t.points[t.points.length - 1];
  const what = t.measure ? t.measure.label : "Nothing counted at this tier";
  const counted = !t.measure
    ? `${what}.`
    : countPct == null
      ? `${what}: ${num(b.count)} in ${to}.`
      : `${what} ${countDirection(countPct) === "held" ? "held" : countPct > 0 ? `up ${countPct}%` : `down ${Math.abs(countPct)}%`} (${num(a.count)} → ${num(b.count)}).`;
  const label = model.labels[t.tier];
  const idx = sd == null
    ? `The ${label} tier can't be compared: ${!a.usable || !b.usable ? "a year had too few completions" : "no score"}.`
    : `The ${label} tier ${indexDirection(sd) === "held" ? "held" : sd > 0 ? "rose" : "fell"} (${a.score!.toFixed(1)} → ${b.score!.toFixed(1)}, n ${a.n} → ${b.n}).`;
  return `${from} to ${to}: ${counted} ${idx}`;
}
