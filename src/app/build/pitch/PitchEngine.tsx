"use client";

/**
 * /build/pitch — the pitch engine (administrators and the Collab).
 *
 * Describe one organisation, pick who will read it and the language; the
 * engine drafts a pitch tailored to that organisation, in that language
 * (src/lib/pitchEngine.ts, /api/admin/pitch). The draft is editable here and
 * is never sent from this screen: copy it, print it, or download it, and send
 * it yourself after reading it.
 *
 * Access is decided twice, both times by the database (my_context): here, to
 * decide what to render, and again in the route, which is what actually counts.
 */
import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { getSupabaseBrowser } from "@/lib/supabaseClient";
import { Band } from "@/components/console/Bands";
import { AUDIENCES, LIMITS, ORG_KINDS, pitchAsText, type OrgKind, type Pitch, type PitchAudience } from "@/lib/pitchEngine";
import world from "@/data/languages.world.json";

const LANGUAGES = (world as { languages: { code: string; name: string; native: string }[] }).languages;

export default function PitchEngine() {
  const sb = useMemo(() => getSupabaseBrowser(), []);
  const [role, setRole] = useState<string | null | undefined>(undefined);
  const [configured, setConfigured] = useState<boolean | null>(null);

  const [orgName, setOrgName] = useState("");
  const [kind, setKind] = useState<OrgKind>("church");
  const [country, setCountry] = useState("");
  const [audience, setAudience] = useState<PitchAudience>("senior_leader");
  const [language, setLanguage] = useState("English");
  const [context, setContext] = useState("");

  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [pitch, setPitch] = useState<Pitch | null>(null);
  const [check, setCheck] = useState<string[]>([]);
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    if (!sb) return setRole(null);
    sb.rpc("my_context").then(({ data }) => setRole((data as { role?: string } | null)?.role ?? null));
    fetch("/api/admin/pitch").then((r) => r.json()).then((d) => setConfigured(Boolean(d.configured))).catch(() => setConfigured(null));
  }, [sb]);

  async function generate(e: React.FormEvent) {
    e.preventDefault();
    if (!sb) return;
    setBusy(true);
    setErr(null);
    setCopied(false);
    const { data: s } = await sb.auth.getSession();
    try {
      const res = await fetch("/api/admin/pitch", {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${s.session?.access_token ?? ""}` },
        body: JSON.stringify({ orgName, kind, country, audience, language, context }),
      });
      const d = await res.json();
      if (!res.ok) throw new Error(d.error ?? "Something went wrong.");
      setPitch(d.pitch as Pitch);
      setCheck((d.check as string[]) ?? []);
    } catch (x) {
      setErr((x as Error).message);
    } finally {
      setBusy(false);
    }
  }

  function edit(i: number, field: "heading" | "body", v: string) {
    if (!pitch) return;
    setPitch({ ...pitch, sections: pitch.sections.map((s, k) => (k === i ? { ...s, [field]: v } : s)) });
  }

  function download() {
    if (!pitch) return;
    const blob = new Blob([pitchAsText(pitch)], { type: "text/plain;charset=utf-8" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = `Jesus Following Index pitch - ${orgName.replace(/[^\p{L}\p{N} _.-]/gu, "").trim() || "organization"} - ${language}.txt`;
    a.click();
    URL.revokeObjectURL(a.href);
  }

  if (role === undefined) return <Shell><p className="text-[14px] text-muted">Checking access…</p></Shell>;
  if (role !== "admin" && role !== "collab")
    return (
      <Shell>
        <p className="max-w-measure text-[15.5px] leading-relaxed text-ink-2">
          The pitch engine is for administrators and the Collab. <Link href="/build">Back to the console</Link>.
        </p>
      </Shell>
    );

  return (
    <Shell>
      {configured === false && (
        <p role="status" className="rounded-xl border border-vermillion/40 bg-plate px-4 py-3 text-[14px] text-ink">
          Not set up yet: add <code>ANTHROPIC_API_KEY</code> in Netlify&apos;s environment variables, then redeploy.
        </p>
      )}

      <Band title="The organization" gloss="Tell the engine who this is for. Only what you type here and the platform's own facts are sent to the AI model. Nothing about any respondent is sent." figure="drafts only · sends nothing">
        <form onSubmit={generate} className="grid gap-4 md:grid-cols-2">
          <Field label="Organization or church name">
            <input required maxLength={LIMITS.orgName} value={orgName} onChange={(e) => setOrgName(e.target.value)} className={INPUT} />
          </Field>
          <Field label="Country">
            <input maxLength={LIMITS.country} value={country} onChange={(e) => setCountry(e.target.value)} className={INPUT} placeholder="e.g. Argentina" />
          </Field>
          <Field label="Kind of organization">
            <select value={kind} onChange={(e) => setKind(e.target.value as OrgKind)} className={INPUT}>
              {ORG_KINDS.map((k) => <option key={k.key} value={k.key}>{k.label}</option>)}
            </select>
          </Field>
          <Field label="Who will read it">
            <select value={audience} onChange={(e) => setAudience(e.target.value as PitchAudience)} className={INPUT}>
              {AUDIENCES.map((a) => <option key={a.key} value={a.key}>{a.label}</option>)}
            </select>
          </Field>
          <Field label="Language">
            <select value={language} onChange={(e) => setLanguage(e.target.value)} className={INPUT}>
              {LANGUAGES.map((l) => <option key={l.code} value={l.name}>{l.name}{l.native !== l.name ? ` · ${l.native}` : ""}</option>)}
            </select>
          </Field>
          <div className="md:col-span-2">
            <Field label={`What should the pitch know? (${context.length}/${LIMITS.context})`}>
              <textarea
                rows={5}
                maxLength={LIMITS.context}
                value={context}
                onChange={(e) => setContext(e.target.value)}
                className={INPUT}
                placeholder="Who they reach, what they run (camps, youth nights, small groups), what they care about, what question their leaders keep asking."
              />
            </Field>
          </div>
          <div className="flex items-center gap-3 md:col-span-2">
            <button type="submit" disabled={busy || configured === false} className="rounded-lg bg-emerald px-5 py-3 text-[14px] font-semibold text-plate hover:bg-emerald-deep disabled:opacity-50">
              {busy ? "Writing…" : pitch ? "Write it again" : "Write the pitch"}
            </button>
            {err && <p role="alert" className="text-[14px] text-vermillion">{err}</p>}
          </div>
        </form>
      </Band>

      {pitch && (
        <Band title="The draft" gloss="Read every line before you send it. Edit anything here; copy, download or print when it's right." figure={language}>
          {check.length > 0 && (
            <p role="note" className="mb-4 rounded-xl border border-vermillion/40 bg-plate px-4 py-3 text-[14px] text-ink">
              <b>Check these numbers:</b> {check.join(", ")}. They aren&apos;t among the platform&apos;s facts. Remove them unless you know they&apos;re true.
            </p>
          )}
          <article className="space-y-4 rounded-2xl border border-rule bg-plate p-6 shadow-sm print:border-0 print:shadow-none">
            <input value={pitch.title} onChange={(e) => setPitch({ ...pitch, title: e.target.value })} className="w-full bg-transparent text-[26px] font-bold tracking-tight text-ink outline-none" aria-label="Title" />
            <input value={pitch.subtitle} onChange={(e) => setPitch({ ...pitch, subtitle: e.target.value })} className="w-full bg-transparent text-[16px] text-ink-2 outline-none" aria-label="Subtitle" />
            {pitch.sections.map((s, i) => (
              <div key={i} className="border-t border-rule pt-4">
                <input value={s.heading} onChange={(e) => edit(i, "heading", e.target.value)} className="w-full bg-transparent text-[17px] font-semibold text-ink outline-none" aria-label={`Section ${i + 1} heading`} />
                <textarea value={s.body} onChange={(e) => edit(i, "body", e.target.value)} rows={Math.max(2, Math.ceil(s.body.length / 90))} className="mt-1 w-full resize-y bg-transparent text-[15px] leading-relaxed text-ink-2 outline-none" aria-label={`Section ${i + 1} text`} />
              </div>
            ))}
            <textarea value={pitch.nextStep} onChange={(e) => setPitch({ ...pitch, nextStep: e.target.value })} rows={2} className="w-full border-t border-rule bg-transparent pt-4 text-[15px] font-semibold text-ink outline-none" aria-label="Next step" />
          </article>
          <div className="mt-4 flex flex-wrap gap-3">
            <button
              type="button"
              onClick={async () => {
                await navigator.clipboard.writeText(pitchAsText(pitch));
                setCopied(true);
              }}
              className="rounded-lg border border-ink px-4 py-2.5 text-[14px] font-semibold text-ink hover:bg-ink hover:text-paper"
            >
              {copied ? "Copied" : "Copy text"}
            </button>
            <button type="button" onClick={download} className="rounded-lg border border-rule-2 px-4 py-2.5 text-[14px] font-semibold text-ink hover:border-ink">
              Download (.txt)
            </button>
            <button type="button" onClick={() => window.print()} className="rounded-lg border border-rule-2 px-4 py-2.5 text-[14px] font-semibold text-ink hover:border-ink">
              Print or save as PDF
            </button>
          </div>
        </Band>
      )}
    </Shell>
  );
}

const INPUT = "w-full rounded-lg border border-rule-2 bg-plate px-3 py-2.5 text-[15px] normal-case tracking-normal text-ink";

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <label className="flex flex-col gap-1.5 text-[12px] font-semibold uppercase tracking-wider text-ink-2">
      {label}
      {children}
    </label>
  );
}

function Shell({ children }: { children: React.ReactNode }) {
  return (
    <main className="mx-auto max-w-4xl space-y-8 px-5 py-8 sm:px-8">
      <div className="print:hidden">
        <Link href="/build" className="font-mono text-[11px] uppercase tracking-wider text-ink-2 no-underline hover:text-ink">← The console</Link>
        <h1 className="mt-2 text-[30px] font-bold tracking-tight">Pitch engine</h1>
        <p className="mt-1 max-w-measure text-[15px] leading-relaxed text-ink-2">
          A pitch written for one organization, in its own language, drafted from the platform&apos;s facts and what you tell it about them.
          It drafts; you read, edit and send.
        </p>
      </div>
      {children}
    </main>
  );
}
