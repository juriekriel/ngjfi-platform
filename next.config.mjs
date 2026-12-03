import { readFileSync } from "node:fs";

// Dec 2026: the survey length, read from the LIVE instrument at build time, so
// light client pages (the respondent welcome page, the printable cards) can say
// "About N minutes" without bundling the instrument. Same file as src/lib/instrument.ts.
const LIVE_INSTRUMENT = JSON.parse(readFileSync(new URL("./src/data/instrument.v7.json", import.meta.url), "utf8"));

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  env: { NEXT_PUBLIC_SURVEY_MINUTES: String(LIVE_INSTRUMENT.welcome_minutes ?? 7) },
  // Launch readiness (Oct 2026): the site uses no next/image, so the Image
  // Optimization endpoint (/_next/image) is switched off entirely. Several
  // Next.js advisories, including critical ones, live in that endpoint and have
  // no fix on the 14.x line; with it off, there is nothing there to reach.
  // Upgrading to Next 15.5+/16 is the real fix — a post-launch task.
  images: { unoptimized: true },
  // /organisation -> /organization: Dec 2026, the site standardized on US
  // spelling. Keep the British path resolving for links already shared.
  async redirects() {
    return [
      { source: "/organisation", destination: "/organization", permanent: true },
      // "How did we get here" became "Our story" (Oct 2026), linked from the footer.
      { source: "/history", destination: "/our-story", permanent: true },
      // Round 4 (Oct 2026): the shared PDFs carry the Jesus Following Index name now.
      // Keep the old file names resolving for links already sent around.
      { source: "/share/JFINDX-two-pager.pdf", destination: "/share/JesusIndex-two-pager.pdf", permanent: true },
      { source: "/share/JFINDX-pitch-and-demo.pdf", destination: "/share/JesusIndex-pitch-and-demo.pdf", permanent: true },
    ];
  },
  // Round 8 (Oct 2026): the leadership pitch, generated from the live
  // instrument (scripts/build-pitch.mjs). beforeFiles so it wins over [org].
  async rewrites() {
    return { beforeFiles: [{ source: "/pitch", destination: "/pitch/index.html" }] };
  },
};

export default nextConfig;
