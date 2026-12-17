import Link from "next/link";
import { Footer, GradientRule, LOGO_TAGLINE, Masthead, RisingRule } from "@/components/site/Chrome";
import { J12Grid } from "@/components/index/Figures";
import J12Journey from "@/components/index/J12Journey";
import { AGE_RANGE, WELCOME_MINUTES } from "@/lib/instrument";
import { CaveatMark, CountryCaveat } from "@/components/site/CountryCaveat";

/**
 * jfindx.org — the front page, as a website landing page (Dec 2026).
 *
 * Short, visual, to the point. One scroll:
 *
 *   A  Hero — the question, one line on what it does, and exactly two
 *      buttons: Join and Learn More. A picture of the whole loop beside it
 *      (their phone → your results), drawn with no figures at all.
 *   B  How it serves you — three pictures: share a link, they answer,
 *      you see what's underneath.
 *   C  The J12 — the model as an interactive picture.
 *   D  What you get — four short promises.
 *   E  Footer.
 *
 * Join and Learn More appear ONCE on the page body (the masthead keeps its
 * own Join and Sign in). The longer steps list and the survey-in-a-phone now
 * live on /tour, and the pitch documents on /learn, so this page stays short.
 *
 * Still true from earlier rounds: no figures on the front page, real or
 * invented; answers anonymous to everyone, including the ministry; country
 * comparisons only once enough people there have taken part.
 */

const LOOP: { k: string; t: string; d: string; icon: React.ReactNode }[] = [
  {
    k: "01",
    t: "Share one link",
    d: "Set it up under your name in a couple of minutes. Share the link or QR code at youth group, camp, or in a group chat.",
    icon: <IconLink />,
  },
  {
    k: "02",
    t: "They answer, anonymously",
    d: `About ${WELCOME_MINUTES} minutes on any phone. No names, no emails, no one sees an individual's answers.`,
    icon: <IconPhone />,
  },
  {
    k: "03",
    t: "You see what's underneath",
    d: "Your dashboard fills in as answers arrive: who believes, who's growing, and who's helping someone else follow Jesus.",
    icon: <IconChart />,
  },
];

const PROMISES: { t: string; d: string; caveat?: boolean }[] = [
  { t: "Anonymous", d: "Group results only. Never one person's answers." },
  { t: "Your brand", d: "Your logo, your color, your words." },
  { t: "Your data", d: "Results belong to your ministry." },
  { t: "Compare", d: "See your results beside your country's as more people take part.", caveat: true },
];

export default function Home() {
  return (
    <>
      <Masthead />

      <main>
        {/* ── A · hero ─────────────────────────────────────────────── */}
        <section className="relative overflow-hidden border-b border-rule bg-paper-deep/60">
          <div className="mx-auto grid max-w-6xl items-center gap-12 px-5 py-14 sm:px-8 md:grid-cols-[1.15fr_1fr] md:py-20">
            <div>
              <p className="figcap">The Jesus Following Index · {LOGO_TAGLINE}</p>
              <h1 className="mt-4 text-[40px] font-bold leading-[1.04] tracking-tight text-ink sm:text-[56px]">
                Do you know where your young people are with Jesus?
              </h1>
              <RisingRule className="mt-5 h-6 w-full max-w-[420px]" />
              <p className="mt-5 max-w-[34rem] text-[19px] leading-relaxed text-ink-2">
                Most of us count who turns up. The Jesus Following Index shows what&apos;s underneath, in one short, anonymous survey
                your young people{AGE_RANGE ? <> (aged {AGE_RANGE})</> : null} answer on their phones. Free to join and free to run,
                permanently.
              </p>

              <div className="mt-8 flex flex-wrap gap-3">
                <Link
                  href="/join"
                  className="rounded-lg border-2 border-emerald bg-emerald px-6 py-3.5 text-[15px] font-semibold text-plate no-underline hover:bg-emerald-deep"
                >
                  Join the Jesus Following Index →
                </Link>
                <Link
                  href="/learn"
                  className="rounded-lg border-2 border-ink bg-plate px-6 py-3.5 text-[15px] font-semibold text-ink no-underline hover:bg-ink hover:text-paper"
                >
                  Learn More
                </Link>
              </div>
            </div>

            <HeroPicture />
          </div>
        </section>

        <div className="mx-auto max-w-5xl px-5">
          {/* ── B · how it serves you ──────────────────────────────── */}
          <section aria-labelledby="serves-heading" className="py-14">
            <p className="figcap">How it serves you</p>
            <h2 id="serves-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[34px]">
              One link out. A clear picture back.
            </h2>
            <ol className="mt-9 grid gap-5 md:grid-cols-3">
              {LOOP.map((s) => (
                <li key={s.k} className="flex flex-col rounded-2xl border border-rule bg-plate p-6 shadow-sm">
                  <div className="flex items-center justify-between">
                    <span className="flex h-14 w-14 items-center justify-center rounded-2xl bg-gradient-to-br from-emerald to-violet text-plate">
                      {s.icon}
                    </span>
                    <span className="tabular text-[13px] tracking-[0.14em] text-muted">{s.k}</span>
                  </div>
                  <h3 className="mt-5 text-[20px] font-bold leading-snug text-ink">{s.t}</h3>
                  <p className="mt-2 text-[15px] leading-relaxed text-ink-2">{s.d}</p>
                </li>
              ))}
            </ol>
          </section>

          {/* ── C · the J12 ────────────────────────────────────────── */}
          <J12Journey />

          {/* ── D · what you get ───────────────────────────────────── */}
          <section aria-labelledby="promises-heading" className="pb-16 pt-4">
            <GradientRule className="mb-10" />
            <p className="figcap">What you get</p>
            <h2 id="promises-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[34px]">
              Built for ministries. Anonymous for young people.
            </h2>
            <ul className="mt-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
              {PROMISES.map((p) => (
                <li key={p.t} className="rounded-2xl border border-rule bg-plate p-5">
                  <span aria-hidden className="block h-1 w-10 rounded-full bg-gradient-to-r from-emerald to-violet" />
                  <p className="mt-4 text-[18px] font-bold text-ink">
                    {p.t}
                    {p.caveat && <CaveatMark />}
                  </p>
                  <p className="mt-1.5 text-[14.5px] leading-relaxed text-ink-2">{p.d}</p>
                </li>
              ))}
            </ul>
            <CountryCaveat className="mt-6" />
          </section>
        </div>
      </main>

      <Footer />
    </>
  );
}

/**
 * The hero picture: the whole loop at a glance — a phone with a question on
 * it, flowing into a dashboard that shows the J12. Deliberately no numbers,
 * real or invented: it's a picture of what happens, not a result.
 */
function HeroPicture() {
  return (
    <div aria-hidden className="relative mx-auto mb-8 w-full max-w-[460px] md:mb-0">
      {/* dashboard card */}
      <div className="ml-auto w-[82%] rounded-2xl border border-rule bg-plate p-5 shadow-lg">
        <div className="flex items-center gap-2">
          <span className="h-2.5 w-2.5 rounded-full bg-emerald" />
          <span className="h-2 w-24 rounded-full bg-rule" />
          <span className="ml-auto h-2 w-10 rounded-full bg-rule" />
        </div>
        <p className="mt-4 text-[12px] font-semibold uppercase tracking-[0.12em] text-muted">Your results</p>
        <J12Grid className="mt-3 w-full [&_figcaption]:hidden" />
        <div className="mt-4 grid grid-cols-3 gap-2">
          <span className="h-1.5 rounded-full bg-rule" />
          <span className="h-1.5 rounded-full bg-rule" />
          <span className="h-1.5 rounded-full bg-rule" />
        </div>
      </div>

      {/* phone */}
      <div className="absolute -bottom-8 left-0 w-[40%] max-w-[170px] rounded-[1.6rem] border-[5px] border-ink bg-plate p-3 shadow-xl">
        <span className="mx-auto block h-1 w-8 rounded-full bg-rule" />
        <span className="mt-3 block h-1 w-full rounded-full bg-paper-deep">
          <span className="block h-1 w-1/2 rounded-full bg-emerald" />
        </span>
        <span className="mt-3 block h-2 w-[90%] rounded-full bg-ink/80" />
        <span className="mt-1.5 block h-2 w-[60%] rounded-full bg-ink/80" />
        <div className="mt-2.5 grid gap-1.5">
          {[0, 1, 2, 3].map((i) => (
            <span
              key={i}
              className={`block h-4 rounded-md border ${i === 2 ? "border-emerald bg-emerald/15" : "border-rule bg-plate"}`}
            />
          ))}
        </div>
      </div>

      {/* the flow between them */}
      <svg viewBox="0 0 100 60" className="absolute bottom-[18%] left-[30%] w-[22%]" fill="none">
        <path d="M 4 50 C 30 50, 50 20, 92 10" stroke="rgb(var(--c-emerald))" strokeWidth="3" strokeDasharray="6 6" strokeLinecap="round" />
        <path d="M 82 4 L 94 9 L 86 19" stroke="rgb(var(--c-emerald))" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />
      </svg>
    </div>
  );
}

function IconLink() {
  return (
    <svg viewBox="0 0 24 24" className="h-7 w-7" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d="M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7" />
      <path d="M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7" />
    </svg>
  );
}

function IconPhone() {
  return (
    <svg viewBox="0 0 24 24" className="h-7 w-7" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <rect x="6" y="2" width="12" height="20" rx="2.5" />
      <path d="M9.5 9.5l1.8 1.8 3.5-3.6" />
      <path d="M11 18h2" />
    </svg>
  );
}

function IconChart() {
  return (
    <svg viewBox="0 0 24 24" className="h-7 w-7" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d="M3 3v18h18" />
      <path d="M7 15l4-4 3 3 6-7" />
    </svg>
  );
}
