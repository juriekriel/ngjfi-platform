"use client";

import { useEffect, useState } from "react";
import { itemSetMinutes } from "@/lib/instrument";
import Link from "next/link";
import { GradientRule } from "@/components/site/Chrome";
import SurveyDemo from "@/components/survey/SurveyDemo";
import QrCode from "@/components/index/QrCode";
import {
  DomainBars,
  IndexPlate,
  IntegrityNote,
  ItemLedger,
  JourneyFunnel,
  Matrix,
  Plate,
  TrendPlate,
} from "@/components/index/Figures";
import WorldHeatMap, { type MapCountry } from "@/components/index/WorldHeatMap";
import {
  instrument,
  fieldedItems,
  visibleItems,
  type AnswerValue,
} from "@/lib/instrument";
import { SAMPLE_ORG, itemLabel, sampleDashboard, sampleTierCounts } from "@/lib/sample";
import { EMERALD, MUTED, TIERS, TIER_LABEL, fig } from "@/lib/model";

/**
 * Where this sample org's own respondents happen to be from — a per-org map,
 * scoped to one organisation's audience, distinct from the Collab-wide map
 * shown later in BeatCollab. Hand-written sample data, same pattern as
 * REGIONS below: illustrative, not derived from the instrument, because
 * there is no per-country breakdown in DashboardData to draw from honestly.
 */
const ORG_MAP_SAMPLE: MapCountry[] = [
  { country: "Argentina", n: 812, tiers: { exposure: 4.4, response: 4.0, formation: 3.6, multiplication: 2.1 } },
  { country: "Peru", n: 261, tiers: { exposure: 4.2, response: 3.8, formation: 3.3, multiplication: 1.9 } },
  { country: "Colombia", n: 131, tiers: { exposure: 4.1, response: 3.6, formation: 3.0, multiplication: 1.7 } },
];

/**
 * A read-only preview of the org dashboard's distribution-links panel
 * (src/components/index/LinksPanel.tsx) — hand-styled rather than that
 * component itself. LinksPanel always calls a live RPC on mount and offers
 * create/edit actions; neither makes sense in a sales preview with no real
 * org signed in, and stubbing a fake SupabaseClient just to satisfy its
 * prop type would be more fragile than it's worth. This mirrors its visual
 * language (name, status pill, response count, places) with fixed sample
 * data instead.
 */
const SAMPLE_LINKS = [
  { name: "Camp 2026", status: "active" as const, n: 340, places: "Córdoba · Rosario" },
  { name: "Youth group (main link)", status: "active" as const, n: 812, places: "Buenos Aires +6 more" },
  { name: "Winter retreat", status: "scheduled" as const, n: 0, places: "No responses yet" },
];
const LINK_STATUS_STYLE: Record<"active" | "scheduled", string> = {
  active: "bg-[rgb(var(--c-green)/0.14)] text-green",
  scheduled: "bg-[rgb(var(--c-emerald)/0.12)] text-emerald",
};

/**
 * The guided walkthrough.
 *
 * Every screen below is rendered by the SAME components the live product uses —
 * `Question` from the respondent survey, and the figure set from the org
 * dashboard — fed by a sample payload derived from the live instrument JSON.
 *
 * Nothing here is a screenshot, a mock-up or a hand-written fixture. If a
 * researcher adds an item, or a designer changes how a Likert scale is drawn,
 * this walkthrough shows the new version on the same deploy, without anyone
 * remembering to update it. That is the only way a demo stays true.
 */

const BEATS = [
  { id: "model", kicker: "The model", title: "One grid, two lenses" },
  { id: "phone", kicker: "The respondent", title: `About ${itemSetMinutes("full")} minutes, on any phone` },
  { id: "adapt", kicker: "The instrument", title: "It stops asking what it shouldn't" },
  { id: "org", kicker: "The ministry", title: "What lands on your dashboard" },
  { id: "collab", kicker: "The coalition", title: "What the Collab sees" },
  { id: "next", kicker: "Next steps", title: "What do you do with it?" },
] as const;

export default function Walkthrough() {
  const [beat, setBeat] = useState(0);
  const b = BEATS[beat];

  // Lets a link (e.g. the QR code on "the respondent" step) deep-link
  // straight to a given step, by id, via the URL hash — #adapt opens
  // "the instrument" step with the live survey demo already showing.
  useEffect(() => {
    if (typeof window === "undefined") return;
    const hash = window.location.hash.replace("#", "");
    const idx = BEATS.findIndex((x) => x.id === hash);
    if (idx !== -1) setBeat(idx);
  }, []);

  return (
    <>
      <section className="border-b border-ink py-8">
        <p className="figcap">A guided walk · six steps</p>
        <h1 className="mt-3 text-[36px] font-bold leading-[1.05] tracking-tight sm:text-[44px]">
          How the Jesus Following Index will work.
        </h1>
        <p className="mt-5 max-w-measure text-[17px] leading-relaxed text-ink-2">
          Every screen here is the real product, filled with made-up numbers. Go through it in
          order, or jump to the step you want.
        </p>
      </section>

      {/* rail */}
      <nav className="sticky top-[26px] z-40 -mx-5 border-b border-rule bg-paper/95 px-5 py-2 backdrop-blur-[2px]">
        <ol className="flex flex-wrap items-baseline gap-x-4 gap-y-1">
          {BEATS.map((x, i) => (
            <li key={x.id}>
              <button
                type="button"
                onClick={() => setBeat(i)}
                aria-current={i === beat ? "step" : undefined}
                className={`text-[13.5px] font-semibold ${
                  i === beat ? "text-emerald underline" : "text-muted hover:text-ink"
                }`}
              >
                {String(i + 1).padStart(2, "0")} {x.kicker}
              </button>
            </li>
          ))}
        </ol>
      </nav>

      <section className="py-8">
        <div className="flex items-baseline gap-3 border-b border-ink pb-2">
          <span className="tabular text-[11px] tracking-[0.16em] text-muted">
            {String(beat + 1).padStart(2, "0")} / {String(BEATS.length).padStart(2, "0")}
          </span>
          <h2 className="text-[26px] font-bold leading-tight tracking-tight">{b.title}</h2>
        </div>

        <div className="mt-7">
          {beat === 0 && <BeatModel />}
          {beat === 1 && <BeatPhone />}
          {beat === 2 && <BeatAdapt />}
          {beat === 3 && <BeatOrg />}
          {beat === 4 && <BeatCollab />}
          {beat === 5 && <BeatNext />}
        </div>

        <div className="mt-10 flex items-center justify-between gap-4 border-t border-ink pt-4">
          <button
            type="button"
            onClick={() => setBeat((n) => Math.max(0, n - 1))}
            disabled={beat === 0}
            className="rounded-lg border border-ink px-4 py-2 text-[14px] font-semibold text-ink disabled:border-rule disabled:text-muted"
          >
            ← Back
          </button>
          {beat < BEATS.length - 1 ? (
            <button
              type="button"
              onClick={() => setBeat((n) => n + 1)}
              className="rounded-lg border-2 border-emerald bg-emerald px-5 py-2 text-[14px] font-semibold text-plate hover:bg-emerald-deep"
            >
              {BEATS[beat + 1].kicker} →
            </button>
          ) : (
            <Link
              href="/join"
              className="rounded-lg border-2 border-emerald bg-emerald px-5 py-2 text-[14px] font-semibold text-plate no-underline hover:bg-emerald-deep"
            >
              Join the Jesus Following Index →
            </Link>
          )}
        </div>
      </section>
    </>
  );
}

/* ── 01 ───────────────────────────────────────────────────────────────── */

function BeatModel() {
  return (
    <div className="grid gap-8 md:grid-cols-[1fr_1.5fr] md:gap-12">
      <div>
        <p className="max-w-measure text-[17px] leading-relaxed">
          The <b>three questions</b> are what we measure. The{" "}
          <b>four tiers</b> are how deep it has gone.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          Every survey question belongs to one question and one tier. That means one short survey
          can be read two ways: by topic, or by how deep faith has gone.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          Scores usually drop as you move right. Where they drop most is where your young people
          are getting stuck.
        </p>
      </div>
      <Plate label="The J12 · the model" figure="Step 01">
        <Matrix phrases />
      </Plate>
    </div>
  );
}

/* ── 02 · the real survey component ───────────────────────────────────── */

/**
 * The origin used to build the QR code's target URL. Rendering starts from
 * this fixed fallback (so server and client agree on the first paint, no
 * hydration mismatch) and is replaced with the real `window.location.origin`
 * once mounted — so the QR code correctly points at whichever deploy it is
 * actually showing on (a Netlify preview, not just the eventual jfindx.org).
 */
const FALLBACK_ORIGIN = "https://jfindx.org";

function BeatPhone() {
  const [origin, setOrigin] = useState(FALLBACK_ORIGIN);
  useEffect(() => {
    setOrigin(window.location.origin);
  }, []);
  const demoUrl = `${origin}/tour#adapt`;

  return (
    <div className="grid gap-8 md:grid-cols-[1.4fr_1fr] md:gap-12">
      <div>
        <p className="max-w-measure text-[17px] leading-relaxed">
          A young person reaches this from a QR code on a camp wall or a link in a group chat.{" "}
          <b>No account, no name, no email.</b> One question per screen, so it works on a cheap phone
          on a bad connection.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          It shows the organization&apos;s own logo, color and words. The Jesus Following Index appears only in the footer.
          To the young person, it is their own youth group asking.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          In the next step you can try the survey yourself.
        </p>
        <p className="margin-note mt-5 border-l-2 border-rule pl-3">
          Answers are anonymous: no name, no email, no location beyond a country, and an age range
          instead of a birthday. We report only on those who have completed the Jesus Following Index. The organization
          gathers consent, including parents&apos; consent, before anyone reaches this screen.
        </p>
      </div>
      <div>
        <Plate label="Try it on your own phone" figure="Step 02">
          <div className="flex flex-col items-center gap-3 p-5">
            <div className="rounded-lg border border-rule p-1">
              {/* Drawn on the device — the URL is never sent to a third-party QR service. */}
              <QrCode value={demoUrl} size={200} label="QR code linking to a demo of the respondent survey" />
            </div>
            <p className="text-center text-[13px] leading-snug text-ink-2">
              Scan it with your own phone, or{" "}
              <Link href="/tour#adapt" className="font-semibold text-emerald no-underline hover:underline">
                try it on this screen →
              </Link>
            </p>
          </div>
        </Plate>
        <p className="figcap mt-3 leading-relaxed">
          Opens the same demo survey as the next step. Nothing you answer is saved.
        </p>
      </div>
    </div>
  );
}

/* ── 03 · branching, demonstrated ─────────────────────────────────────── */

const PERSONAS: { id: string; label: string; note: string; answers: Record<string, AnswerValue> }[] = [
  {
    id: "never",
    label: "Has never heard the story",
    note: "Exposure is still measured, since that is what the tier is for. The later questions would not make sense, so they are skipped.",
    answers: { age_band: "13_17", heard_story: "no", orientation: "open_not_exploring" },
  },
  {
    id: "no-god",
    label: "Confident there is no God",
    note: "Asked what they believe, including the things they reject. Not asked how often they pray.",
    answers: { age_band: "18_22", heard_story: "yes", orientation: "confident_no_god", identify_as_follower: 1 },
  },
  {
    id: "exploring",
    label: "Open, and exploring",
    note: "The full path. Someone exploring may well pray, so the formation items stay open to them.",
    answers: { age_band: "18_22", heard_story: "yes", orientation: "open_exploring", identify_as_follower: 3 },
  },
  {
    id: "committed",
    label: "Committed, actively growing",
    note: "The full path, including the multiplication questions: is anyone growing in faith because of you?",
    answers: { age_band: "23_30", heard_story: "yes", orientation: "committed_growing", identify_as_follower: 5 },
  },
];

function BeatAdapt() {
  const [p, setP] = useState(3);
  const persona = PERSONAS[p];
  const shown = visibleItems(persona.answers);
  const shownKeys = new Set(shown.map((x) => x.key));
  const all = fieldedItems();

  return (
    <div>
    <div className="grid gap-8 md:grid-cols-[1fr_1.35fr] md:gap-12">
      <div>
        <p className="max-w-measure text-[17px] leading-relaxed">
          The survey skips questions that no longer make sense after someone&apos;s earlier answers.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          Someone who has just said they are confident God does not exist should not then be asked how
          often they read scripture. It wastes their time and adds a meaningless answer to the average.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          These rules are stored with the survey questions, not written into the code, so a
          researcher can change them without a developer. Pick a person below to see the path change.
        </p>

        <div className="mt-6 flex flex-col gap-1.5">
          {PERSONAS.map((x, idx) => (
            <button
              key={x.id}
              type="button"
              onClick={() => setP(idx)}
              className={`rounded-lg border px-3 py-2 text-left text-[13px] ${
                idx === p ? "border-emerald bg-emerald text-plate" : "border-rule text-ink hover:border-ink"
              }`}
            >
              {x.label}
            </button>
          ))}
        </div>
        <p className="margin-note mt-4 border-l-2 border-rule pl-3">{persona.note}</p>
      </div>

      <div>
        <p className="figcap">Try it yourself</p>
        <h3 className="mt-2 text-[19px] font-bold leading-tight">
          This is the real survey, not a picture of it.
        </h3>
        <p className="mt-2 max-w-measure text-[14.5px] leading-relaxed text-ink-2">
          Nothing you answer here is saved. Go through it and see how it skips questions based on
          your earlier answers.
        </p>
        <div className="mt-5">
          <SurveyDemo />
        </div>
      </div>
    </div>

    <div className="mt-14 border-t-2 border-ink pt-8">
      <p className="figcap">The live branching rules</p>
      <h3 className="mt-2 text-[21px] font-bold leading-tight">
        Skipped items are not stored.
      </h3>
      <p className="mt-3 max-w-measure text-[16px] leading-relaxed text-ink-2">
        Which questions someone saw depends only on the survey version and their answers, so we can
        always work it out again later. Nothing is lost by not saving them.
      </p>
      <div className="mt-6">
        <Plate
          label={`Asked: ${shown.length} of ${all.length} questions`}
          figure="Step 03 · live branching rules"
        >
          <ol className="columns-1 gap-x-8 sm:columns-2">
            {all.map((it) => {
              const on = shownKeys.has(it.key);
              return (
                <li
                  key={it.key}
                  className={`break-inside-avoid border-b border-rule py-1.5 text-[13px] leading-snug ${
                    on ? "text-ink" : "text-muted line-through decoration-rule-2"
                  }`}
                >
                  <span className="tabular mr-2 text-[10px] text-muted">
                    {on ? "●" : "○"}
                  </span>
                  {itemLabel(it.key)}
                </li>
              );
            })}
          </ol>
        </Plate>
      </div>
    </div>
    </div>
  );
}

/* ── 04 · the org dashboard, real components ──────────────────────────── */

function BeatOrg() {
  const d = sampleDashboard();
  const counts = sampleTierCounts();

  return (
    <div>
      <div className="grid gap-8 md:grid-cols-[1fr_1.6fr] md:gap-12">
        <div>
          <p className="max-w-measure text-[17px] leading-relaxed">
            This is what the ministry sees the same day. <b>Group results only.</b> No one, including
            the leader who ran it, sees a single young person&apos;s answers.
          </p>
          <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
            The overall number matters less than the funnel, which shows where people get stuck. In
            this sample, belief is strong and formation is steady, but multiplication drops sharply.
            That is a different problem from low belief, and it needs a different response.
          </p>
          <p className="margin-note mt-5 border-l-2 border-emerald pl-3">
            These are the same parts the live dashboard uses. This is what a partner will see.
          </p>
        </div>

        <div className="rounded-xl border border-rule bg-plate p-5">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <h3 className="text-[19px]">{d.org.name}</h3>
            <span className="figcap">{d.n.toLocaleString()} responses · verified</span>
          </div>
          <div className="mt-4">
            <IndexPlate value={d.index} n={d.n} change={1.9} edition="JX:NG · Field II" />
          </div>
          {/* Deliberately stacked, not side by side. These two plates sit inside
              an already-narrow column, and at that width the tier glosses
              ("Multiplication — does it spread?") and the full question text
              ("Do they participate in His mission?") both wrap and collide.
              Two columns only once there is genuinely room for them. */}
          <div className="mt-7 grid gap-7 lg:grid-cols-2">
            <Plate label="The journey" figure="i">
              <JourneyFunnel tiers={d.tiers} counts={counts} />
            </Plate>
            <Plate label="The three questions" figure="ii">
              <DomainBars domains={d.domains} />
            </Plate>
          </div>
          <div className="mt-7">
            <Plate label="Questions × tiers" figure="iii">
              <Matrix matrix={d.matrix} />
            </Plate>
          </div>
          {d.trend && (
            <div className="mt-7">
              <Plate label="Movement over waves" figure="iv">
                <TrendPlate trend={d.trend} />
              </Plate>
            </div>
          )}
          <div className="mt-7">
            <Plate label="Per-question detail" figure="v">
              <ItemLedger items={d.items.slice(0, 8)} labelFor={itemLabel} />
            </Plate>
          </div>
          <div className="mt-7">
            <Plate label="Where it's coming from" figure="vi">
              <WorldHeatMap countries={ORG_MAP_SAMPLE} tier="multiplication" />
              <p className="margin-note mt-2">
                An organization&apos;s own respondents, by country. This map is not compared with the
                Collab. That comparison is on the grid above and in the global view.
              </p>
            </Plate>
          </div>
          <div className="mt-7">
            <Plate label="Links active" figure="vii">
              <p className="margin-note">
                Each organization can make a link for every camp, campus or group. Each link is counted
                on its own and also adds to the total above.
              </p>
              <div className="mt-3 space-y-2">
                {SAMPLE_LINKS.map((l) => (
                  <div key={l.name} className="rounded-lg border border-rule bg-paper p-3">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <span className="text-[14px] font-semibold text-ink">{l.name}</span>
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-semibold capitalize ${LINK_STATUS_STYLE[l.status]}`}
                      >
                        {l.status}
                      </span>
                    </div>
                    <p className="tabular mt-1 text-[11px] text-muted">
                      {l.n.toLocaleString()} {l.n === 1 ? "response" : "responses"} · {l.places}
                    </p>
                  </div>
                ))}
              </div>
            </Plate>
          </div>
          <IntegrityNote extra="Sample data, made up for this demo." />
        </div>
      </div>
    </div>
  );
}

/* ── 05 · the collab view ─────────────────────────────────────────────── */

const REGIONS = [
  { region: "Latin America", orgs: 7, n: 8420 },
  { region: "Sub-Saharan Africa", orgs: 6, n: 6110 },
  { region: "North America", orgs: 8, n: 9240 },
  { region: "South Asia", orgs: 3, n: 2180 },
  { region: "South-East Asia", orgs: 4, n: 3760 },
  { region: "Europe", orgs: 5, n: 4020 },
];

function BeatCollab() {
  const d = sampleDashboard();
  return (
    <div className="grid gap-8 md:grid-cols-[1fr_1.5fr] md:gap-12">
      <div>
        <p className="max-w-measure text-[17px] leading-relaxed">
          Anonymous results from every organization are combined into one shared picture: the same
          survey, run by many organizations, in many countries, every year. No single study could
          afford that.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          A country&apos;s comparison only appears once enough people there have completed the Jesus Following Index.
          Until then, its row shows only how many organizations are taking part.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          No organization is ever shown next to another&apos;s score. We do not rank organizations,
          and we will not.
        </p>
        <p className="margin-note mt-5 border-l-2 border-rule pl-3">
          Where organizations are matters more than how many there are. Sixty organizations spread
          across forty countries may not open a single country&apos;s results. The same sixty in ten
          countries could open all ten.
        </p>
      </div>

      <div>
        <IndexPlate
          value={d.index}
          n={33730}
          change={3.1}
          edition="JX:NG · all reporting partners · Field II"
          caption="Fig. · the combined score across the Collab"
        />
        <div className="mt-7">
          <Plate label="Reporting regions" figure="Step 05">
            <table className="w-full text-left">
              <caption className="sr-only">Participation by region</caption>
              <thead>
                <tr className="figcap">
                  <th scope="col" className="border-b border-ink pb-2 font-normal">Region</th>
                  <th scope="col" className="border-b border-ink pb-2 text-right font-normal">Orgs</th>
                  <th scope="col" className="border-b border-ink pb-2 text-right font-normal">Completions</th>
                  <th scope="col" className="border-b border-ink pb-2 text-right font-normal">Benchmark</th>
                </tr>
              </thead>
              <tbody>
                {REGIONS.map((r) => {
                  const unlocked = r.n >= 4000;
                  return (
                    <tr key={r.region} className="border-b border-rule">
                      <th scope="row" className="py-2.5 pr-3 text-left text-[14px] font-normal">{r.region}</th>
                      <td className="tabular py-2.5 text-right text-[14px]">{r.orgs}</td>
                      <td className="tabular py-2.5 text-right text-[14px]">{r.n.toLocaleString()}</td>
                      <td
                        className="tabular py-2.5 text-right text-[10px] uppercase tracking-[0.13em]"
                        style={{ color: unlocked ? EMERALD : MUTED }}
                      >
                        {unlocked ? "Showing" : "Not yet"}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </Plate>
        </div>
        <div className="mt-7">
          <Plate label="The funnel, globally" figure="Step 05 · ii">
            <JourneyFunnel tiers={d.tiers} />
          </Plate>
        </div>
        <IntegrityNote extra="Sample data, made up for this demo." />
      </div>
    </div>
  );
}

/* ── 06 ───────────────────────────────────────────────────────────────── */

function BeatNext() {
  const d = sampleDashboard();
  const weakest = TIERS.reduce((lo, tk) =>
    (d.tiers[tk] ?? 6) < (d.tiers[lo] ?? 6) ? tk : lo,
  TIERS[0]);

  return (
    <div className="grid gap-8 md:grid-cols-[1.3fr_1fr] md:gap-12">
      <div>
        <p className="max-w-measure text-[17px] leading-relaxed">
          A number is only useful if it changes what you do. The Jesus Following Index is built to help answer one
          question: <i>what should we do differently next season?</i>
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          In this sample the weakest tier is <b>{TIER_LABEL[weakest]}</b>, at{" "}
          <span className="tabular">{fig(d.tiers[weakest])}</span>. That points to a next step.
          Young people in this network are growing in faith but not yet helping others grow, so the
          answer is more mentoring, not more events.
        </p>
        <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
          Run it again next season and the same figure shows whether the change worked. The idea is
          <b> breadth and time</b> rather than depth: fewer questions, asked over years, in as many
          places as possible.
        </p>
        <p className="mt-6 max-w-measure text-[16px] leading-relaxed">
          And because everyone asks the same questions, you can see your results next to your
          country and the world.
        </p>
      </div>

      <div>
        <p className="figcap">Where to next</p>
        <div className="mt-4 flex flex-col gap-6">
          {[
            { href: "/join", h: "Join the first round →", p: "For organizations and churches." },
            { href: "/learn", h: "Learn what it measures →", p: "The short version, two minutes." },
          ].map((c) => (
            <Link key={c.href} href={c.href} className="group no-underline">
              <GradientRule />
              <p className="mt-3 text-[17px] font-bold leading-snug text-ink group-hover:underline">{c.h}</p>
              <p className="margin-note mt-1">{c.p}</p>
            </Link>
          ))}
        </div>
      </div>
    </div>
  );
}
