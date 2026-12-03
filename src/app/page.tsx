import Link from "next/link";
import { Footer, GradientRule, LOGO_TAGLINE, Masthead, RisingRule } from "@/components/site/Chrome";
import PitchDocs from "@/components/site/PitchDocs";
import SeeADemoCard from "@/components/site/SeeADemoCard";
import HeroBenefits from "@/components/site/HeroBenefits";
import J12Journey from "@/components/index/J12Journey";
import { LazySurveyDemo } from "@/components/site/HomeLazy";
import { AGE_RANGE, WELCOME_MINUTES } from "@/lib/instrument";
import { CaveatMark, CountryCaveat } from "@/components/site/CountryCaveat";

/**
 * jfindx.org — the front page. One scroll, top to bottom (Oct 2026):
 *
 *   A  Hero — what it is, that it's free and available now (said in the
 *      text, not as a benefit tile), the benefits,
 *      and two doors: set up your survey, or try the survey yourself.
 *   B  The J12 journey — the model as an interactive picture.
 *   C  Try it yourself — the real survey in a phone, beside five steps.
 *   D  Pitch documents — the PDFs to take to leaders.
 *   E  Footer — built by the Collab · Our story · Privacy · Terms · Consent.
 *
 * Round 4 (Oct 2026): the Jesus Following Index name and mark throughout; the J12
 * drawn as the real mark with details on hover; "Safe for under-18s" off the
 * benefits (consent lives in the footer and /resources/consent).
 * Round 4b: everything demo — the three sample ministries and the global
 * view — lives on /see-a-demo ("See a Demo" in the nav). The front page shows
 * no figures at all, real or invented; the hero card is only a door.
 *
 * Built on Miguel's edit list (headline + steps, benefits first, fewer words
 * and more pictures, preview the questions) with Ulrich's direction. Copy
 * follows the watch-outs: results BELONG to your ministry, answers are
 * anonymous to everyone (including you), comparisons appear as your area
 * grows — never a promise of a benchmark that doesn't exist yet.
 */
// Round 5: shown as headings only (HeroBenefits), each line appearing on hover/tap.
const BENEFITS: { t: string; d: string }[] = [
  { t: "Anonymous", d: "No one, including you, sees an individual's answers." },
  { t: "Your brand", d: "Your logo, your color, your words." },
  { t: "Live results", d: "Your dashboard updates with every response, and the data belongs to your ministry." },
  { t: "Compare your results", d: "Once enough people in your country take part, see your results beside theirs. Never a verdict on the country." },
  { t: "See Jesus-following in the next generation", d: "Both locally and globally." },
];

const STEPS: { t: string; d: string }[] = [
  { t: "Join", d: "It takes just two minutes." },
  { t: "Make it yours", d: "Add your own logo and color, and create your first survey link." },
  { t: "Share it with your young people", d: "Use the link or QR code to share it with your youth group, camp, or even in a group chat." },
  { t: "See your results", d: "Your dashboard fills in as answers arrive, showing group results only, never one person's answers." },
  { t: "Compare and plan", d: "Once enough people in your country have taken part, see your results beside theirs." },
];

export default function Home() {
  return (
    <>
      <Masthead />

      <main className="mx-auto max-w-5xl px-5">
        {/* ── A · hero ─────────────────────────────────────────────── */}
        <section className="grid gap-10 pt-12 md:grid-cols-[1.45fr_1fr] md:gap-14">
          {/* Round 7: the left column is a flex column, and the benefits fill
              what's left of it, so it ends level with the See a Demo card. */}
          <div className="flex flex-col">
            <h1 className="wordmark text-[42px] leading-[0.98] tracking-tight sm:text-[56px]">
              The <span className="italic">Jesus</span> Following Index
            </h1>
            <RisingRule className="mt-3 h-6 w-full max-w-[460px]" />
            <p className="mt-1 text-[15px] text-ink-2">{LOGO_TAGLINE}</p>

            <p className="mt-8 text-[24px] font-semibold leading-snug text-ink">
              Do you know where your young people are with Jesus?
            </p>
            <p className="mt-3 max-w-measure text-[18px] leading-relaxed text-ink-2">
              Most of us count who turns up. The Jesus Following Index shows what&apos;s underneath: who believes, who&apos;s growing,
              and who&apos;s helping someone else follow Jesus. Your young people{AGE_RANGE ? <> (aged {AGE_RANGE})</> : null} answer
              anonymously, on any phone, in about {WELCOME_MINUTES} minutes. You set it up, share a link, and see the results.
              Free to join and free to run, permanently.
            </p>

            <div className="mt-7 flex flex-wrap gap-3">
              <Link
                href="/join"
                className="rounded-lg border-2 border-emerald bg-emerald px-5 py-3 text-[14px] font-semibold text-plate no-underline hover:bg-emerald-deep"
              >
                Join the Jesus Following Index →
              </Link>
              <a
                href="#try"
                className="rounded-lg border border-ink px-5 py-3 text-[14px] font-semibold text-ink no-underline hover:bg-ink hover:text-paper"
              >
                Try the survey yourself ↓
              </a>
            </div>

            <HeroBenefits items={BENEFITS} className="mt-10 flex-1" />
          </div>

          <aside className="flex">
            <SeeADemoCard className="mx-auto w-full max-w-[340px]" />
          </aside>

        </section>

        {/* ── B · the J12 journey ─────────────────────────────────── */}
        <J12Journey />

        {/* ── C · try it yourself ─────────────────────────────────── */}
        <section id="try" aria-labelledby="try-heading" className="scroll-mt-6 py-12">
          <GradientRule className="mb-10" />
          <p className="figcap">How it works</p>
          <h2 id="try-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[32px]">Five steps for you. One survey for them.</h2>
          <p className="mt-3 max-w-measure text-[16.5px] leading-relaxed text-ink-2">
            The steps are what you do. The phone is the real survey your young people answer: try it yourself, nothing you tap is saved.
          </p>
          <div className="mt-8 grid items-center gap-10 md:grid-cols-[1fr_400px] md:gap-14">
            <div>
              <ol className="flex flex-col gap-5">
                {STEPS.map((s, i) => (
                  <li key={s.t} className="flex gap-4">
                    <span className="tabular flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-ink text-[15px] font-semibold text-paper">
                      {i + 1}
                    </span>
                    <span>
                      <span className="block text-[17px] font-bold text-ink">
                        {s.t}
                        {s.t === "Compare and plan" && <CaveatMark />}
                      </span>
                      <span className="block text-[15px] leading-relaxed text-ink-2">{s.d}</span>
                    </span>
                  </li>
                ))}
              </ol>
              <CountryCaveat className="mt-6" />
              <div className="mt-8 flex flex-wrap gap-3">
                <Link
                  href="/join"
                  className="rounded-lg border-2 border-emerald bg-emerald px-5 py-3 text-[14px] font-semibold text-plate no-underline hover:bg-emerald-deep"
                >
                  Join the Jesus Following Index →
                </Link>
                <Link href="/tour" className="rounded-lg border border-ink px-5 py-3 text-[14px] font-semibold text-ink no-underline hover:bg-ink hover:text-paper">
                  How does it work? →
                </Link>
              </div>
            </div>
            <div className="flex flex-col items-center">
              <p className="figcap mb-3">What your young people see</p>
              <LazySurveyDemo large />
            </div>
          </div>
        </section>

        {/* ── D · pitch documents ─────────────────────────────────── */}
        <PitchDocs />
      </main>

      <Footer />
    </>
  );
}
