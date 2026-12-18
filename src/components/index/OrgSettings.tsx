"use client";

/**
 * Edit your dashboard (was "Survey settings") — the organisation's own back end, inside its dashboard
 * (same frame, same header, tiles all the way through). Replaces the separate
 * /build console for everything an organisation needs to run its survey.
 *
 *   Your dashboard   which views and tools show     org_set_dashboard_panels() (0054)
 *   Name & look      name, colour, logo (upload)   org_update_settings() + Storage (0037)
 *   Messages         welcome and closing           org_update_settings()
 *   Survey version   J12 / Full survey (instrument item_sets)  org_set_duration() (0044)
 *   Link & QR        the survey link, QR download, print cards
 *   Languages        what it runs in; request a translation (→ the Collab)
 *   Status           collecting or waiting for approval
 *   Consent          the edge-consent confirmation (0042) — links refuse answers until it exists
 *
 * Writes need an organisation admin (checked in the database, migration
 * 0036); a coordinator (migration 0043) sees everything read-only.
 */
import { useCallback, useEffect, useMemo, useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import QRCode from "qrcode";
import { TOTAL_COUNT, instrument, knownItemSet } from "@/lib/instrument";
import SurveyVersionPicker from "@/components/index/SurveyVersionPicker";
import { REGISTRY } from "@/lib/i18n";
import ConsentAttestation from "@/components/console/ConsentAttestation";
import { PANELS, VIEW_KEYS, panelsPatch, resolvePanels, type PanelKey, type Panels } from "@/lib/dashboardPanels";
import { isMissingFunction } from "@/lib/breakdown";
import { LOGO_BUCKET, LOGO_MAX_BYTES, fitWithin, logoPath, logoProblem, ourLogoPath } from "@/lib/logoUpload";

type Settings = {
  /** Organisation id — its logo folder in storage (migration 0037). */
  id?: string;
  name: string; short_name: string; logo_url: string | null; brand_color: string | null;
  welcome_message: string | null; closing_message: string | null; country: string | null;
  status: string; can_edit: boolean; item_set: string | null; locales: string[];
};


export default function OrgSettings({ sb, orgSlug, onSaved }: { sb: SupabaseClient; orgSlug: string; onSaved?: () => void }) {
  const [s, setS] = useState<Settings | null>(null);
  const [err, setErr] = useState<string | null>(null);
  const [origin, setOrigin] = useState("https://jfindx.org");
  useEffect(() => setOrigin(window.location.origin), []);

  const load = useCallback(async () => {
    const { data, error } = await sb.rpc("org_settings", { p_org_slug: orgSlug });
    if (error) setErr(/org_settings/.test(error.message) ? "Survey settings need migration 0036, which isn't applied to this database yet." : error.message);
    else setS(data as Settings);
  }, [sb, orgSlug]);
  useEffect(() => {
    load();
  }, [load]);

  if (err) return <p className="rounded-2xl border border-rule bg-plate p-5 text-[14px] text-vermillion">{err}</p>;
  if (!s) return <p className="rounded-2xl border border-rule bg-plate p-5 text-[14px] text-ink-2">Loading your settings…</p>;

  const ro = !s.can_edit;
  return (
    <div className="flex flex-col gap-3">
      {ro && (
        <p className="rounded-xl border border-rule bg-plate px-4 py-3 text-[13.5px] text-ink-2">
          You can see these settings; an organization admin on your team can change them.
        </p>
      )}
      <DashboardTile sb={sb} orgSlug={orgSlug} onSaved={() => onSaved?.()} />
      <div className="grid gap-3 lg:grid-cols-3">
        <LookTile sb={sb} orgSlug={orgSlug} s={s} ro={ro} onSaved={() => { load(); onSaved?.(); }} />
        <MessagesTile sb={sb} orgSlug={orgSlug} s={s} ro={ro} />
        <VersionTile sb={sb} orgSlug={orgSlug} s={s} ro={ro} onSaved={() => { load(); onSaved?.(); }} />
        <LinksTile orgSlug={orgSlug} origin={origin} name={s.name} />
        <LanguagesTile sb={sb} orgSlug={orgSlug} s={s} />
        <StatusTile s={s} />
        <Tile kicker="Before your first real response" title="Consent" tone="consent">
          <ConsentAttestation sb={sb} orgSlug={orgSlug} onChange={() => onSaved?.()} />
        </Tile>
      </div>
    </div>
  );
}

function Tile({ kicker, title, tone, children }: { kicker: string; title: string; tone?: "consent"; children: React.ReactNode }) {
  // Consent is the one tile that must be noticed: a light coral wash, never an alarm.
  const box = tone === "consent" ? "border-emerald/50 bg-emerald/10" : "border-rule bg-plate";
  return (
    <section className={`flex flex-col gap-3 rounded-2xl border p-5 shadow-sm ${box}`}>
      <div>
        <p className={`font-mono text-[11px] uppercase tracking-[0.06em] ${tone === "consent" ? "text-emerald-deeper" : "text-ink-2"}`}>{kicker}</p>
        <h2 className="mt-0.5 text-[18px] font-bold tracking-tight">{title}</h2>
      </div>
      {children}
    </section>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <label className="flex flex-col gap-1">
      <span className="font-mono text-[10.5px] uppercase tracking-wider text-ink-2">{label}</span>
      {children}
    </label>
  );
}

const input = "rounded-lg border border-rule-2 bg-plate px-3 py-2 text-[14px] text-ink disabled:bg-paper-deep disabled:text-ink-2";
const saveBtn = "self-start rounded-lg bg-gradient-to-r from-violet via-violet-deep to-violet-deeper px-4 py-2.5 text-[14px] font-semibold text-plate disabled:opacity-50";

function useSaver(sb: SupabaseClient, orgSlug: string) {
  const [state, setState] = useState<{ busy: boolean; msg: string | null; err: string | null }>({ busy: false, msg: null, err: null });
  const save = async (patch: Record<string, unknown>, done?: () => void) => {
    setState({ busy: true, msg: null, err: null });
    const { error } = await sb.rpc("org_update_settings", { p_org_slug: orgSlug, p_patch: patch });
    setState({ busy: false, msg: error ? null : "Saved.", err: error?.message ?? null });
    if (!error) done?.();
  };
  return { ...state, save };
}

function Feedback({ msg, err }: { msg: string | null; err: string | null }) {
  if (!msg && !err) return null;
  return <p className={`text-[13px] ${err ? "text-vermillion" : "text-ink-2"}`}>{err ?? msg}</p>;
}

/** Shrink an image to at most 512 px (keeping transparency) so a logo stays light on a cheap phone. */
async function shrink(file: File): Promise<Blob> {
  const bmp = await createImageBitmap(file);
  const { w, h } = fitWithin(bmp.width, bmp.height);
  if (w === bmp.width && h === bmp.height && file.size <= LOGO_MAX_BYTES) return file;
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  canvas.getContext("2d")?.drawImage(bmp, 0, 0, w, h);
  const type = file.type === "image/jpeg" ? "image/jpeg" : "image/png";
  return new Promise((resolve, reject) => canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("Couldn't read that image"))), type, 0.9));
}

function LookTile({ sb, orgSlug, s, ro, onSaved }: { sb: SupabaseClient; orgSlug: string; s: Settings; ro: boolean; onSaved: () => void }) {
  const [name, setName] = useState(s.name);
  const [color, setColor] = useState(s.brand_color && /^#[0-9a-fA-F]{6}$/.test(s.brand_color) ? s.brand_color : "#FF7A47");
  const [logo, setLogo] = useState(s.logo_url ?? "");
  const sv = useSaver(sb, orgSlug);
  const [up, setUp] = useState<{ busy: boolean; err: string | null }>({ busy: false, err: null });

  // Upload → save the new address → remove the old upload (never an external
  // logo the organisation pasted in). Storage policies (0037) allow this only
  // for the organisation's own admins, in its own folder.
  async function upload(file: File) {
    const problem = logoProblem(file);
    if (problem) return setUp({ busy: false, err: problem });
    if (!s.id) return setUp({ busy: false, err: "Logo upload needs migration 0037, which isn't applied to this database yet." });
    setUp({ busy: true, err: null });
    try {
      const blob = await shrink(file);
      if (blob.size > LOGO_MAX_BYTES) throw new Error("Even after shrinking, that image is over 1 MB. Try a simpler one.");
      const type = blob.type || file.type;
      const path = logoPath(s.id, Date.now(), type);
      const { error } = await sb.storage.from(LOGO_BUCKET).upload(path, blob, { contentType: type, upsert: false, cacheControl: "31536000" });
      if (error) throw new Error(/bucket|not found/i.test(error.message) ? "Logo upload needs migration 0037, which isn't applied to this database yet." : error.message);
      const url = sb.storage.from(LOGO_BUCKET).getPublicUrl(path).data.publicUrl;
      const old = ourLogoPath(s.logo_url, s.id);
      const { error: saveErr } = await sb.rpc("org_update_settings", { p_org_slug: orgSlug, p_patch: { logo_url: url } });
      if (saveErr) throw new Error(saveErr.message);
      setLogo(url);
      if (old && old !== path) void sb.storage.from(LOGO_BUCKET).remove([old]);
      setUp({ busy: false, err: null });
      onSaved();
    } catch (e) {
      setUp({ busy: false, err: e instanceof Error ? e.message : "Upload failed" });
    }
  }

  async function removeLogo() {
    setUp({ busy: true, err: null });
    const old = s.id ? ourLogoPath(s.logo_url, s.id) : null;
    const { error } = await sb.rpc("org_update_settings", { p_org_slug: orgSlug, p_patch: { logo_url: "" } });
    if (error) return setUp({ busy: false, err: error.message });
    if (old) void sb.storage.from(LOGO_BUCKET).remove([old]);
    setLogo("");
    setUp({ busy: false, err: null });
    onSaved();
  }
  return (
    <Tile kicker="What respondents see" title="Name & look">
      <Field label="Organization name">
        <input value={name} onChange={(e) => setName(e.target.value)} disabled={ro} maxLength={80} className={input} />
      </Field>
      <Field label="Brand color">
        <span className="flex items-center gap-2">
          <input type="color" value={color} onChange={(e) => setColor(e.target.value)} disabled={ro} aria-label="Pick a color" className="h-10 w-12 cursor-pointer rounded border border-rule-2 bg-plate p-0.5" />
          <input value={color} onChange={(e) => setColor(e.target.value)} disabled={ro} className={`${input} flex-1 font-mono`} />
        </span>
      </Field>
      <Field label="Logo">
        {!ro && (
          <span className="flex flex-wrap items-center gap-2">
            <label className={`inline-flex cursor-pointer items-center rounded-lg border border-rule-2 px-3.5 py-2 text-[13.5px] font-semibold hover:border-ink ${up.busy ? "pointer-events-none opacity-50" : ""}`}>
              {up.busy ? "Uploading…" : logo ? "Replace logo" : "Upload a logo"}
              <input type="file" accept="image/png,image/jpeg,image/webp" className="sr-only" onChange={(e) => { const f = e.target.files?.[0]; e.target.value = ""; if (f) upload(f); }} />
            </label>
            {logo && (
              <button type="button" onClick={removeLogo} disabled={up.busy} className="rounded-lg px-2 py-2 text-[13px] font-semibold text-ink-2 hover:text-vermillion">
                Remove
              </button>
            )}
            <span className="text-[12px] text-ink-2">PNG, JPG or WebP · shrunk to 512 px</span>
          </span>
        )}
        {up.err && <span className="text-[13px] text-vermillion">{up.err}</span>}
        <details className="text-[12.5px] text-ink-2">
          <summary className="cursor-pointer">Or use an image address</summary>
          <input value={logo} onChange={(e) => setLogo(e.target.value)} disabled={ro} placeholder="https://yourministry.org/logo.png" className={`${input} mt-1.5 w-full`} />
        </details>
      </Field>
      <div className="flex items-center gap-3 rounded-xl p-3 text-plate" style={{ background: /^#[0-9a-fA-F]{6}$/.test(color) ? color : "#FF7A47" }}>
        {/^https:\/\//.test(logo) ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={logo} alt="" className="h-9 w-9 rounded-full bg-plate object-contain" />
        ) : (
          <span className="flex h-9 w-9 items-center justify-center rounded-full bg-plate text-[15px] font-bold" style={{ color }}>{name.slice(0, 1)}</span>
        )}
        <span className="text-[15px] font-bold">{name || "Your name"}</span>
        <span className="ml-auto font-mono text-[10px] uppercase tracking-wider opacity-80">preview</span>
      </div>
      {!ro && <button disabled={sv.busy} onClick={() => sv.save({ name, brand_color: color, logo_url: logo }, onSaved)} className={saveBtn}>{sv.busy ? "Saving…" : "Save"}</button>}
      <Feedback msg={sv.msg} err={sv.err} />
    </Tile>
  );
}

function MessagesTile({ sb, orgSlug, s, ro }: { sb: SupabaseClient; orgSlug: string; s: Settings; ro: boolean }) {
  const [welcome, setWelcome] = useState(s.welcome_message ?? "");
  const [closing, setClosing] = useState(s.closing_message ?? "");
  const sv = useSaver(sb, orgSlug);
  return (
    <Tile kicker="First and last screen" title="Messages">
      <Field label="Welcome · before question one">
        <textarea rows={3} value={welcome} onChange={(e) => setWelcome(e.target.value)} disabled={ro} maxLength={600} placeholder="Leave empty for the standard welcome" className={input} />
      </Field>
      <Field label="Closing · after the last answer">
        <textarea rows={3} value={closing} onChange={(e) => setClosing(e.target.value)} disabled={ro} maxLength={600} placeholder="Leave empty for the standard thank-you" className={input} />
      </Field>
      {!ro && <button disabled={sv.busy} onClick={() => sv.save({ welcome_message: welcome, closing_message: closing })} className={saveBtn}>{sv.busy ? "Saving…" : "Save"}</button>}
      <Feedback msg={sv.msg} err={sv.err} />
    </Tile>
  );
}

function LinksTile({ orgSlug, origin, name }: { orgSlug: string; origin: string; name: string }) {
  const [copied, setCopied] = useState<string | null>(null);
  // One link for everyone you invite (migration 0044).
  const links = useMemo(() => [{ key: "survey", label: "Your survey link", url: `${origin}/${orgSlug}` }], [origin, orgSlug]);
  async function downloadQr(url: string, key: string) {
    const data = await QRCode.toDataURL(url, { width: 1200, margin: 2, errorCorrectionLevel: "M", color: { dark: "#22252b", light: "#ffffff" } });
    const a = document.createElement("a");
    a.href = data;
    a.download = `${orgSlug}-${key}-qr.png`;
    a.click();
  }
  return (
    <Tile kicker="Where people answer" title="Link & QR code">
      {links.map((l) => (
        <div key={l.key} className="rounded-xl border border-rule px-3 py-2.5">
          <p className="text-[13px] font-semibold">{l.label}</p>
          <p className="truncate font-mono text-[12px] text-ink-2">{l.url.replace(/^https?:\/\//, "")}</p>
          <div className="mt-2 flex flex-wrap gap-1.5">
            <button onClick={async () => { await navigator.clipboard.writeText(l.url); setCopied(l.key); setTimeout(() => setCopied(null), 1500); }} className="rounded-md border border-rule-2 px-2.5 py-1 text-[12px] font-semibold hover:border-ink">{copied === l.key ? "Copied" : "Copy"}</button>
            <button onClick={() => downloadQr(l.url, l.key)} className="rounded-md border border-rule-2 px-2.5 py-1 text-[12px] font-semibold hover:border-ink">Download QR</button>
            <a href={`/${orgSlug}/dashboard/cards`} className="rounded-md border border-rule-2 px-2.5 py-1 text-[12px] font-semibold text-ink no-underline hover:border-ink">Print cards</a>
          </div>
        </div>
      ))}
      <p className="text-[12.5px] leading-relaxed text-ink-2">
        <b className="text-ink">Custom links:</b> “+ Start a new survey” makes a link with its own name and address ({origin.replace(/^https?:\/\//, "")}/{orgSlug}/l/<i>your-name</i>) and its own open and close times. Each one has its own results, and all of them add up into {name}&apos;s overall results.
      </p>
    </Tile>
  );
}

function VersionTile({ sb, orgSlug, s, ro, onSaved }: { sb: SupabaseClient; orgSlug: string; s: Settings; ro: boolean; onSaved: () => void }) {
  const [v, setV] = useState<string>(knownItemSet(s.item_set));
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);
  async function pick(next: string) {
    const prev = v;
    setV(next);
    const { error } = await sb.rpc("org_set_duration", { p_org_slug: orgSlug, p_item_set: next });
    if (error) {
      setV(prev);
      // Say what actually went wrong. A missing function means 0044 isn't
      // applied; "no survey version called" means the instrument in the
      // database predates item_sets — re-seed it (npm run db:seed).
      setErr(
        /function .*org_set_duration|Could not find the function/i.test(error.message)
          ? "Survey versions need migration 0044, which isn't applied to this database yet."
          : /no survey version called/i.test(error.message)
            ? "The instrument in the database doesn't include this survey version yet. An administrator needs to reload the survey questions (npm run db:seed)."
            : error.message,
      );
      setMsg(null);
      return;
    }
    setErr(null);
    setMsg("Saved. New respondents get this version. Answers already given keep the version they were given under.");
    onSaved();
  }
  return (
    <Tile kicker="What respondents are asked" title="Which survey">
      <SurveyVersionPicker id="org-item-set" value={v} onChange={pick} disabled={ro} />
      <p className="text-[12.5px] leading-relaxed text-ink-2">
        This is the survey on your main link. Each survey you start can choose its own.
      </p>
      <Feedback msg={msg} err={err} />
    </Tile>
  );
}

function LanguagesTile({ sb, orgSlug, s }: { sb: SupabaseClient; orgSlug: string; s: Settings }) {
  // The truth about languages comes from the registry (src/data/locales.json):
  // only LIVE languages are offered to respondents; the rest are being
  // translated and checked by researchers before they can collect answers.
  const live = REGISTRY.filter((l) => l.status === "live");
  const coming = REGISTRY.filter((l) => l.status !== "live");
  const [lang, setLang] = useState("");
  const [note, setNote] = useState("");
  const [sent, setSent] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  async function request() {
    if (!lang.trim()) return;
    const { error } = await sb.rpc("submit_consulting_question", {
      p_org_slug: orgSlug,
      p_prompt: `Translation request: please add ${lang.trim()} to the survey.${note.trim() ? ` ${note.trim()}` : ""}`,
      p_context: { tab: "org", view: "settings", summary: `${s.name} · survey settings · translation request (${lang.trim()})` },
    });
    if (error) setErr(error.message);
    else setSent(true);
  }
  return (
    <Tile kicker="What respondents can choose" title="Languages">
      <div>
        <p className="font-mono text-[10.5px] uppercase tracking-wider text-ink-2">Live now</p>
        <div className="mt-1 flex flex-wrap gap-1.5">
          {live.map((l) => (
            <span key={l.code} className="rounded-full bg-green/15 px-3 py-1 text-[13px]">{l.native}</span>
          ))}
        </div>
      </div>
      <div>
        <p className="font-mono text-[10.5px] uppercase tracking-wider text-ink-2">Being translated · {coming.length}</p>
        <p className="mt-1 text-[12.5px] leading-relaxed text-ink-2">{coming.map((l) => l.native).join(" · ")}</p>
      </div>
      <p className="text-[12.5px] leading-relaxed text-ink-2">
        A young person sees a language picker on the first screen, set to their phone&apos;s language when it&apos;s live.
        A language goes live once researchers have checked that every question means the same thing in it.
      </p>
      {sent ? (
        <p className="rounded-lg bg-green/10 px-3 py-2 text-[13.5px]">Request sent to the Collab. If you can offer a translator or a reviewer who speaks the language, say so when they reply. It speeds things up.</p>
      ) : (
        <>
          <Field label="Need a language sooner, or one not listed?">
            <select value={lang} onChange={(e) => setLang(e.target.value)} className={input}>
              <option value="">Choose a language…</option>
              {coming.map((l) => <option key={l.code} value={`${l.name} (${l.code})`}>{l.name}</option>)}
              <option value="another language">Another language (say which below)</option>
            </select>
          </Field>
          <Field label="Anything we should know · optional">
            <input value={note} onChange={(e) => setNote(e.target.value)} placeholder="e.g. for a camp in March; we have a translator" className={input} />
          </Field>
          <button onClick={request} disabled={!lang.trim()} className={saveBtn}>Request translation</button>
          {err && <p className="text-[13px] text-vermillion">{err}</p>}
        </>
      )}
    </Tile>
  );
}

function StatusTile({ s }: { s: Settings }) {
  const live = s.status === "active";
  return (
    <Tile kicker="Right now" title="Status">
      <p className="flex items-center gap-2 text-[15px] font-semibold">
        <span aria-hidden className="h-2.5 w-2.5 rounded-full" style={{ background: live ? "rgb(var(--c-green))" : "rgb(var(--c-navy))" }} />
        {live ? "Collecting responses" : s.status === "pending" ? "Waiting for Collab approval" : s.status === "paused" ? "Paused" : "Closed"}
      </p>
      <p className="text-[13.5px] leading-relaxed text-ink-2">
        {live
          ? "Every open link is live. A link outside its open and close times politely tells people it isn't open."
          : s.status === "pending"
            ? "Set up your links, look and messages now. The survey starts accepting answers once the Collab approves you."
            : "Your survey isn't accepting answers. Your results stay here."}
      </p>
      <div className="rounded-xl bg-paper-deep px-3 py-2.5 text-[13px] text-ink-2">
        Instrument <b className="text-ink">{instrument.version}</b> · {TOTAL_COUNT} questions · anonymous · works offline
      </div>
    </Tile>
  );
}

/**
 * Your dashboard — every view and tool is available; the organisation admin
 * chooses which are switched on (migration 0054, src/lib/dashboardPanels.ts).
 * Display only: nothing here changes what is collected, scored or gated, and
 * a score always keeps its n.
 */
function DashboardTile({ sb, orgSlug, onSaved }: { sb: SupabaseClient; orgSlug: string; onSaved: () => void }) {
  const [panels, setPanels] = useState<Panels | null>(null);
  const [canEdit, setCanEdit] = useState(false);
  const [state, setState] = useState<{ busy: boolean; msg: string | null; err: string | null }>({ busy: false, msg: null, err: null });
  const [missing, setMissing] = useState(false);

  useEffect(() => {
    sb.rpc("org_dashboard_panels", { p_org_slug: orgSlug }).then(({ data, error }) => {
      if (error) {
        setMissing(isMissingFunction(error));
        setPanels(resolvePanels(null));
        if (!isMissingFunction(error)) setState({ busy: false, msg: null, err: error.message });
        return;
      }
      const d = data as { panels: unknown; can_edit: boolean };
      setPanels(resolvePanels(d.panels));
      setCanEdit(Boolean(d.can_edit));
    });
  }, [sb, orgSlug]);

  if (!panels) return null;
  const ro = !canEdit || missing;
  const viewsOn = VIEW_KEYS.filter((k) => panels[k]).length;

  function toggle(k: PanelKey) {
    setPanels((p) => {
      if (!p) return p;
      // Keep at least one view: the last one on can't be switched off.
      if (VIEW_KEYS.includes(k) && p[k] && VIEW_KEYS.filter((v) => p[v]).length === 1) return p;
      return { ...p, [k]: !p[k] };
    });
    setState((s) => ({ ...s, msg: null }));
  }

  async function save() {
    if (!panels) return;
    setState({ busy: true, msg: null, err: null });
    const { error } = await sb.rpc("org_set_dashboard_panels", { p_org_slug: orgSlug, p_panels: panelsPatch(panels) });
    setState({ busy: false, msg: error ? null : "Saved. Your dashboard shows these now.", err: error?.message ?? null });
    if (!error) onSaved();
  }

  const groups = ["Views", "Tools", "Below the results"] as const;
  return (
    <Tile kicker="What your dashboard shows" title="Your dashboard">
      <p className="text-[13.5px] leading-relaxed text-ink-2">
        Everything is available. Switch on what your team wants to see. Wherever a score shows, the number of
        people behind it shows too. At least one view stays on.
      </p>
      {missing && (
        <p className="rounded-lg bg-paper-deep px-3 py-2 text-[13px] text-ink-2">Choosing panels needs migration 0054, which isn&apos;t applied to this database yet. Everything is shown.</p>
      )}
      {!missing && !canEdit && (
        <p className="rounded-lg bg-paper-deep px-3 py-2 text-[13px] text-ink-2">An organization admin on your team can change these.</p>
      )}
      <div className="grid gap-4 md:grid-cols-3">
        {groups.map((g) => (
          <fieldset key={g} className="flex flex-col gap-2">
            <legend className="mb-1 font-mono text-[10.5px] uppercase tracking-wider text-ink-2">{g}</legend>
            {PANELS.filter((d) => d.group === g).map((d) => {
              const on = panels[d.key];
              const locked = VIEW_KEYS.includes(d.key) && on && viewsOn === 1;
              return (
                <label key={d.key} className={`flex items-start gap-2.5 rounded-xl border px-3 py-2.5 ${on ? "border-violet-deep bg-violet/10" : "border-rule-2 bg-plate"} ${ro ? "" : "cursor-pointer"}`}>
                  <input type="checkbox" checked={on} disabled={ro || locked} onChange={() => toggle(d.key)} className="mt-0.5 h-4 w-4 flex-none accent-[rgb(var(--c-violet-deep))]" />
                  <span>
                    <span className="block text-[14px] font-semibold text-ink">{d.label}</span>
                    <span className="block text-[12.5px] leading-snug text-ink-2">{locked ? "The last view on stays on." : d.description}</span>
                  </span>
                </label>
              );
            })}
          </fieldset>
        ))}
      </div>
      {!ro && <button disabled={state.busy} onClick={save} className={saveBtn}>{state.busy ? "Saving…" : "Save"}</button>}
      <Feedback msg={state.msg} err={state.err} />
    </Tile>
  );
}
