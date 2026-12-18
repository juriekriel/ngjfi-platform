import { Footer, Masthead } from "@/components/site/Chrome";
import OrganisationView from "@/components/site/OrganisationView";

export const metadata = {
  title: "Your organization · The Jesus Following Index",
  description:
    "What your organization gets from running the Jesus Following Index, and a direct link to your dashboard once you're signed in.",
};

export default function OrganisationPage() {
  return (
    <>
      <Masthead />
      <main className="mx-auto max-w-5xl px-5">
        <OrganisationView />
      </main>
      <Footer />
    </>
  );
}
