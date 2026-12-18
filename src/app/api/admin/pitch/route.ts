// The pitch engine (Dec 2026): tailor and translate the Jesus Following Index
// pitch for one organisation. Administrators and the Collab only.
//
// Called from /build/pitch with the signed-in person's own Supabase access
// token. This route never decides who may use it — the database does: it asks
// my_context() as that person and refuses anyone whose role isn't admin or
// collab. No service-role key is involved.
//
// What goes to the model: the platform facts (from the live instrument, see
// src/lib/pitchEngine.ts) and what the administrator typed about the
// organisation. Nothing about any respondent, ever. The reply is a draft for a
// person to review — this route sends nothing to anyone.
//
// Env vars (Netlify → Environment variables; NOT NEXT_PUBLIC_*):
//   ANTHROPIC_API_KEY  — required; the engine reports "not set up" without it.
//                        Netlify AI Gateway injects a placeholder for it, plus
//   ANTHROPIC_BASE_URL — the gateway's proxy, which the placeholder needs. Set
//                        your own key in Netlify to bypass the gateway.
//   PITCH_MODEL        — optional; defaults to claude-sonnet-5-5

import { NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
import { AGE_RANGE, WELCOME_MINUTES, instrument } from "@/lib/instrument";
import { anthropicMessagesUrl, cleanRequest, modelFailureMessage, parsePitch, systemPrompt, unexpectedNumbers, userPrompt, type PitchFacts } from "@/lib/pitchEngine";
import world from "@/data/languages.world.json";

export const dynamic = "force-dynamic";

const DEFAULT_MODEL = "claude-sonnet-5-5";

function facts(): PitchFacts {
  const names = new Map((world as { languages: { code: string; name: string }[] }).languages.map((l) => [l.code, l.name]));
  const core = instrument.items.filter((i) => (i as { core?: boolean }).core).length;
  return {
    ageRange: AGE_RANGE,
    minutes: WELCOME_MINUTES,
    coreQuestions: core || 12,
    surveyLanguages: instrument.locales.map((c: string) => names.get(c.split("-")[0]) ?? c),
  };
}

/** GET — is the engine set up? (No secrets returned.) */
export async function GET() {
  return NextResponse.json({ configured: Boolean(process.env.ANTHROPIC_API_KEY) });
}

export async function POST(req: Request) {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  const key = process.env.ANTHROPIC_API_KEY;
  if (!url || !anon) return NextResponse.json({ error: "Supabase isn't configured for this deployment." }, { status: 500 });
  if (!key) return NextResponse.json({ error: "The pitch engine isn't set up yet: add ANTHROPIC_API_KEY in Netlify's environment variables." }, { status: 503 });

  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return NextResponse.json({ error: "Sign in first." }, { status: 401 });

  const sb = createClient(url, anon, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: who, error: whoErr } = await sb.auth.getUser(token);
  if (whoErr || !who.user) return NextResponse.json({ error: "Your sign-in has expired. Reload and sign in again." }, { status: 401 });
  const { data: ctx } = await sb.rpc("my_context");
  const role = (ctx as { role?: string } | null)?.role;
  if (role !== "admin" && role !== "collab") return NextResponse.json({ error: "The pitch engine is for administrators and the Collab." }, { status: 403 });

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "invalid body" }, { status: 400 });
  }
  const cleaned = cleanRequest((body ?? {}) as Record<string, unknown>);
  if (!cleaned.ok) return NextResponse.json({ error: cleaned.error }, { status: 400 });

  const f = facts();
  const res = await fetch(anthropicMessagesUrl(process.env.ANTHROPIC_BASE_URL), {
    method: "POST",
    headers: { "content-type": "application/json", "x-api-key": key, "anthropic-version": "2023-06-01" },
    body: JSON.stringify({
      model: process.env.PITCH_MODEL || DEFAULT_MODEL,
      max_tokens: 2000,
      system: systemPrompt(f),
      messages: [{ role: "user", content: userPrompt(cleaned.value) }],
    }),
  });
  if (!res.ok) {
    const detail = await res.text().catch(() => "");
    console.error("pitch engine: model call failed", res.status, detail.slice(0, 300));
    return NextResponse.json({ error: modelFailureMessage(res.status, detail) }, { status: 502 });
  }
  const out = (await res.json()) as { content?: { type: string; text?: string }[] };
  const text = (out.content ?? []).filter((c) => c.type === "text").map((c) => c.text ?? "").join("");
  const pitch = parsePitch(text);
  if (!pitch) return NextResponse.json({ error: "The reply wasn't in the expected shape. Try again." }, { status: 502 });

  return NextResponse.json({ pitch, check: unexpectedNumbers(pitch, f) });
}
