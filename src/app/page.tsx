import Link from "next/link";
import { Footer, GOAL_LINE, GradientRule, LOGO_TAGLINE, Masthead, RisingRule } from "@/components/site/Chrome";
import { J12Grid } from "@/components/index/Figures";
import { AUDIENCES, AudienceCard, Photo, demoHref } from "@/components/site/Audiences";
import { AGE_RANGE, WELCOME_MINUTES } from "@/lib/instrument";
import { CaveatMark, CountryCaveat } from "@/components/site/CountryCaveat";

/**
 * jfindx.org — the front page, as a website landing page (Dec 2026).
 *
 * Short, visual, to the point. One scroll:
 *
 *   A  Hero — the question, one line on what it does, and exactly two
 *      buttons: Join and Learn More. A photo beside it, with the results
 *      card (no figures) laid over its corner; the card links to the J12
 *      on /learn#j12 (the J12 left this page, Dec 2026).
 *   A2 Who turns up / what's underneath — two photos side by side.
 *   B  How it serves you — three pictures: share a link, they answer,
 *      you see what's underneath.
 *   D  Built for ministries — three photo tabs (organizations, churches,
 *      ministries), each opening its own demo, above four short promises.
 *      The tabs are shared with /see-a-demo (src/components/site/Audiences.tsx),
 *      so both pages show the same picture for the same kind.
 *   E  The goal line over an open Bible. No buttons.
 *   F  Footer.
 *
 * Photos: free Pexels images (jibarofoto, Phael), cropped and saved as small
 * WebP files in public/images/landing — no image service, so they stay fast
 * on a cheap phone. Below-the-fold photos load lazily.
 *
 * Join and Learn More appear ONCE on the page body (the masthead keeps its
 * own Join and Sign in). The longer steps list and the survey-in-a-phone now
 * live on /tour, and the pitch documents on /learn, so this page stays short.
 *
 * Still true from earlier rounds: no figures on the front page, real or
 * invented; answers anonymous to everyone, including the ministry; country
 * comparisons only once enough people there have taken part.
 */

const LOOP: { k: string; t: string; d: string; icon: React.ReactNode; link?: { href: string; label: string } }[] = [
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
    link: { href: "/survey", label: "See the full survey, here →" },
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

        {/* ── A2 · who turns up / what's underneath ───────────────── */}
        <section aria-label="Who turns up, and what's underneath" className="mx-auto max-w-6xl px-5 pt-14 sm:px-8">
          <div className="grid gap-4 md:h-[460px] md:grid-cols-[1.5fr_1fr]">
            <PhotoCard
              name="gathering"
              widths={[800, 1400]}
              ratio="aspect-[3/2]"
              sizes="(min-width: 768px) 60vw, 100vw"
              alt="A crowd gathered in an arena, hands raised, as a group prays on the stage"
              label="What we usually count"
              line="Who turns up."
            />
            <PhotoCard
              name="prayer"
              widths={[640, 1000]}
              ratio="aspect-[4/3]"
              sizes="(min-width: 768px) 40vw, 100vw"
              alt="A young woman with red hair praying, eyes closed, hands together"
              label="What the survey shows"
              line="What's underneath."
              accent
            />
          </div>
        </section>

        <div className="mx-auto max-w-5xl px-5">
          {/* ── B · how it serves you ──────────────────────────────── */}
          <section aria-labelledby="serves-heading" className="py-14">
            <p className="figcap">How it serves you</p>
            <h2 id="serves-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[34px]">
              One link is all it takes to see where your young people are.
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
                  {s.link && (
                    <Link href={s.link.href} className="mt-3 text-[14px] font-semibold text-emerald-deeper no-underline hover:underline">
                      {s.link.label}
                    </Link>
                  )}
                </li>
              ))}
            </ol>
          </section>

          {/* ── D · built for ministries: three tabs, then the promises ── */}
          <section aria-labelledby="promises-heading" className="pb-16 pt-4">
            <GradientRule className="mb-10" />
            <p className="figcap">What you get</p>
            <h2 id="promises-heading" className="mt-2 text-[28px] font-bold leading-tight tracking-tight sm:text-[34px]">
              Built for churches, organizations, and ministries
            </h2>
            <p className="mt-3 max-w-measure text-[16.5px] leading-relaxed text-ink-2">Pick yours to see a demo made for it.</p>
            <nav aria-label="See a demo for your kind of ministry" className="mt-7 grid gap-5 md:grid-cols-3">
              {AUDIENCES.map((a) => (
                <Link key={a.key} href={demoHref(a.key)} className="group block rounded-2xl no-underline focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-emerald">
                  <AudienceCard a={a} cta={`See the demo for ${a.label.toLowerCase()} →`} />
                </Link>
              ))}
            </nav>
            <ul className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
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

        {/* ── E · the goal, over an open Bible ───────────────────── */}
        <section aria-label="The goal" className="relative isolate overflow-hidden bg-ink">
          <Photo
            name="scripture"
            widths={[960, 1800]}
            sizes="100vw"
            alt=""
            className="absolute inset-0 -z-10 h-full w-full object-cover opacity-60"
          />
          <div className="absolute inset-0 -z-10 bg-gradient-to-r from-ink/90 via-ink/60 to-ink/20" />
          <div className="mx-auto max-w-6xl px-5 py-20 sm:px-8 md:py-28">
            <p className="figcap !text-paper/70">The goal</p>
            <p className="mt-3 max-w-[30rem] text-[28px] font-bold leading-tight tracking-tight text-paper sm:text-[36px]">{GOAL_LINE}</p>
          </div>
        </section>
      </main>

      <Footer />
    </>
  );
}

/**
 * The hero picture: a young person, photographed from below against open sky
 * (the brand's coral and blue are already in it), with the results card laid
 * over its corner. The card shows the J12 mark only — no numbers, real or
 * invented: it's a picture of what you get, not a result. It links to the
 * J12 on /learn.
 */
function HeroPicture() {
  return (
    <div className="relative mx-auto mb-10 w-full max-w-[440px] md:mb-0">
      <Photo
        name="hero-young-person"
        widths={[640, 1000]}
        sizes="(min-width: 768px) 440px, 90vw"
        alt="A young man photographed from below against a blue sky"
        eager
        className="ml-auto block aspect-[4/5] w-[86%] rounded-3xl object-cover shadow-lg"
      />
      <Link
        href="/learn#j12"
        aria-label="See the J12: what the Jesus Following Index measures"
        className="group absolute -bottom-10 left-0 block w-[52%] rounded-2xl border border-rule bg-plate p-4 no-underline shadow-xl transition hover:-translate-y-0.5 hover:shadow-2xl md:-left-10"
      >
        <div aria-hidden className="flex items-center gap-2">
          <span className="h-2 w-2 rounded-full bg-emerald" />
          <span className="h-1.5 w-16 rounded-full bg-rule" />
        </div>
        <p aria-hidden className="mt-3 text-[10.5px] font-semibold uppercase tracking-[0.12em] text-muted">Your results</p>
        <J12Grid className="mt-2 w-full [&_figcaption]:hidden" />
        <p aria-hidden className="mt-2.5 text-[12px] font-semibold text-emerald-deeper group-hover:underline">See the J12 →</p>
      </Link>
    </div>
  );
}

/** A photo with a short line laid over its foot. */
function PhotoCard({
  name,
  widths,
  ratio,
  sizes,
  alt,
  label,
  line,
  accent = false,
}: {
  name: string;
  widths: number[];
  /** A Tailwind aspect class for phones; on wider screens the row sets the height. */
  ratio: string;
  sizes: string;
  alt: string;
  label: string;
  line: string;
  accent?: boolean;
}) {
  return (
    <figure className={`relative overflow-hidden rounded-3xl bg-ink md:aspect-auto md:h-full ${ratio}`}>
      <Photo name={name} widths={widths} sizes={sizes} alt={alt} className="absolute inset-0 h-full w-full object-cover" />
      <figcaption className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-ink/85 via-ink/40 to-transparent p-6 pt-20">
        <span className={`block text-[12px] font-semibold uppercase tracking-[0.14em] ${accent ? "text-emerald" : "text-paper/75"}`}>{label}</span>
        <span className="mt-1 block text-[26px] font-bold leading-tight tracking-tight text-paper sm:text-[30px]">{line}</span>
      </figcaption>
    </figure>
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
