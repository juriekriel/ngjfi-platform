import Link from "next/link";
import { Footer, GradientRule, Masthead } from "@/components/site/Chrome";
import { CaveatMark, CountryCaveat } from "@/components/site/CountryCaveat";
import { AGE_RANGE, WELCOME_MINUTES } from "@/lib/instrument";
import rhythm from "@/data/church-rhythm.json";

export const metadata = {
  title: "For churches — The Jesus Following Index",
  description:
    "How a local church uses the Jesus Following Index through its year: decide why, tell parents, ask on a youth night, read it together, choose one focus, and ask again next year.",
};

/**
 * /churches — the church-centred pitch and process (Dec 2026).
 *
 * The same voice as the front page, written for a pastor: why a church would
 * use it, what it is safe to promise, and the church year with it. The year
 * itself lives in src/data/church-rhythm.json, which the church pitch PDF
 * (scripts/build-share-docs.py) reads too, so the page and the PDF can't drift.
 *
 * Same rules as everywhere: no figures, real or invented; answers anonymous to
 * everyone, including the church; country comparisons only once enough people
 * there have taken part.
 */

const WHY: { t: string; d: string; caveat?: boolean }[] = [
  {
    t: "Pastoral, not just numbers",
    d: "Attendance tells you who came. This shows who believes, who's growing, and who's helping someone else follow Jesus.",
  },
  {
    t: "Safe for your young people",
    d: "Anonymous to everyone, including you. A small youth group is protected too: results only show once enough people have answered.",
  },
  {
    t: "Fits your year",
    d: "One survey night a year, one conversation with your leaders, one focus for the season ahead. Then ask again.",
  },
  {
    t: "Part of something bigger",
    d: "Churches and ministries ask the same questions, so you can see your results beside your country's as more take part.",
    caveat: true,
  },
];

export default function ChurchesPage() {
  return (
    <>
      <Masthead />

      <main>
        {/* hero */}
        <section className="border-b border-rule bg-paper-deep/60">
          <div className="mx-auto grid max-w-6xl items-center gap-10 px-5 py-14 sm:px-8 md:grid-cols-[1.2fr_1fr] md:py-20">
            <div>
              <p className="figcap">For churches</p>
              <h1 className="mt-4 text-[38px] font-bold leading-[1.05] tracking-tight text-ink sm:text-[52px]">
                Know where your young people are with Jesus, not just who came on Sunday.
              </h1>
              <p className="mt-5 max-w-[34rem] text-[18.5px] leading-relaxed text-ink-2">
                The Jesus Following Index is a short, anonymous survey your young people{AGE_RANGE ? <> (aged {AGE_RANGE})</> : null} answer on their own phones,
                in about {WELCOME_MINUTES} minutes, under your church&apos;s name. Your leaders read the results together and choose what to grow next.
              </p>
              <div className="mt-8 flex flex-wrap gap-3">
                <Link
                  href="/join"
                  className="rounded-lg border-2 border-emerald bg-emerald px-6 py-3.5 text-[15px] font-semibold text-plate no-underline hover:bg-emerald-deep"
                >
                  Join the Jesus Following Index →
                </Link>
                <a
                  href="/share/JesusIndex-church-pitch.pdf"
                  className="rounded-lg border-2 border-ink bg-plate px-6 py-3.5 text-[15px] font-semibold text-ink no-underline hover:bg-ink hover:text-paper"
                >
                  Church pitch (PDF) ↓
                </a>
              </div>
            </div>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              src="/images/landing/prayer-640.webp"
              srcSet="/images/landing/prayer-640.webp 640w, /images/landing/prayer-1000.webp 1000w"
              sizes="(min-width: 768px) 440px, 90vw"
              alt="A young woman praying, eyes closed, hands together"
              className="mx-auto aspect-[4/5] w-full max-w-[440px] rounded-3xl object-cover shadow-lg"
            />
          </div>
        </section>

        <div className="mx-auto max-w-5xl px-5">
          {/* why */}
          <section aria-labelledby="why-heading" className="py-14">
            <p className="figcap">Why churches use it</p>
            <h2 id="why-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[34px]">
              A pastor&apos;s question, answered honestly.
            </h2>
            <ul className="mt-8 grid gap-4 sm:grid-cols-2">
              {WHY.map((w) => (
                <li key={w.t} className="rounded-2xl border border-rule bg-plate p-6">
                  <span aria-hidden className="block h-1 w-10 rounded-full bg-gradient-to-r from-emerald to-violet" />
                  <p className="mt-4 text-[19px] font-bold text-ink">
                    {w.t}
                    {w.caveat && <CaveatMark />}
                  </p>
                  <p className="mt-1.5 text-[15px] leading-relaxed text-ink-2">{w.d}</p>
                </li>
              ))}
            </ul>
            <CountryCaveat className="mt-6" />
          </section>

          {/* the church year */}
          <section aria-labelledby="year-heading" className="pb-16">
            <GradientRule className="mb-10" />
            <p className="figcap">The church year</p>
            <h2 id="year-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[34px]">
              Six steps. Once a year.
            </h2>
            <p className="mt-3 max-w-measure text-[16.5px] leading-relaxed text-ink-2">
              How a church fits the Jesus Following Index into its year, from deciding why to asking again.
            </p>
            <ol className="relative mt-10 space-y-6 border-l-2 border-rule pl-8 md:space-y-0 md:border-l-0 md:pl-0 md:grid md:grid-cols-3 md:gap-5">
              {rhythm.steps.map((s, i) => (
                <li key={s.title} className="relative rounded-2xl border border-rule bg-plate p-6 shadow-sm">
                  <span className="tabular absolute -left-[3.05rem] top-6 flex h-9 w-9 items-center justify-center rounded-full bg-gradient-to-br from-emerald to-violet text-[14px] font-semibold text-plate md:static md:mb-4">
                    {i + 1}
                  </span>
                  <p className="text-[12px] font-semibold uppercase tracking-[0.12em] text-emerald-deeper">{s.when}</p>
                  <h3 className="mt-1 text-[19px] font-bold leading-snug text-ink">{s.title}</h3>
                  <p className="mt-2 text-[15px] leading-relaxed text-ink-2">{s.body}</p>
                </li>
              ))}
            </ol>
            <p className="mt-8 max-w-measure text-[15px] leading-relaxed text-ink-2">
              Consent, the parent letter and a script for survey night:{" "}
              <Link href="/resources/consent" className="font-semibold text-ink underline decoration-rule-2 underline-offset-2 hover:decoration-ink">
                the consent guide
              </Link>
              .
            </p>
          </section>
        </div>
      </main>

      <Footer />
    </>
  );
}
