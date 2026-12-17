import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";

const read = (p: string) => readFileSync(p, "utf8");

test("the church year has one source, read by both the /churches page and the church PDF", () => {
  const rhythm = JSON.parse(read("src/data/church-rhythm.json")) as { steps: { when: string; title: string; body: string }[] };
  assert.equal(rhythm.steps.length, 6);
  for (const s of rhythm.steps) assert.ok(s.when && s.title && s.body, "every step has when, title and body");
  const text = JSON.stringify(rhythm);
  assert.ok(!/\d+%/.test(text), "no percentages in the church year");
  assert.match(read("src/app/churches/page.tsx"), /from "@\/data\/church-rhythm\.json"/);
  assert.match(read("scripts/build-share-docs.py"), /src\/data\/church-rhythm\.json/);
  assert.ok(existsSync("public/share/JesusIndex-church-pitch.pdf"), "the church PDF is built");
});

test("/churches keeps the house rules, and is reachable and reserved", () => {
  const page = read("src/app/churches/page.tsx");
  assert.match(page, /\{AGE_RANGE\}/, "age range from the instrument");
  assert.match(page, /\{WELCOME_MINUTES\}/, "minutes from the instrument");
  assert.match(page, /<CountryCaveat /);
  assert.match(page, /<Footer \/>/);
  assert.ok(!/from "@\/lib\/sample"/.test(page), "no sample figures");
  assert.match(read("src/components/site/Chrome.tsx"), /\["\/churches", "For churches"\]/);
  assert.match(read("src/components/site/PitchDocs.tsx"), /JesusIndex-church-pitch\.pdf/);
  assert.match(read("supabase/migrations/0073_reserve_churches_short_name.sql"), /\('churches',/);
});
