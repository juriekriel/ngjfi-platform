"use client";

/**
 * /learn · "How the survey itself works" — the two paths through the survey.
 *
 * Two blocks, Engaged and Unengaged (the instrument's own `branch` split).
 * Hover says who each one is for; clicking one walks through that path's big
 * parts in order: the four tiers, then Drivers and Journey. Every count and
 * every question shown is read from the live instrument (full survey), so
 * this can never drift from what young people are actually asked.
 */
import { useMemo, useState } from "react";
import Link from "next/link";
import { fieldedItems, type InstrumentItem } from "@/lib/instrument";
import { TIERS, TIER_LABEL, TIER_TINT } from "@/lib/model";

type Branch = "engaged" | "unengaged";
type StepKey = (typeof TIERS)[number] | "driver" | "journey";

const PATHS: { key: Branch; label: string; who: string; scored: string }[] = [
  { key: "engaged", label: "Engaged", who: "They would call themselves Christians", scored: "Scored into the Jesus Following Index." },
  { key: "unengaged", label: "Unengaged", who: "They would not call themselves Christians", scored: "Scored into the separate Exploration Index, never mixed with the main score." },
];

const STEPS: StepKey[] = [...TIERS, "driver", "journey"];

const STEP_LABEL: Record<StepKey, string> = { ...TIER_LABEL, driver: "Drivers", journey: "Journey" } as Record<StepKey, string>;

const ABOUT: Record<Branch, Record<StepKey, string>> = {
  engaged: {
    exposure: "Have they encountered Jesus and what He taught?",
    response: "Have they responded and made faith their own?",
    formation: "Is faith shaping how they live, pray and read the Bible?",
    multiplication: "Are they helping someone else follow Jesus?",
    driver: "What shapes their faith today, and what helps or holds them back.",
    journey: "The people and experiences that brought them here, and what would help them take the next step.",
  },
  unengaged: {
    exposure: "Have they heard what Christians believe, and are they open to it?",
    response: "Are they weighing the big questions for themselves?",
    formation: "Are their beliefs and values shaping how they live?",
    multiplication: "Do they talk with others about belief and values?",
    driver: "What shapes their views about God, religion and faith.",
    journey: "What has shaped their views, and what makes following Jesus hard to consider.",
  },
};

const NEUTRAL = { bg: "rgb(var(--c-paper-deep))", fg: "rgb(var(--c-ink))" };

function itemsFor(all: InstrumentItem[], branch: Branch, step: StepKey): InstrumentItem[] {
  return all.filter((i) => {
    if (i.attention_check) return false;
    if ((i.branch ?? "engaged") !== branch) return false;
    if (step === "driver" || step === "journey") return i.section === step;
    return i.section === "index" && i.tier === step;
  });
}

export default function SurveyPaths() {
  const all = useMemo(() => fieldedItems(), []);
  const [branch, setBranch] = useState<Branch | null>(null);
  const [step, setStep] = useState(0);
  const path = PATHS.find((p) => p.key === branch) ?? null;

  const choose = (b: Branch) => {
    setBranch(b);
    setStep(0);
  };

  const key = STEPS[step];
  const items = branch ? itemsFor(all, branch, key) : [];
  const tint = key === "driver" || key === "journey" ? NEUTRAL : TIER_TINT[key];
  const unscored = key === "driver" || key === "journey";

  return (
    <div>
      <div role="tablist" aria-label="Choose a path through the survey" className="grid gap-3 sm:grid-cols-2">
        {PATHS.map((p) => {
          const on = p.key === branch;
          return (
            <button
              key={p.key}
              type="button"
              role="tab"
              aria-selected={on}
              aria-controls="survey-path-panel"
              onClick={() => choose(p.key)}
              className={`group rounded-2xl border-2 px-5 py-5 text-left transition-colors focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink ${
                on ? "border-ink bg-ink text-paper" : "border-rule bg-plate text-ink hover:border-ink"
              }`}
            >
              <span className="block text-[20px] font-bold leading-tight">{p.label}</span>
              <span
                className={`mt-1.5 block text-[14.5px] leading-snug transition-opacity ${
                  on ? "text-paper/85 opacity-100" : "text-ink-2 opacity-100 sm:opacity-0 sm:group-hover:opacity-100 sm:group-focus-visible:opacity-100"
                }`}
              >
                {p.who}
              </span>
            </button>
          );
        })}
      </div>

      <div id="survey-path-panel" role="tabpanel" aria-live="polite" className="mt-5">
        {!path ? (
          <p className="rounded-2xl border border-dashed border-rule-2 px-5 py-6 text-center text-[15px] text-ink-2">
            Choose a path to walk through it, step by step.
          </p>
        ) : (
          <div className="rounded-2xl border border-rule bg-plate p-5 shadow-sm sm:p-6">
            {/* the steps, in order */}
            <ol className="flex flex-wrap gap-2" aria-label={`${path.label} path`}>
              {STEPS.map((s, i) => {
                const n = itemsFor(all, path.key, s).length;
                const on = i === step;
                return (
                  <li key={s}>
                    <button
                      type="button"
                      onClick={() => setStep(i)}
                      aria-current={on ? "step" : undefined}
                      className={`rounded-full border px-3 py-1.5 text-[13px] font-semibold transition-colors ${
                        on ? "border-ink bg-ink text-paper" : "border-rule text-ink-2 hover:border-ink hover:text-ink"
                      }`}
                    >
                      {STEP_LABEL[s]} <span className={`tabular font-normal ${on ? "text-paper/75" : "text-muted"}`}>({n})</span>
                    </button>
                  </li>
                );
              })}
            </ol>

            {/* the step itself */}
            <div className="mt-5 rounded-xl px-4 py-4" style={{ background: tint.bg, color: tint.fg }}>
              <p className="tabular text-[11px] uppercase tracking-[0.14em] opacity-80">
                Step {step + 1} of {STEPS.length} · {items.length} {items.length === 1 ? "question" : "questions"}
              </p>
              <h3 className="mt-1 text-[22px] font-bold leading-tight">{STEP_LABEL[key]}</h3>
              <p className="mt-1 text-[15px] leading-snug">{ABOUT[path.key][key]}</p>
            </div>

            <ul className="mt-4 space-y-2.5">
              {items.map((i) => (
                <li key={i.key} className="border-l-2 border-rule pl-3 text-[14.5px] leading-snug text-ink">
                  {i.text.en}
                </li>
              ))}
            </ul>

            <p className="margin-note mt-4">
              {unscored ? "Not scored. Shown beside your results as grouped answers." : path.scored}
              {key === "driver" || key === "journey" ? " In the full survey only." : ""}
            </p>

            <div className="mt-5 flex items-center justify-between gap-3">
              <button
                type="button"
                onClick={() => setStep((s) => Math.max(0, s - 1))}
                disabled={step === 0}
                className="rounded-lg border border-rule px-4 py-2 text-[14px] font-semibold text-ink disabled:opacity-40"
              >
                ← Back
              </button>
              {step < STEPS.length - 1 ? (
                <button
                  type="button"
                  onClick={() => setStep((s) => Math.min(STEPS.length - 1, s + 1))}
                  className="rounded-lg border-2 border-ink bg-ink px-4 py-2 text-[14px] font-semibold text-paper"
                >
                  Next: {STEP_LABEL[STEPS[step + 1]]} →
                </button>
              ) : (
                <Link href="/survey" className="text-[14px] font-semibold text-emerald no-underline hover:underline">
                  See the full survey →
                </Link>
              )}
            </div>
          </div>
        )}
      </div>

      <p className="margin-note mt-4">
        Everyone starts with their age and where they are with Jesus, and finishes with gender and country. Here the
        questions are grouped by depth; in the survey they come question by question. Counts are for the full survey.
      </p>
    </div>
  );
}
