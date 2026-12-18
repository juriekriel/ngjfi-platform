import Link from "next/link";
import { Footer, Masthead } from "@/components/site/Chrome";
import AccessForm from "./AccessForm";

export const metadata = {
  title: "Early access · The Jesus Following Index",
  description:
    "For the people building it: the roadmap with dates, open decisions, the current survey version and the code. Each request is approved by a person.",
};

export default function AccessPage() {
  return (
    <>
      <Masthead edition="§ Early access · approved individually · season one not yet open" />
      <main className="mx-auto max-w-5xl px-5">
        <section className="grid gap-10 border-b border-ink py-10 md:grid-cols-[1.15fr_1fr] md:gap-14">
          <div>
            <p className="figcap">For those building it</p>
            <h1 className="mt-3 text-[36px] leading-[1.05] tracking-tight sm:text-[44px]">
              The build console.
            </h1>
            <p className="mt-5 max-w-measure text-[17px] leading-relaxed">
              What the public pages leave out: the roadmap with{" "}
              <b>dates</b> on it, the open decisions and who owns each one, the current survey
              version question by question with its change log, and the code, database changes and
              runbook.
            </p>

            <h2 className="mt-9 text-[21px] leading-tight">Why it is gated</h2>
            <p className="mt-2 max-w-measure text-[16px] leading-relaxed text-ink-2">
              It is not about secrecy. If a public date slips, thirty-plus partner organizations notice.
              Inside the build console, a slipped date is a normal part of the work. So the public
              pages only say <i>rounds are opening</i>, and the calendar is kept here.
            </p>
            <p className="mt-4 max-w-measure text-[16px] leading-relaxed text-ink-2">
              Also, until the research panel locks the survey,{" "}
              <b>much of what is in here changes every week</b>. We approve each person so everyone
              knows what stage things are at. Season one has to be signed off before anyone sees how
              the Jesus Following Index will run.
            </p>

            <div className="mt-9 border-t-2 border-ink pt-4">
              <p className="figcap">What you can see inside</p>
              <ul className="mt-3 divide-y divide-rule rounded-xl border border-rule bg-plate px-4 shadow-sm sm:px-5">
                {[
                  ["Now", "The current phase, work in progress, and who is doing what."],
                  ["Roadmap", "Phases with owners, dates and status."],
                  ["Open decisions", "The question, the options, who decides, by when."],
                  ["The survey", "The current version, every question, the change log, and how to suggest a change."],
                  ["Coverage", "Waitlist numbers, groups forming by country, and who is ready to invite."],
                  ["Building", "Code, automated checks, preview sites, database and the runbook."],
                ].map(([h, p]) => (
                  <li key={h} className="grid grid-cols-[7.5rem_1fr] items-baseline gap-3 py-3">
                    <span className="tabular text-[10px] uppercase tracking-[0.14em] text-muted">{h}</span>
                    <span className="text-[15px] leading-snug text-ink-2">{p}</span>
                  </li>
                ))}
              </ul>
            </div>

            <p className="margin-note mt-7 border-l-2 border-rule pl-3">
              If you are here to run the Jesus Following Index rather than build it, you want{" "}
              <Link href="/join" className="underline decoration-rule underline-offset-2">
                Join the Jesus Following Index
              </Link>{" "}
              instead.
            </p>
          </div>

          <div className="md:sticky md:top-24 md:self-start">
            <AccessForm />
          </div>
        </section>
      </main>
      <Footer />
    </>
  );
}
