/**
 * How the Jesus Following Index came to exist — the record, as content not markup.
 *
 * Kept as data so the story can be re-ordered, translated, or rendered
 * differently (timeline, ledger, print) without rewriting a page. Compiled from
 * the Collab working documents, the meeting notes, the May 2026 Operational
 * Progress Report and the August 2026 build sessions.
 */

export interface Beat {
  when: string;
  title: string;
  body: string;
  /** The thing that changed because of this beat. */
  consequence?: string;
}

export interface Era {
  id: string;
  ordinal: string;
  window: string;
  title: string;
  standfirst: string;
  beats: Beat[];
  /** A number worth setting large in the margin. */
  marker?: { figure: string; caption: string };
}

export const ERAS: Era[] = [
  {
    id: "question",
    ordinal: "I",
    window: "late 2024 → Jan 2025",
    title: "The question nobody could answer",
    standfirst:
      "More than thirty organizations agreed on one goal: every young person with a real opportunity to follow Jesus by 2033. A goal that size needs a way to track progress. There wasn't one.",
    marker: { figure: "2033", caption: "the first milestone" },
    beats: [
      {
        when: "The framing",
        title: "What do young people believe about Jesus, and what should we do about it?",
        body: "The Research & Measurement work group set this as the main question. The answer had to serve two purposes: tracking progress (are we moving?) and funding (giving funders evidence, not stories).",
      },
      {
        when: "The model",
        title: "Three questions, and the 4+2 framework",
        body: "Do they follow Jesus? Do they participate in His mission? Does their world look different because of Him? Under the first question sat four beliefs (God exists, Jesus is the Son of God, forgiveness comes through Jesus, the Bible is God's word) and two activities: praying weekly and reading scripture weekly.",
        consequence: "The three questions have stayed through every revision since, including a complete change of plan.",
      },
      {
        when: "The constraint",
        title: "One question is best. Twelve can be done. Twenty is the maximum.",
        body: "This was set early and has held. Young people often answer in a queue at camp or on a borrowed phone, so a long survey goes unfinished. Length decides who completes it.",
      },
    ],
  },
  {
    id: "drafting",
    ordinal: "II",
    window: "Feb → May 2025",
    title: "Drafting, and the pushback that improved it",
    standfirst:
      "A series of working sessions shaped the survey. The most useful ones were where Collab members disagreed with it.",
    marker: { figure: "2", caption: "pilot cities, chosen to be different" },
    beats: [
      {
        when: "March 2025",
        title: "Two very different pilot cities",
        body: "Dallas–Fort Worth (influenced audience, English, seminary researchers) and Buenos Aires (uninfluenced, Spanish, and the 2027 showcase host). They were chosen to be different, so problems with translation and cultural fit would show up early, while they were still cheap to fix.",
      },
      {
        when: "April 2025",
        title: "The theology was checked in the open",
        body: "Debbie Bresina warned that “claiming Jesus is Lord” risks importing works-based theology. Monika Kuschmierz flagged double-barrelled items. Dave Corryell asked for an open “who do you believe Jesus is?” before the leading questions. John Yip asked for a question on passing faith on, from 2 Timothy 2:2: are you mentoring someone else?",
        consequence: "All four changes went into the survey. The mentoring question is now the only one measuring multiplication in personal faith.",
      },
      {
        when: "April 2025",
        title: "Practical advice from OneHope",
        body: "Screen out under-18s or handle consent properly. Use panel companies. Expect $8–$13 per completed response. Build in attention checks. Most important: the questions may be too leading, and people already in your programs know what you want to hear.",
        consequence: "Reverse-scored items and an attention check are in the instrument because of this conversation.",
      },
      {
        when: "The DFW pilot",
        title: "The first finding was a gap",
        body: "Among under-30s: 93% identified as followers of Jesus and 97% affirmed Jesus as the Son of God. 64% prayed daily, but only 26% read the Bible daily. Only 36% attended church weekly. 48% were being mentored; only 34% were mentoring anyone.",
        consequence: "The gaps in mentoring and in prayer versus Bible reading showed the survey could find something leaders could act on.",
      },
    ],
  },
  {
    id: "wall",
    ordinal: "III",
    window: "2025 → early 2026",
    title: "The plan that could not work",
    standfirst:
      "The original plan was a centralized, seven-year, fifty-country study of under-30s, run annually against 200,000 respondents. Three problems ended it. They explain why the project changed direction.",
    marker: { figure: "$43M", caption: "what a similar 22-country study cost" },
    beats: [
      {
        when: "Ethics",
        title: "You cannot centrally collect data on minors across fifty countries",
        body: "Research Director Dr. Matthew Niermann's institutional oversight prohibits endorsing a report built on partner-collected raw data for minors. Doing it properly would need ethics review boards in many countries, which the Collab does not have and cannot pay for.",
      },
      {
        when: "Money",
        title: "The budget was never enough",
        body: "A budget of about $1M cannot pay for a sound fifty-country study repeated over years. Harvard's Human Flourishing study, across twenty-two countries, ran at $43M.",
      },
      {
        when: "Method",
        title: "Cutting corners would have ruined the results",
        body: "A global study on too small a budget means recruiting whoever is easy to reach. That skews the sample and makes years and regions impossible to compare, and comparison was the whole purpose. OneHope's research team also had doubts about the plan.",
        consequence: "The conclusion: the study could not be done well as planned, and doing it badly would be worse than not doing it.",
      },
    ],
  },
  {
    id: "pivot",
    ordinal: "IV",
    window: "May 2026",
    title: "From research project to shared measure",
    standfirst:
      "Instead of collecting the data ourselves at great cost, the Collab would look after one shared measure and give it away for anyone to use.",
    marker: { figure: "$350K", caption: "the cost of the shared measure, against millions for the study" },
    beats: [
      {
        when: "The precedent",
        title: "Gallup's Q12",
        body: "Gallup gives its Q12 away, lets everyone compare against it, and offers analysis and consulting on top. In Stanford's Collective Impact model, shared measurement is one of the conditions a coalition needs. The Jesus Following Index fills that gap.",
      },
      {
        when: "The economics",
        title: "What this made easier",
        body: "The cost drops from millions to about $350K. Consent stays with the partners who already know the families. And funders have something concrete to support: a platform, a training program and a yearly report, instead of an open-ended research bill.",
      },
      {
        when: "The instrument",
        title: "The J12, ordered by depth",
        body: "Twelve core questions, written to translate well, ordered Exposure → Response → Formation → Multiplication because faith tends to grow in that order. Combined with the three original questions, this gives the 3 × 4 grid behind the scoring and every figure on this site.",
        consequence: "The drop from one tier to the next is the journey funnel. Movement across all of it is what the Collab calls gospel momentum.",
      },
      {
        when: "The assets",
        title: "Three parts",
        body: "A dashboard where each organization reads its own results. Trained facilitators: two hundred by 2029, reaching a hundred thousand young people. And a yearly report, State of Jesus Following in the Next Generation, first published in 2028.",
      },
    ],
  },
  {
    id: "scale",
    ordinal: "V",
    window: "May 2026",
    title: "Who carries it",
    standfirst:
      "Over the same period, the group grew from three pilot organizations to ten committed first-year partners, each with a named senior lead.",
    marker: { figure: "±4.4%", caption: "target regional margin of error, at n = 400–500" },
    beats: [
      {
        when: "The partners",
        title: "Ten committed organizations",
        body: "NXT Move · Word of Life · KDEC/GKPN · OneHope · Global Children's Forum · Convoy of Hope · Dare2Share · Cru · World Evangelical Alliance · Youth for Christ / YouthCompass.",
      },
      {
        when: "The infrastructure",
        title: "Research, technical and operations partners",
        body: "Dr. Matthew Niermann as Research Director. Eido Research as technical partner, having worked with 100+ faith-based organizations and 500,000+ respondents. The Institute for Great Commission Research at CBU running operations. Ulrich Lombard as Collaboration Research Coordinator, handling the day-to-day work.",
      },
      {
        when: "The method",
        title: "Two ways to collect, and less Western bias",
        body: "Responses come both from partners' own networks and from an independent panel, aiming for 400–500 per region, a margin of error of ±4.4–4.9%. Collection runs through partners' camps, conferences and church networks across eleven regions, not outside academic surveyors. That also reduces the Western bias common in youth research.",
      },
    ],
  },
  {
    id: "now",
    ordinal: "VI",
    window: "August 2026",
    title: "From pitch to working platform",
    standfirst:
      "The leadership pitch was a static mock-up. Over a series of build sessions it became a working platform that many organizations can use. This site runs on it.",
    marker: { figure: "12 / 12", caption: "grid cells with questions, after v1" },
    beats: [
      {
        when: "The decisions",
        title: "Public repo, versioned schema, anonymous respondents",
        body: "Next.js and TypeScript on Netlify, Supabase for Postgres, row-level security and auth. Database schema lives as versioned migrations in the repo, never hand-edited. White-labeling is path-based. Respondents are anonymous with no account; organization admins are verified by matching their email domain to their website.",
      },
      {
        when: "What works",
        title: "Working from start to finish",
        body: "The respondent survey in English and Spanish, one question per screen, white-labeled. An organization dashboard with the overall score, journey funnel, the 3 × 4 grid and yearly trend, all as group results only. Collab Intelligence across every organization. Scoring that runs the same way in the app and the database, so the two always agree.",
      },
      {
        when: "Instrument v1",
        title: "What a review found",
        body: "A review of the live survey found four of the twelve grid cells empty: the whole Exposure row, plus Follow × Multiplication. Two of the four beliefs were missing outright; the Bible was measured only inversely; the follower item was double-barrelled; and the mentoring item raised in April 2025 was not actually there. The survey also asked every question of everyone, including people who had just said they were confident God does not exist.",
        consequence: "v1 fills all twelve cells, asks about the four beliefs separately, brings back the mentoring question, and adapts to each person. Someone who has never heard of Jesus now answers five questions instead of twenty-five.",
      },
    ],
  },
];

/** Decisions still genuinely open. Publishing them is the point. */
export const OPEN_QUESTIONS: { q: string; why: string }[] = [
  {
    q: "How do you measure multiplication without self-report inflation?",
    why: "People tend to over-report sharing their faith. Multiplication matters most to the strategy, and it is the tier most open to answers that sound better than reality.",
  },
  {
    q: "How many responses should a place need before it shows results?",
    why: "No benchmark is published for a geography until enough people there have completed the Jesus Following Index. The current number is a starting point, not a research finding, and it decides when countries first see their results.",
  },
  {
    q: "Do a 13-year-old and a 29-year-old belong on the same instrument?",
    why: "The platform can support separate versions by age. The research has not yet decided whether they are needed.",
  },
  {
    q: "Should a skipped question count as zero, or as not-asked?",
    why: "Now that the survey adapts, Formation and Multiplication describe the people who reached those tiers rather than the whole sample. That keeps each question's result accurate but makes organizations harder to compare. For now we treat it as not asked.",
  },
  {
    q: "The Jesus Following Index starts with ages 13–30. Which age group comes next?",
    why: "The name was chosen so it never has to change. Each edition names its age group.",
  },
];

/** Named, so the name can outlive its first cohort. */
export const NAMING: { layer: string; name: string; role: string }[] = [
  { layer: "Masterbrand", name: "The Jesus Following Index", role: "The measure itself. No age group in the name; each edition names its own." },
  { layer: "Ticker", name: "JX", role: "JX:NG for NextGen today; JX:DFW and JX:BA for city waves; JX:ALL after 2033." },
  { layer: "Instrument", name: "the J12", role: "The twelve core questions. Twelve, like the disciples." },
  { layer: "Address", name: "jfindx.org", role: "Reads J·F·INDX — Jesus-Following Index." },
  { layer: "Publication", name: "State of Jesus Following in the Next Generation", role: "Vol. I, 2028. Later editions can cover other age groups under the same name." },
];
