import type { Metadata } from "next";
// Both fonts ship inside the build from npm (Fontsource, SIL Open Font
// License), not fetched from Google Fonts while building: in Dec 2026 Google
// began serving font addresses next/font 14.2 can't parse, which failed every
// build. Same faces, all their subsets (unicode-range, so a phone downloads
// only the scripts a page uses), still self-hosted from our own origin.
import "@fontsource-variable/inter-tight/wght.css";
import "@fontsource-variable/newsreader/wght.css";
import "@fontsource-variable/newsreader/wght-italic.css";
import "./globals.css";
import OfflineShell from "@/components/pwa/OfflineShell";

/**
 * Two voices, bound once (--font-ui, --font-serif in globals.css). Self-hosted — no webfont CDN round
 * trip, which is the difference between usable and unusable on a mid-range
 * Android over 3G at a camp.
 *
 * Inter Tight is the workhorse: every sentence, every control, and now every
 * number and caption too. Newsreader is loaded for exactly one use — the
 * ".wordmark" lockup in the masthead/logo and the homepage title — never a
 * second voice for general text, a caption, or a data label. JetBrains Mono
 * is gone: it was a third voice with no job the grotesk couldn't do, and its
 * uppercase-tracked treatment kept leaking onto controls it was never meant
 * for (see CLAUDE.md §8). `--font-mono` now simply points at Inter Tight so
 * every existing `.tabular`/`font-mono` class keeps working without a sweep
 * of every call site — see globals.css.
 */
export const metadata: Metadata = {
  title: "The Jesus Following Index",
  description:
    "One instrument any organization can run as their own, so the whole movement finally reads the same scoreboard. Built by the Next Gen Global Collab on the road to 2033.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>
        {children}
        <OfflineShell />
      </body>
    </html>
  );
}
