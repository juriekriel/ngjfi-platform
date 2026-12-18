/**
 * The three kinds of user — organizations, churches, ministries — with one
 * photo each (Dec 2026). Shared by the front page (where each card links to
 * its demo) and /see-a-demo (where the same cards are the demo's tabs), so the
 * two pages always show the same picture for the same kind.
 *
 * Photos (Dec 2026, supplied by the team): a building for organizations, a
 * steeple for churches, a cross for ministries — cropped 4:3 and saved as small WebP
 * files in public/images/landing — no image service, fast on a cheap phone.
 */

export type AudienceKey = "organization" | "church" | "ministry";

export type Audience = {
  key: AudienceKey;
  /** The tab label. */
  label: string;
  /** One line under the label. */
  line: string;
  photo: string;
  alt: string;
};

export const AUDIENCES: Audience[] = [
  {
    key: "organization",
    label: "Organizations",
    line: "Networks and denominations: one picture across every church and group you serve.",
    photo: "audience-organizations",
    alt: "A modern stone building among trees, with a path leading to it",
  },
  {
    key: "church",
    label: "Churches",
    line: "A youth group, a young-adults night, a camp: see where your young people are with Jesus.",
    photo: "audience-churches",
    alt: "A church steeple with a cross against a blue sky",
  },
  {
    key: "ministry",
    label: "Ministries",
    line: "Student, campus and youth ministries: see whether your groups are forming disciples.",
    photo: "audience-ministries",
    alt: "A white cross on a rooftop against a pale sky",
  },
];

/** Where each card on the front page goes: that kind's demo. */
export const demoHref = (k: AudienceKey) => `/see-a-demo?view=${k}`;

/** A photo from public/images/landing, as a small WebP srcset (no image service). */
export function Photo({
  name,
  widths,
  sizes,
  alt,
  className = "",
  eager = false,
}: {
  name: string;
  widths: number[];
  sizes: string;
  alt: string;
  className?: string;
  eager?: boolean;
}) {
  const src = (w: number) => `/images/landing/${name}-${w}.webp`;
  return (
    // eslint-disable-next-line @next/next/no-img-element
    <img
      src={src(widths[0])}
      srcSet={widths.map((w) => `${src(w)} ${w}w`).join(", ")}
      sizes={sizes}
      alt={alt}
      loading={eager ? "eager" : "lazy"}
      decoding="async"
      className={className}
    />
  );
}

/**
 * One audience as a photo card. The wrapper (a link on the front page, a tab
 * button on /see-a-demo) is the caller's; this draws what's inside it.
 * `compact` drops the line, for the smaller tabs on the demo page.
 */
export function AudienceCard({ a, active = true, compact = false, cta }: { a: Audience; active?: boolean; compact?: boolean; cta?: string }) {
  return (
    <span className="block">
      <span className="relative block overflow-hidden rounded-2xl bg-ink">
        <Photo
          name={a.photo}
          widths={[480, 800]}
          sizes="(min-width: 768px) 33vw, 100vw"
          alt={a.alt}
          className={`block aspect-[4/3] w-full object-cover transition duration-300 ${active ? "" : "opacity-55 grayscale-[40%]"} group-hover:scale-[1.03]`}
        />
        <span className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-ink/85 via-ink/30 to-transparent px-4 pb-3 pt-10">
          <span className={`block font-bold leading-tight text-paper ${compact ? "text-[17px]" : "text-[22px]"}`}>{a.label}</span>
        </span>
      </span>
      {!compact && (
        <span className="mt-3 block px-1">
          <span className="block text-[14.5px] leading-relaxed text-ink-2">{a.line}</span>
          {cta && <span className="mt-2 block text-[14px] font-semibold text-emerald-deeper group-hover:underline">{cta}</span>}
        </span>
      )}
    </span>
  );
}
