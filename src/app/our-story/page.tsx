import Link from "next/link";
import { Footer, GradientRule, Masthead } from "@/components/site/Chrome";
import { Matrix, Plate } from "@/components/index/Figures";
import LearnExplorer from "@/app/learn/LearnExplorer";
import { OPEN_QUESTIONS } from "@/data/history";
import { NAVY, VERMILLION } from "@/lib/model";
import { WELCOME_MINUTES } from "@/lib/instrument";

export const metadata = {
  title: "Our story — The Jesus Following Index",
  description:
    "The long version: the question the Collab could not answer, the fifty-country study that collapsed, and the pivot to a shared standard.",
};

/**
 * The DFW pilot — the one real finding the project has. Cited, never
 * synthetic. `value` is the pilot's actual measure: percentage of
 * respondents who affirmed each item. Kept in that raw form here (it is
 * the real number that was collected), and converted to the platform's
 * own 1–5 reporting scale only at render time via `to5` below — the same
 * transform every other score on this platform goes through (see
 * `src/lib/scoring.ts`'s `to5`, kept in lockstep with the SQL
 * `ngjfi_to_5()`), so this table reads on the same scale as everywhere
 * else on the site instead of the pre-migration-0029 0–100 convention.
 */
const DFW = [
  { label: "Affirm Jesus is the Son of God", value: 97 },
  { label: "Identify as followers of Jesus", value: 93 },
  { label: "Pray daily", value: 64 },
  { label: "Being mentored by someone", value: 48 },
  { label: "Attend church weekly", value: 36 },
  { label: "Mentoring someone else", value: 34 },
  { label: "Read the Bible daily", value: 26 },
];

/** 0–100 → 1–5, identical to scoring.ts's to5(). */
const to5 = (x: number) => Math.round((1 + (x / 100) * 4) * 10) / 10;

export default function HistoryPage() {
  return (
    <>
      <Masthead />

      <main className="mx-auto max-w-5xl px-5">
        {/* standfirst */}
        <section className="grid gap-8 py-10 md:grid-cols-[1.5fr_1fr] md:gap-12">
          <div>
            <p className="figcap">Our story · How did we get here?</p>
            <h1 className="mt-3 text-[38px] font-bold leading-[1.02] tracking-tight sm:text-[46px]">
              A coalition tried to buy a picture of youth faith.
              <br />
              It ended up{" "}
              <span className="bg-gradient-to-r from-emerald via-emerald-deep to-violet bg-clip-text text-transparent">
                building the measure
              </span>{" "}
              and giving it away.
            </h1>
            <p className="mt-6 max-w-measure text-[18px] leading-relaxed text-ink-2">
              That sentence is the whole through-line, and it took about eighteen months of expensive
              discovery to earn. What follows is the record — including the parts where the plan
              failed, because the shape of the thing now only makes sense against what it stopped
              being.
            </p>
          </div>
          <aside className="self-end">
            <p className="margin-note border-l-2 border-emerald pl-3">
              Six eras. Open one to read the steps, the arguments, and what each decision changed.
              Nothing here is marketing copy — it is compiled from the working documents, the meeting
              notes and the build sessions.
            </p>
          </aside>
        </section>

        {/* the explorable record */}
        <GradientRule />
        <LearnExplorer />

        {/* the one real finding */}
        <section className="py-10">
          <GradientRule className="mb-8" />
          <div className="grid gap-8 md:grid-cols-[1fr_1.4fr] md:gap-12">
            <div>
              <p className="figcap">The evidence that started it</p>
              <h2 className="mt-2 text-[27px] font-bold leading-tight tracking-tight">Belief outruns practice.</h2>
              <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
                The Dallas–Fort Worth pilot is the only data the project ran before the platform itself
                existed, and it did the job a pilot is supposed to do: it found a gap nobody could
                argue with. Near-universal assent to the beliefs. Barely a quarter reading scripture
                daily. And a third fewer people mentoring someone than being mentored.
              </p>
              <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
                That second gap — <b>the mentorship deficit</b> — is arithmetic with a horizon on it. A
                movement where fewer people reproduce than are being formed does not compound. It is
                also precisely why <i>multiplication</i> is a tier of its own rather than a footnote.
              </p>
              <p className="margin-note mt-5 border-l-2 border-rule pl-3">
                DFW pilot, Centiment panel, under-30s, 2025. Cited, not re-published as a platform
                figure — every score the platform itself reports comes from organizations running the
                Index, gated behind the same critical-mass rule as everything else on this site.
              </p>
            </div>
            <div>
              <Plate label="DFW pilot · under-30s identifying as followers" figure="Fig. 04 · real data">
                <table className="w-full text-left">
                  <caption className="sr-only">Dallas–Fort Worth pilot results</caption>
                  <tbody>
                    {DFW.map((r) => {
                      const v5 = to5(r.value);
                      return (
                        <tr key={r.label} className="border-b border-rule">
                          <th scope="row" className="w-[46%] py-2.5 pr-3 text-left text-[14px] font-normal leading-snug">
                            {r.label}
                          </th>
                          <td className="py-2.5 pr-3">
                            <div className="h-[9px] w-full border-b border-rule bg-paper-deep">
                              <div
                                className="h-full"
                                style={{ width: `${(v5 / 5) * 100}%`, background: v5 >= 3.4 ? NAVY : VERMILLION }}
                              />
                            </div>
                          </td>
                          <td className="tabular w-10 py-2.5 text-right text-[14px]">{v5.toFixed(1)}</td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </Plate>
              <p className="figcap mt-3 leading-relaxed">
                Shown on the platform&apos;s 1–5 scale, converted from the pilot&apos;s raw
                percentage-affirming for comparability with every other score on this site. Navy is
                level. Vermillion marks the practices that fall away — color only ever means
                something.
              </p>
            </div>
          </div>
        </section>

        {/* the model */}
        <section className="py-10">
          <GradientRule className="mb-8" />
          <p className="figcap">What it actually measures</p>
          <h2 className="mt-2 text-[27px] font-bold leading-tight tracking-tight">Three questions × four tiers.</h2>
          <div className="mt-5 grid gap-8 md:grid-cols-[1fr_1.6fr] md:gap-12">
            <div>
              <p className="max-w-measure text-[16px] leading-relaxed text-ink-2">
                The three questions are <i>what</i> we measure. The four tiers are <i>how deep it has
                gone</i>. Every item in the instrument carries exactly one of each, which is what makes
                a single {WELCOME_MINUTES}-minute survey readable through two completely different lenses.
              </p>
              <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
                Read across a row and you learn how far one question has traveled. Read down a column
                and you learn what an entire group has and has not yet reached. The narrowing between
                columns is the diagnosis.
              </p>
              <p className="margin-note mt-5 border-l-2 border-rule pl-3">
                This grid is rendered by the same component the live dashboard uses — with plain
                language in the cells instead of scores. There is no second, prettier version of the
                model kept for marketing.
              </p>
            </div>
            <Plate label="The J12 · the model" figure="Fig. 05">
              <Matrix phrases />
            </Plate>
          </div>
        </section>

        {/* integrity */}
        <section id="integrity" className="mt-4 overflow-hidden rounded-2xl bg-ink text-paper shadow-sm">
          <span aria-hidden className="block h-1 bg-gradient-to-r from-emerald via-emerald-deep to-violet" />
          <div className="px-6 py-10 sm:px-10 sm:py-12">
            <p className="figcap text-muted">The line that governs everything</p>
            <h2 className="mt-3 text-[30px] font-bold leading-[1.15] tracking-tight text-paper sm:text-[36px]">
              We will never claim to speak for a nation.
            </h2>
            <div className="mt-6 grid max-w-4xl gap-x-10 gap-y-4 text-[16px] leading-relaxed text-rule md:grid-cols-2">
              <p>
                Crowdsourced data is only responsible if you are honest about what it is. Every score
                on this platform carries its sample size. No benchmark appears for a country until
                enough people there have completed the Jesus Following Index.
              </p>
              <p>
                No organization ever sees another organization&apos;s results. No organization ever sees
                an individual response — not even its own respondents&apos;. There are no cross-org
                league tables, and there will not be.
              </p>
            </div>
          </div>
        </section>

        {/* open questions */}
        <section className="py-10">
          <GradientRule className="mb-8" />
          <p className="figcap">Still unsettled</p>
          <h2 className="mt-2 text-[27px] font-bold leading-tight tracking-tight">Questions we have not answered.</h2>
          <p className="mt-3 max-w-measure text-[16px] leading-relaxed text-ink-2">
            Publishing these is deliberate. A measurement standard that hides its open problems is not
            a standard, it is a product. If you have a view on any of them, we want it.
          </p>
          <ol className="mt-7 space-y-6">
            {OPEN_QUESTIONS.map((o, i) => (
              <li key={o.q} className="grid gap-2 border-t border-rule pt-3 md:grid-cols-[2.5rem_1fr_1.2fr] md:gap-6">
                <span className="tabular text-[11px] tracking-[0.16em] text-muted">
                  {String(i + 1).padStart(2, "0")}
                </span>
                <h3 className="text-[17px] font-semibold leading-snug text-ink">{o.q}</h3>
                <p className="text-[15px] leading-relaxed text-ink-2">{o.why}</p>
              </li>
            ))}
          </ol>
          <p className="mt-8 max-w-measure text-[16px] font-semibold leading-relaxed text-ink">
            Clay to be moulded — not a vase to be baked.
          </p>
        </section>

        {/* onward */}
        <section className="py-10">
          <GradientRule className="mb-8" />
          <div className="grid gap-4 sm:grid-cols-3">
            {[
              { href: "/learn", kicker: "Start here", title: "What is the Jesus Following Index", note: "The short version." },
              { href: "/tour", kicker: "Or", title: "See how it works", note: "A guided walk, one step at a time." },
              { href: "/join", kicker: "When you are ready", title: "Join the Jesus Following Index", note: "For organizations and churches.", lead: true },
            ].map((d) => (
              <Link
                key={d.href}
                href={d.href}
                className={`group flex flex-col rounded-2xl border p-5 no-underline shadow-sm transition-colors ${
                  d.lead ? "border-ink bg-ink text-paper hover:bg-ink/90" : "border-rule bg-plate text-ink hover:border-ink"
                }`}
              >
                <span className={`figcap ${d.lead ? "text-paper/70" : ""}`}>{d.kicker}</span>
                <span className="mt-2 text-[19px] font-bold leading-snug tracking-tight">{d.title} →</span>
                <span className={`mt-1 text-[14px] leading-relaxed ${d.lead ? "text-paper/80" : "text-ink-2"}`}>{d.note}</span>
              </Link>
            ))}
          </div>
        </section>
      </main>
      <Footer />
    </>
  );
}
