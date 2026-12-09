-- ============================================================================
-- 0069 · Ministry Suite: snapshot measures, a multi-year read, and a demo.
--
-- 1. Roll-ups. Some measures are flows (guests, commitments: add them up over
--    the year); some are snapshots (people in groups, group leaders: the same
--    people every time they are counted). Summing a snapshot across a year
--    counts the same people again and again — the mistake 0068's reviewer
--    caught for headcount. Each measure now says which it is:
--      rollup = 'sum'    → the year's total
--      rollup = 'latest' → each gathering's most recent count in the year,
--                          added across gatherings
--    Headcount keeps its own rule (average week across gatherings).
--
-- 2. Like with like. While the current year is still running, comparing it
--    with all of last year makes this year look smaller than it is. So when the
--    current year is in view, every year's counts are read over the same span:
--    1 January to today's date in that year. (The Jesus Following Index side is
--    a wave, not a running total, and is read for the whole year.)
--    suite_years() reads several years at once, counts and Index side by side,
--    for the "Counts and Index" view.
--
-- 3. suite_demo_seed() / suite_demo_clear() — ILLUSTRATIVE data for demo
--    organisations only (is_demo = true), administrators only. For each demo
--    org it builds three years of gatherings, events, responses, group
--    snapshots, milestones and a reflection, steered by that org's OWN demo
--    Index results each year so the two can be read together. Each demo org
--    also gets one STORY tier (Response, Formation or Multiplication, picked by
--    its name) where counts and Index part ways for a year — either early, and
--    closing after a dated change, or in the latest year, beside a dated change
--    the team can ask about — so the "Counts and Index" view and the reflection
--    questions have something real to show. Nothing here
--    touches a real organisation: both functions refuse any org that is not
--    is_demo, and delete_demo_data.sql removes it all by cascade.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Roll-ups
-- ----------------------------------------------------------------------------
alter table public.activity_measures
  add column if not exists rollup text not null default 'sum' check (rollup in ('sum', 'latest'));

update public.activity_measures set rollup = 'latest'
 where org_id is null and key in ('people_in_groups', 'group_leaders') and rollup <> 'latest';

create or replace function public._suite_measures(p_org uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', m.id, 'key', m.key, 'label', m.label, 'section', m.section, 'tier', m.tier,
           'by_age_band', m.by_age_band, 'rollup', m.rollup, 'custom', m.org_id is not null)
         order by m.position, m.label), '[]'::jsonb)
    from activity_measures m
   where m.active and (m.org_id is null or m.org_id = p_org);
$$;
revoke all on function public._suite_measures(uuid) from public, anon, authenticated;

drop function if exists public.suite_add_measure(text, text, text, text, boolean);
create or replace function public.suite_add_measure(
  p_org_slug text, p_label text, p_section text, p_tier text default null,
  p_by_age_band boolean default false, p_rollup text default 'sum'
) returns uuid language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug); v_key text; v_id uuid;
begin
  v_key := 'c_' || left(regexp_replace(lower(btrim(coalesce(p_label, ''))), '[^a-z0-9]+', '_', 'g'), 30);
  v_key := regexp_replace(v_key, '_+$', '');
  if v_key !~ '^[a-z][a-z0-9_]{1,40}$' then raise exception 'give the measure a name with letters or numbers'; end if;
  insert into activity_measures (org_id, key, label, section, tier, by_age_band, rollup, position)
  values (v_org, v_key, btrim(p_label), p_section, nullif(p_tier, ''), coalesce(p_by_age_band, false),
          coalesce(nullif(p_rollup, ''), 'sum'), 500)
  returning id into v_id;
  return v_id;
exception when unique_violation then
  raise exception 'a measure with that name already exists';
end $$;
grant execute on function public.suite_add_measure(text, text, text, text, boolean, text) to authenticated;

-- The same day of the year as today, in year p_year (29 Feb falls back to 28).
create or replace function public._suite_same_day(p_year int)
returns date language sql stable as $$
  select make_date(p_year, extract(month from current_date)::int,
                   least(extract(day from current_date)::int,
                         extract(day from (make_date(p_year, extract(month from current_date)::int, 1) + interval '1 month - 1 day'))::int));
$$;

-- A year's totals, honouring each measure's roll-up; up to p_until if given.
drop function if exists public._suite_year(uuid, int);
create or replace function public._suite_year(p_org uuid, p_year int, p_until date default null)
returns jsonb language sql stable security definer set search_path = public as $$
  with occ as (
    select oc.id, oc.occurred_on, oc.series_id, s.kind
      from activity_occurrences oc join activity_series s on s.id = oc.series_id
     where s.org_id = p_org and extract(year from oc.occurred_on) = p_year
       and (p_until is null or oc.occurred_on <= p_until)
  ),
  per_occ as (                           -- one value per occurrence and measure (age bands added)
    select occ.id, occ.series_id, occ.occurred_on, occ.kind, m.key, m.rollup, sum(c.value)::bigint as v
      from activity_counts c join occ on occ.id = c.occurrence_id
      join activity_measures m on m.id = c.measure_id
     group by occ.id, occ.series_id, occ.occurred_on, occ.kind, m.key, m.rollup
  ),
  latest as (                            -- snapshots: each gathering's last count in the year
    select distinct on (series_id, key) key, v
      from per_occ where rollup = 'latest'
     order by series_id, key, occurred_on desc
  ),
  totals as (
    select key, sum(v)::bigint as total from per_occ where rollup = 'sum' group by key
    union all
    select key, sum(v)::bigint from latest group by key
  ),
  weekly as (
    select date_trunc('week', occurred_on)::date as wk, sum(v)::bigint as headcount
      from per_occ where key = 'headcount' and kind = 'gathering'
     group by 1
  )
  select jsonb_build_object(
    'year', p_year,
    'until', p_until,
    'meetings', (select count(*) from occ),
    'totals', coalesce((select jsonb_object_agg(key, total) from totals), '{}'::jsonb),
    'avg_weekly_headcount', (select round(avg(headcount))::int from weekly),
    'weeks_recorded', (select count(*) from weekly),
    'weekly', coalesce((select jsonb_agg(jsonb_build_object('week', wk, 'headcount', headcount) order by wk) from weekly), '[]'::jsonb));
$$;
revoke all on function public._suite_year(uuid, int, date) from public, anon, authenticated;


-- The Overview compares this year with last on the same rule.
create or replace function public.suite_overview(p_org_slug text, p_year int default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_org uuid := _suite_org(p_org_slug);
  v_year int := coalesce(p_year, extract(year from current_date)::int);
  v_ytd boolean := coalesce(p_year, extract(year from current_date)::int) >= extract(year from current_date)::int;
begin
  return jsonb_build_object(
    'year', v_year,
    'measures', _suite_measures(v_org),
    -- While the year is running, last year is read to the same date (0069).
    'year_to_date', case when v_ytd then to_char(current_date, 'FMDD Mon') end,
    'this', _suite_year(v_org, v_year),
    'prior', _suite_year(v_org, v_year - 1, case when v_ytd then _suite_same_day(v_year - 1) end),
    'index', jsonb_build_object('this', _suite_index_year(v_org, v_year), 'prior', _suite_index_year(v_org, v_year - 1)),
    'milestones', coalesce((
      select jsonb_agg(jsonb_build_object('id', id, 'date', happened_on, 'title', title, 'note', note, 'tier', tier)
                       order by happened_on)
        from activity_milestones where org_id = v_org and extract(year from happened_on) = v_year), '[]'::jsonb),
    'recent', coalesce((
      select jsonb_agg(r order by r->>'date' desc) from (
        select jsonb_build_object('series_id', s.id, 'series', s.name, 'kind', s.kind, 'date', oc.occurred_on,
                                  'headcount', (select sum(c.value) from activity_counts c join activity_measures m on m.id = c.measure_id
                                                 where c.occurrence_id = oc.id and m.key = 'headcount')) as r
          from activity_occurrences oc join activity_series s on s.id = oc.series_id
         where s.org_id = v_org
         order by oc.occurred_on desc limit 8) x), '[]'::jsonb),
    'reflections', coalesce((
      select jsonb_object_agg(prompt_key, answer) from activity_reflections where org_id = v_org and year = v_year), '{}'::jsonb));
end $$;
grant execute on function public.suite_overview(text, int) to authenticated;


-- ----------------------------------------------------------------------------
-- 2. Several years at once
-- ----------------------------------------------------------------------------
create or replace function public.suite_years(p_org_slug text, p_from int, p_to int)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug); v_years jsonb := '[]'::jsonb; y int; v_ytd boolean;
begin
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 5 then
    raise exception 'choose up to six years';
  end if;
  v_ytd := p_to >= extract(year from current_date)::int;
  for y in p_from .. p_to loop
    v_years := v_years || jsonb_build_array(jsonb_build_object(
      'year', y,
      'counts', _suite_year(v_org, y, case when v_ytd then _suite_same_day(y) end),
      'index', _suite_index_year(v_org, y)));
  end loop;
  return jsonb_build_object(
    'measures', _suite_measures(v_org),
    'year_to_date', case when v_ytd then to_char(current_date, 'FMDD Mon') end,
    'years', v_years,
    'milestones', coalesce((
      select jsonb_agg(jsonb_build_object('id', id, 'date', happened_on, 'title', title, 'note', note, 'tier', tier)
                       order by happened_on)
        from activity_milestones
       where org_id = v_org and extract(year from happened_on) between p_from and p_to), '[]'::jsonb));
end $$;
grant execute on function public.suite_years(text, int, int) to authenticated;


-- ----------------------------------------------------------------------------
-- 3. The demo
-- ----------------------------------------------------------------------------

-- Age bands from the instrument itself (the newest version that has an age
-- question), never typed here. Empty → counts are kept as one total.
create or replace function public._suite_age_bands()
returns text[] language sql stable security definer set search_path = public as $$
  select coalesce((
    select array_agg(o->>'value' order by ord)
      from (select definition from instrument_versions
             where jsonb_typeof(definition->'items') = 'array'
               and exists (select 1 from jsonb_array_elements(definition->'items') it where it->>'key' = 'age_band')
             order by created_at desc limit 1) v,
           jsonb_array_elements(v.definition->'items') it,
           jsonb_array_elements(it->'options') with ordinality as x(o, ord)
     where it->>'key' = 'age_band' and coalesce((o->>'ends_survey')::boolean, false) = false), '{}'::text[]);
$$;
revoke all on function public._suite_age_bands() from public, anon, authenticated;

-- A fixed number in [0, 1) for a key: the demo is the same every time it is built.
create or replace function public._suite_rnd(p_key text)
returns numeric language sql immutable as $$
  select ((hashtext(p_key)::bigint & 2147483647) % 100000) / 100000.0;
$$;

-- Spread a total over n slots so the slots add up to it exactly.
create or replace function public._suite_share(p_total numeric, p_i int, p_n int)
returns int language sql immutable as $$
  select (round(p_total * p_i / p_n) - round(p_total * (p_i - 1) / p_n))::int;
$$;

create or replace function public.suite_demo_clear(p_org_slug text default null)
returns int language plpgsql security definer set search_path = public as $$
declare v_n int := 0; o record;
begin
  perform _suite_admin();
  for o in select id from organisations
            where is_demo and (p_org_slug is null or slug = p_org_slug or short_name = p_org_slug) loop
    delete from activity_series      where org_id = o.id;   -- cascades to occurrences and counts
    delete from activity_milestones  where org_id = o.id;
    delete from activity_reflections where org_id = o.id;
    delete from activity_measures    where org_id = o.id;
    v_n := v_n + 1;
  end loop;
  if p_org_slug is not null and v_n = 0 then raise exception 'not found'; end if;
  return v_n;
end $$;
grant execute on function public.suite_demo_clear(text) to authenticated;

create or replace function public.suite_demo_seed(p_org_slug text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_bands  text[] := _suite_age_bands();
  v_shares numeric[];
  v_y      int := extract(year from current_date)::int;
  v_y0     int := v_y - 2;
  v_orgs   int := 0;
  v_counts int := 0;
  o record; y int; t text; w int; i int; nb int;
  v_sun uuid; v_youth uuid; v_groups uuid; v_camp uuid; v_easter uuid; v_occ uuid;
  m_head uuid; m_guest uuid; m_commit uuid; m_recommit uuid; m_bapt uuid; m_serve uuid;
  m_ingroups uuid; m_leaders uuid; m_newgroups uuid;
  v_reach numeric; v_ix jsonb; v_base jsonb; v_prev jsonb;
  v_tier numeric; v_tier0 numeric; v_g jsonb;
  v_weeks int; v_day date; v_hc numeric; v_val int;
  v_guests numeric; v_commit numeric; v_recommit numeric; v_bapt numeric; v_serve numeric;
  v_ingroups numeric; v_leaders numeric; v_newgroups numeric;
  v_story text; v_late boolean; v_k int; v_mult numeric[];
  v_gr numeric; v_gf numeric; v_gm numeric;
begin
  perform _suite_admin();
  if p_org_slug is not null and not exists (
    select 1 from organisations where is_demo and (slug = p_org_slug or short_name = p_org_slug)) then
    raise exception 'not found';
  end if;

  select id into m_head      from activity_measures where org_id is null and key = 'headcount';
  select id into m_guest     from activity_measures where org_id is null and key = 'first_time_guests';
  select id into m_commit    from activity_measures where org_id is null and key = 'commitments';
  select id into m_recommit  from activity_measures where org_id is null and key = 'recommitments';
  select id into m_bapt      from activity_measures where org_id is null and key = 'baptisms';
  select id into m_serve     from activity_measures where org_id is null and key = 'started_serving';
  select id into m_ingroups  from activity_measures where org_id is null and key = 'people_in_groups';
  select id into m_leaders   from activity_measures where org_id is null and key = 'group_leaders';
  select id into m_newgroups from activity_measures where org_id is null and key = 'new_groups';

  -- How a headcount splits over the age bands: front-loaded, adds to 1.
  nb := coalesce(array_length(v_bands, 1), 0);
  if nb > 0 then
    select array_agg((nb - g + 1.5) / (select sum(nb - h + 1.5) from generate_series(1, nb) h) order by g)
      into v_shares from generate_series(1, nb) g;
  end if;

  for o in select id, slug from organisations
            where is_demo and (p_org_slug is null or slug = p_org_slug or short_name = p_org_slug)
            order by slug loop
    perform suite_demo_clear(o.slug);
    v_orgs := v_orgs + 1;
    v_reach := 90 + round(_suite_rnd(o.slug || ':reach') * 420);   -- an average Sunday, first year
    -- The story tier, and whether its counts part ways early (then close) or late.
    v_story := (array['response', 'formation', 'multiplication'])[1 + floor(_suite_rnd(o.slug || ':story') * 3)::int];
    v_late  := _suite_rnd(o.slug || ':phase') < 0.5;
    v_mult  := case when v_late then array[1.0, 1.14, 1.12] else array[1.0, 0.99, 1.32] end;

    insert into activity_series (org_id, name, kind, cadence) values (o.id, 'Sunday gathering', 'gathering', 'weekly') returning id into v_sun;
    insert into activity_series (org_id, name, kind, cadence) values (o.id, 'Youth night',      'gathering', 'weekly') returning id into v_youth;
    insert into activity_series (org_id, name, kind, cadence) values (o.id, 'Small groups',     'group',     'other')  returning id into v_groups;
    insert into activity_series (org_id, name, kind, cadence) values (o.id, 'Summer camp',      'event',     'once')   returning id into v_camp;
    insert into activity_series (org_id, name, kind, cadence) values (o.id, 'Easter outreach',  'event',     'once')   returning id into v_easter;

    -- The Index each year, with a gentle stand-in where a year has too few
    -- completions to show (so counts still have a shape that year).
    v_base := null; v_prev := null;
    for y in v_y0 .. v_y loop
      v_ix := _suite_index_year(o.id, y);
      v_g := '{}'::jsonb;
      foreach t in array array['exposure', 'response', 'formation', 'multiplication'] loop
        v_tier := case when coalesce((v_ix->>'suppressed')::boolean, true) then null
                       else (v_ix->'tiers'->>t)::numeric end;
        if v_tier is null then
          v_tier := coalesce((v_prev->>t)::numeric, 3.0) + 0.04 + _suite_rnd(o.slug || y || t) * 0.08;
        end if;
        v_g := v_g || jsonb_build_object(t, v_tier);
      end loop;
      if v_base is null then v_base := v_g; end if;

      -- growth(t) = 1 + 0.9 × (this year's tier score − the first year's)
      -- So a tier that rose 0.2 on the 1–5 scale grows its counts by ~18%.
      -- Full-year targets spread over 52 Sundays; the current year simply stops at today.
      v_weeks := 52;

      -- First-time guests rise every year whatever the Index does: the built-in
      -- divergence the reflection is meant to catch.
      -- Each tier's counts follow its Index tier — except the story tier, which
      -- follows its own path for the year it parts ways.
      v_k  := y - v_y0 + 1;
      v_gr := case when v_story = 'response'       then v_mult[v_k] else 1 + 0.9 * ((v_g->>'response')::numeric       - (v_base->>'response')::numeric) end;
      v_gf := case when v_story = 'formation'      then v_mult[v_k] else 1 + 0.9 * ((v_g->>'formation')::numeric      - (v_base->>'formation')::numeric) end;
      v_gm := case when v_story = 'multiplication' then v_mult[v_k] else 1 + 0.9 * ((v_g->>'multiplication')::numeric - (v_base->>'multiplication')::numeric) end;
      v_guests    := v_reach * 0.030 * (1 + 0.28 * (y - v_y0)) * 52;
      v_commit    := v_reach * 0.11 * v_gr;
      v_recommit  := v_reach * 0.04 * v_gr;
      v_bapt      := v_reach * 0.05 * v_gf;
      v_serve     := v_reach * 0.07 * v_gf;
      v_ingroups  := v_reach * 0.48 * v_gf;
      v_leaders   := v_reach * 0.05 * v_gm;
      v_newgroups := greatest(0, v_reach * 0.012 * v_gm);

      -- Weekly gatherings: a headcount that drifts up with the Exposure tier,
      -- a summer dip, guests and responses spread exactly over the weeks.
      for w in 1 .. v_weeks loop
        v_day := make_date(y, 1, 1) + ((7 - extract(dow from make_date(y, 1, 1))::int) % 7) + (w - 1) * 7;  -- Sundays
        exit when v_day > current_date;
        v_hc := v_reach * (1 + 0.06 * (y - v_y0) + 0.5 * ((v_g->>'exposure')::numeric - (v_base->>'exposure')::numeric))
                * (1 - 0.12 * (extract(month from v_day) in (7, 8))::int)
                * (0.94 + _suite_rnd(o.slug || v_day::text) * 0.12);

        insert into activity_occurrences (series_id, occurred_on) values (v_sun, v_day) returning id into v_occ;
        if nb > 0 then
          for i in 1 .. nb loop
            insert into activity_counts (occurrence_id, measure_id, measure_version, age_band, value)
            values (v_occ, m_head, 1, v_bands[i], greatest(0, round(v_hc * v_shares[i])));
          end loop;
        else
          insert into activity_counts (occurrence_id, measure_id, measure_version, age_band, value)
          values (v_occ, m_head, 1, '', round(v_hc));
        end if;
        insert into activity_counts (occurrence_id, measure_id, measure_version, value) values
          (v_occ, m_guest,    1, _suite_share(v_guests * 0.7, w, v_weeks)),
          (v_occ, m_commit,   1, _suite_share(v_commit * 0.6, w, v_weeks)),
          (v_occ, m_recommit, 1, _suite_share(v_recommit, w, v_weeks)),
          (v_occ, m_serve,    1, _suite_share(v_serve, w, v_weeks));
        -- Baptisms on four Sundays a year.
        if w in (14, 23, 36, 49) then
          insert into activity_counts (occurrence_id, measure_id, measure_version, value)
          values (v_occ, m_bapt, 1, _suite_share(v_bapt, (case when w = 14 then 1 when w = 23 then 2 when w = 36 then 3 else 4 end), 4));
        end if;
        v_counts := v_counts + 6 + nb;

        -- Youth night, on the Friday before.
        insert into activity_occurrences (series_id, occurred_on) values (v_youth, v_day - 2) returning id into v_occ;
        if nb > 0 then
          for i in 1 .. nb loop
            insert into activity_counts (occurrence_id, measure_id, measure_version, age_band, value)
            values (v_occ, m_head, 1, v_bands[i], greatest(0, round(v_hc * 0.42 * v_shares[nb - i + 1])));
          end loop;
        else
          insert into activity_counts (occurrence_id, measure_id, measure_version, age_band, value)
          values (v_occ, m_head, 1, '', round(v_hc * 0.42));
        end if;
        insert into activity_counts (occurrence_id, measure_id, measure_version, value)
        values (v_occ, m_guest, 1, _suite_share(v_guests * 0.3, w, v_weeks));
      end loop;

      -- Events: Easter outreach (April) and summer camp (July), where the rest of the commitments fall.
      if make_date(y, 4, 12) <= current_date then
        insert into activity_occurrences (series_id, occurred_on) values (v_easter, make_date(y, 4, 12)) returning id into v_occ;
        insert into activity_counts (occurrence_id, measure_id, measure_version, value) values
          (v_occ, m_head, 1, round(v_reach * 0.9)), (v_occ, m_commit, 1, round(v_commit * 0.15));
      end if;
      if make_date(y, 7, 15) <= current_date then
        insert into activity_occurrences (series_id, occurred_on) values (v_camp, make_date(y, 7, 15)) returning id into v_occ;
        insert into activity_counts (occurrence_id, measure_id, measure_version, value) values
          (v_occ, m_head, 1, round(v_reach * 0.35)), (v_occ, m_commit, 1, round(v_commit * 0.25)),
          (v_occ, m_recommit, 1, round(v_recommit * 0.3));
      end if;

      -- Groups: a snapshot each term (Feb, Jun, Oct). Snapshots roll up as "latest".
      foreach v_day in array array[make_date(y, 2, 15), make_date(y, 6, 15), make_date(y, 10, 15)] loop
        continue when v_day > current_date;
        insert into activity_occurrences (series_id, occurred_on) values (v_groups, v_day) returning id into v_occ;
        insert into activity_counts (occurrence_id, measure_id, measure_version, value) values
          (v_occ, m_ingroups, 1, round(v_ingroups * (0.9 + 0.05 * extract(month from v_day) / 5))),
          (v_occ, m_leaders,  1, round(v_leaders)),
          (v_occ, m_newgroups, 1, _suite_share(v_newgroups, (extract(month from v_day)::int + 2) / 4, 3));
      end loop;

      -- Milestones: one about reach every year, and the story tier's change —
      -- early: the change that closed the gap (counts jump the next year);
      -- late: a change in the latest year, beside the gap it opened.
      insert into activity_milestones (org_id, happened_on, title, tier) values
        (o.id, least(current_date, make_date(y, 2, 3 + y % 20)),
         (array['Moved youth night to Fridays', 'Started a monthly bring-a-friend night', 'Began outreach at two new schools'])[1 + (y % 3)],
         'exposure');
      if not v_late and y = v_y0 + 1 then
        insert into activity_milestones (org_id, happened_on, title, tier) values
          (o.id, make_date(y, 9, 14),
           case v_story
             when 'response'  then 'Added a follow-up step after a first visit'
             when 'formation' then 'Launched a mentoring track for 18–22s'
             else                  'Started a leadership pathway for student leaders' end,
           v_story);
      elsif v_late and y = v_y and make_date(y, 3, 8) <= current_date then
        insert into activity_milestones (org_id, happened_on, title, tier) values
          (o.id, make_date(y, 3, 8),
           case v_story
             when 'response'  then 'Summer camp moved to a smaller venue'
             when 'formation' then 'Small groups merged into fewer, larger groups'
             else                  'Two experienced leaders moved away' end,
           v_story);
      end if;

      -- A written reflection on each finished year (illustrative text).
      if y < v_y then
        insert into activity_reflections (org_id, year, prompt_key, answer) values
          (o.id, y, 'open_year',
           'Illustrative answer. More guests came than ever, mostly through youth night. '
           || 'Where we gave people a clear next step, more of them stayed; where we didn''t, they drifted. '
           || 'Next year we will put the follow-up step in place before we push for more guests.');
      end if;

      v_prev := v_g;
    end loop;
  end loop;

  return jsonb_build_object('orgs', v_orgs, 'counts', v_counts, 'years', jsonb_build_array(v_y0, v_y));
end $$;
grant execute on function public.suite_demo_seed(text) to authenticated;
