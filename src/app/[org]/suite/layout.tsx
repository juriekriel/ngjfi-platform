/**
 * The Ministry Suite (Door 4). Never indexed, never linked from a public page.
 * Who may see it is decided in the database (suite_access(), migration 0068):
 * platform administrators only, until an organisation is invited.
 */
export const metadata = {
  title: "Ministry Suite — The Jesus Following Index",
  robots: { index: false, follow: false },
};

export default function SuiteLayout({ children }: { children: React.ReactNode }) {
  return children;
}
