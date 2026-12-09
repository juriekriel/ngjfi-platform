-- ============================================================================
-- 0068 · The Ministry Suite (Door 4): counts-only activity measurement.
--
-- A church or ministry records the totals it already counts — gatherings,
-- events, responses, groups — and dated notes on what it changed. Once a year
-- it runs the Jesus Following Index, and the Suite sets the two side by side
-- so the team can ask why the numbers moved and what changed.
--
-- Rules this migration holds:
--   1. Counts only. No table here has a column that can hold a person: no
--      name, email, birthdate or contact. Age is a band from the instrument.
--   2. Activity data never enters any Index score, benchmark or Collab view.
--      No function here writes to, or is read by, sessions / responses /
--      collab_intelligence(). The Jesus Following Index side of the reflection is read through
--      _org_dashboard_core(), so it keeps that function's min_group_n floor.
--   3. The door is closed by default. Only a platform administrator
--      (app_users.role = 'admin') gets in — until an organisation's
--      activity_suite_enabled flag is switched on, which then admits that
--      organisation's active members. Moving from secret to invited is a
--      flag, not a code change.
--   4. To anyone else the Suite does not exist: the guard raises the same
--      'not found' for a missing org and for a closed door.
--   5. Neutral names (activity_*), tier tags and age bands as data, so a new
--      cohort needs no schema change.
--
-- Default measures and their tier tags are PROPOSALS for researcher review
-- (spec: Open decisions). They are data; changing them needs no code.
-- ============================================================================

alter table public.organisations
  add column if not exists activity_suite_enabled boolean not null default false;

-- ----------------------------------------------------------------------------
-- 1. Tables. RLS on, no policies: every read and write goes through the
--    SECURITY DEFINER functions below.
-- ----------------------------------------------------------------------------
create table if not exists public.activity_measures (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid references public.organisations(id) on delete cascade, -- null = platform default
  key          text not null check (key ~ '^[a-z][a-z0-9_]{1,40}$'),
  label        text not null check (length(btrim(label)) between 1 and 60),
  section      text not null check (section in ('attendance', 'responses', 'groups')),
  tier         text check (tier in ('exposure', 'response', 'formation', 'multiplication')),
  by_age_band  boolean not null default false,
  version      int not null default 1,
  position     int not null default 100,
  active       boolean not null default true,
  created_at   timestamptz not null default now()
);
create unique index if not exists activity_measures_key
  on public.activity_measures (coalesce(org_id, '00000000-0000-0000-0000-000000000000'::uuid), key);

create table if not exists public.activity_series (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organisations(id) on delete cascade,
  name        text not null check (length(btrim(name)) between 1 and 80),
  kind        text not null check (kind in ('gathering', 'event', 'group')),
  cadence     text check (cadence is null or cadence in ('weekly', 'fortnightly', 'monthly', 'once', 'other')),
  archived    boolean not null default false,
  created_by  uuid references auth.users(id) on delete set null,
  created_at  timestamptz not null default now()
);
create index if not exists activity_series_org on public.activity_series (org_id);

create table if not exists public.activity_occurrences (
  id           uuid primary key default gen_random_uuid(),
  series_id    uuid not null references public.activity_series(id) on delete cascade,
  occurred_on  date not null,
  note         text check (note is null or length(note) <= 280),
  created_by   uuid references auth.users(id) on delete set null,
  updated_at   timestamptz not null default now(),
  unique (series_id, occurred_on)
);

create table if not exists public.activity_counts (
  occurrence_id    uuid not null references public.activity_occurrences(id) on delete cascade,
  measure_id       uuid not null references public.activity_measures(id) on delete cascade,
  measure_version  int not null,
  age_band         text not null default '' check (age_band = '' or age_band ~ '^[a-z0-9_]{1,24}$'),
  value            int not null check (value between 0 and 100000),
  entered_by       uuid references auth.users(id) on delete set null,
  entered_at       timestamptz not null default now(),
  primary key (occurrence_id, measure_id, age_band)
);

create table if not exists public.activity_milestones (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references public.organisations(id) on delete cascade,
  happened_on  date not null,
  title        text not null check (length(btrim(title)) between 1 and 120),
  note         text check (note is null or length(note) <= 500),
  tier         text check (tier in ('exposure', 'response', 'formation', 'multiplication')),
  created_by   uuid references auth.users(id) on delete set null,
  created_at   timestamptz not null default now()
);
create index if not exists activity_milestones_org on public.activity_milestones (org_id, happened_on);

create table if not exists public.activity_reflections (
  org_id      uuid not null references public.organisations(id) on delete cascade,
  year        int not null check (year between 2000 and 2100),
  prompt_key  text not null check (prompt_key ~ '^[a-z0-9_:-]{1,80}$'),
  answer      text not null check (length(answer) <= 2000),
  written_by  uuid references auth.users(id) on delete set null,
  updated_at  timestamptz not null default now(),
  primary key (org_id, year, prompt_key)
);

alter table public.activity_measures    enable row level security;
alter table public.activity_series      enable row level security;
alter table public.activity_occurrences enable row level security;
alter table public.activity_counts      enable row level security;
alter table public.activity_milestones  enable row level security;
alter table public.activity_reflections enable row level security;
revoke all on public.activity_measures, public.activity_series, public.activity_occurrences,
              public.activity_counts, public.activity_milestones, public.activity_reflections
  from anon, authenticated;

-- Platform default measures (proposals; researcher-owned).
insert into public.activity_measures (org_id, key, label, section, tier, by_age_band, position) values
  (null, 'headcount',          'Headcount',              'attendance', 'exposure',       true,  10),
  (null, 'first_time_guests',  'First-time guests',      'attendance', 'exposure',       false, 20),
  (null, 'commitments',        'First-time commitments', 'responses',  'response',       false, 30),
  (null, 'recommitments',      'Recommitments',          'responses',  'response',       false, 40),
  (null, 'baptisms',           'Baptisms',               'responses',  'formation',      false, 50),
  (null, 'started_serving',    'Started serving',        'responses',  'formation',      false, 60),
  (null, 'people_in_groups',   'People in groups',       'groups',     'formation',      false, 70),
  (null, 'group_leaders',      'Group leaders',          'groups',     'multiplication', false, 80),
  (null, 'new_groups',         'New groups started',     'groups',     'multiplication', false, 90)
on conflict do nothing;


-- ----------------------------------------------------------------------------
-- 2. The door.
-- ----------------------------------------------------------------------------
create or replace function public._suite_can_enter(p_org uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (
    my_role() = 'admin'
    or exists (
      select 1 from organisations o
        join org_members m on m.org_id = o.id
       where o.id = p_org and o.activity_suite_enabled
         and m.user_id = auth.uid() and m.status = 'active'));
$$;
revoke all on function public._suite_can_enter(uuid) from public, anon, authenticated;

-- The org's id if the caller may enter; otherwise the SAME error a missing
-- organisation gets, so a closed door is indistinguishable from no door.
create or replace function public._suite_org(p_org_slug text)
returns uuid language plpgsql stable security definer set search_path = public as $$
declare v_org uuid;
begin
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null or not _suite_can_enter(v_org) then
    raise exception 'not found';
  end if;
  return v_org;
end $$;
revoke all on function public._suite_org(text) from public, anon, authenticated;

create or replace function public._suite_admin()
returns void language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or my_role() <> 'admin' then raise exception 'not found'; end if;
end $$;
revoke all on function public._suite_admin() from public, anon, authenticated;

-- Safe for anyone to call: answers whether the door is open to the caller,
-- and says nothing else when it is not.
create or replace function public.suite_access(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v public.organisations%rowtype;
begin
  select * into v from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if not found or not _suite_can_enter(v.id) then
    return jsonb_build_object('allowed', false);
  end if;
  return jsonb_build_object(
    'allowed', true,
    'admin_preview', not v.activity_suite_enabled,
    'org', jsonb_build_object('slug', v.slug, 'short_name', v.short_name, 'name', v.name,
                              'brand_color', v.brand_color, 'logo_url', v.logo_url, 'is_demo', v.is_demo));
end $$;
grant execute on function public.suite_access(text) to anon, authenticated;


-- ----------------------------------------------------------------------------
-- 3. Admin: the build-room entrance.
-- ----------------------------------------------------------------------------
create or replace function public.suite_admin_orgs()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform _suite_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'slug', o.slug, 'short_name', o.short_name, 'name', o.name, 'is_demo', o.is_demo,
             'enabled', o.activity_suite_enabled,
             'series', (select count(*) from activity_series s where s.org_id = o.id and not s.archived),
             'last_recorded', (select max(oc.occurred_on) from activity_occurrences oc
                                 join activity_series s on s.id = oc.series_id where s.org_id = o.id))
           order by o.is_demo, o.name)
      from organisations o), '[]'::jsonb);
end $$;
grant execute on function public.suite_admin_orgs() to authenticated;

create or replace function public.suite_set_enabled(p_org_slug text, p_enabled boolean)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  perform _suite_admin();
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'not found'; end if;
  update organisations set activity_suite_enabled = coalesce(p_enabled, false) where id = v_org;
  return coalesce(p_enabled, false);
end $$;
grant execute on function public.suite_set_enabled(text, boolean) to authenticated;


-- ----------------------------------------------------------------------------
-- 4. Setup: gatherings / events / groups, and custom measures.
-- ----------------------------------------------------------------------------
create or replace function public._suite_measures(p_org uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', m.id, 'key', m.key, 'label', m.label, 'section', m.section, 'tier', m.tier,
           'by_age_band', m.by_age_band, 'custom', m.org_id is not null)
         order by m.position, m.label), '[]'::jsonb)
    from activity_measures m
   where m.active and (m.org_id is null or m.org_id = p_org);
$$;
revoke all on function public._suite_measures(uuid) from public, anon, authenticated;

create or replace function public.suite_setup(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug);
begin
  return jsonb_build_object(
    'measures', _suite_measures(v_org),
    'series', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'kind', s.kind, 'cadence', s.cadence)
                                         order by s.kind, s.name)
                          from activity_series s where s.org_id = v_org and not s.archived), '[]'::jsonb));
end $$;
grant execute on function public.suite_setup(text) to authenticated;

create or replace function public.suite_add_series(p_org_slug text, p_name text, p_kind text, p_cadence text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug); v_id uuid;
begin
  insert into activity_series (org_id, name, kind, cadence, created_by)
  values (v_org, btrim(p_name), p_kind, nullif(p_cadence, ''), auth.uid())
  returning id into v_id;
  return v_id;
end $$;
grant execute on function public.suite_add_series(text, text, text, text) to authenticated;

create or replace function public.suite_archive_series(p_org_slug text, p_series_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug);
begin
  update activity_series set archived = true where id = p_series_id and org_id = v_org;
  if not found then raise exception 'not found'; end if;
end $$;
grant execute on function public.suite_archive_series(text, uuid) to authenticated;

create or replace function public.suite_add_measure(
  p_org_slug text, p_label text, p_section text, p_tier text default null, p_by_age_band boolean default false
) returns uuid language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug); v_key text; v_id uuid;
begin
  v_key := 'c_' || left(regexp_replace(lower(btrim(coalesce(p_label, ''))), '[^a-z0-9]+', '_', 'g'), 30);
  v_key := regexp_replace(v_key, '_+$', '');
  if v_key !~ '^[a-z][a-z0-9_]{1,40}$' then raise exception 'give the measure a name with letters or numbers'; end if;
  insert into activity_measures (org_id, key, label, section, tier, by_age_band, position)
  values (v_org, v_key, btrim(p_label), p_section, nullif(p_tier, ''), coalesce(p_by_age_band, false), 500)
  returning id into v_id;
  return v_id;
exception when unique_violation then
  raise exception 'a measure with that name already exists';
end $$;
grant execute on function public.suite_add_measure(text, text, text, text, boolean) to authenticated;


-- ----------------------------------------------------------------------------
-- 5. Recording counts.
--    p_counts: [{"measure": "<key>", "age_band": "13_17" | "", "value": 64}, …]
--    The whole occurrence is replaced, so a correction is the same call.
-- ----------------------------------------------------------------------------
create or replace function public.suite_record(
  p_org_slug text, p_series_id uuid, p_date date, p_counts jsonb, p_note text default null
) returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_org uuid := _suite_org(p_org_slug);
  v_occ uuid; c jsonb; v_m activity_measures%rowtype; v_val int; v_band text; v_n int := 0;
begin
  if not exists (select 1 from activity_series where id = p_series_id and org_id = v_org and not archived) then
    raise exception 'not found';
  end if;
  if p_date is null or p_date > current_date + 1 or p_date < date '2000-01-01' then
    raise exception 'pick a date that has happened';
  end if;
  if jsonb_typeof(coalesce(p_counts, '[]'::jsonb)) <> 'array' then raise exception 'counts must be a list'; end if;

  insert into activity_occurrences (series_id, occurred_on, note, created_by)
  values (p_series_id, p_date, nullif(btrim(coalesce(p_note, '')), ''), auth.uid())
  on conflict (series_id, occurred_on)
    do update set note = excluded.note, updated_at = now()
  returning id into v_occ;

  delete from activity_counts where occurrence_id = v_occ;

  for c in select * from jsonb_array_elements(coalesce(p_counts, '[]'::jsonb)) loop
    select * into v_m from activity_measures
     where key = c->>'measure' and active and (org_id is null or org_id = v_org)
     order by org_id nulls last limit 1;
    if not found then raise exception 'unknown measure %', c->>'measure'; end if;
    begin
      v_val := (c->>'value')::int;
    exception when others then
      raise exception 'counts must be whole numbers';
    end;
    if v_val is null then continue; end if;
    v_band := coalesce(c->>'age_band', '');
    if v_band <> '' and not v_m.by_age_band then v_band := ''; end if;
    insert into activity_counts (occurrence_id, measure_id, measure_version, age_band, value, entered_by)
    values (v_occ, v_m.id, v_m.version, v_band, v_val, auth.uid())
    on conflict (occurrence_id, measure_id, age_band) do update set value = excluded.value, entered_at = now();
    v_n := v_n + 1;
  end loop;

  return jsonb_build_object('occurrence_id', v_occ, 'counts', v_n);
end $$;
grant execute on function public.suite_record(text, uuid, date, jsonb, text) to authenticated;

-- What was recorded for one meeting, to edit it.
create or replace function public.suite_occurrence(p_org_slug text, p_series_id uuid, p_date date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug); v_occ activity_occurrences%rowtype;
begin
  select oc.* into v_occ from activity_occurrences oc join activity_series s on s.id = oc.series_id
   where oc.series_id = p_series_id and oc.occurred_on = p_date and s.org_id = v_org;
  if not found then return jsonb_build_object('exists', false); end if;
  return jsonb_build_object(
    'exists', true, 'note', v_occ.note,
    'counts', coalesce((select jsonb_agg(jsonb_build_object('measure', m.key, 'age_band', c.age_band, 'value', c.value))
                          from activity_counts c join activity_measures m on m.id = c.measure_id
                         where c.occurrence_id = v_occ.id), '[]'::jsonb));
end $$;
grant execute on function public.suite_occurrence(text, uuid, date) to authenticated;


-- ----------------------------------------------------------------------------
-- 6. Milestones and reflections.
-- ----------------------------------------------------------------------------
create or replace function public.suite_add_milestone(
  p_org_slug text, p_date date, p_title text, p_note text default null, p_tier text default null
) returns uuid language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug); v_id uuid;
begin
  insert into activity_milestones (org_id, happened_on, title, note, tier, created_by)
  values (v_org, p_date, btrim(p_title), nullif(btrim(coalesce(p_note, '')), ''), nullif(p_tier, ''), auth.uid())
  returning id into v_id;
  return v_id;
end $$;
grant execute on function public.suite_add_milestone(text, date, text, text, text) to authenticated;

create or replace function public.suite_delete_milestone(p_org_slug text, p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug);
begin
  delete from activity_milestones where id = p_id and org_id = v_org;
end $$;
grant execute on function public.suite_delete_milestone(text, uuid) to authenticated;

create or replace function public.suite_save_reflection(p_org_slug text, p_year int, p_prompt_key text, p_answer text)
returns void language plpgsql security definer set search_path = public as $$
declare v_org uuid := _suite_org(p_org_slug);
begin
  if btrim(coalesce(p_answer, '')) = '' then
    delete from activity_reflections where org_id = v_org and year = p_year and prompt_key = p_prompt_key;
    return;
  end if;
  insert into activity_reflections (org_id, year, prompt_key, answer, written_by)
  values (v_org, p_year, p_prompt_key, btrim(p_answer), auth.uid())
  on conflict (org_id, year, prompt_key)
    do update set answer = excluded.answer, written_by = excluded.written_by, updated_at = now();
end $$;
grant execute on function public.suite_save_reflection(text, int, text, text) to authenticated;


-- ----------------------------------------------------------------------------
-- 7. Reading: one year, with the year before beside it.
--    Totals per measure; average weekly headcount across gatherings; a weekly
--    headcount series; milestones; recent meetings; and the Jesus Following Index for the same
--    calendar years through _org_dashboard_core (its min_group_n floor holds).
-- ----------------------------------------------------------------------------
create or replace function public._suite_year(p_org uuid, p_year int)
returns jsonb language sql stable security definer set search_path = public as $$
  with occ as (
    select oc.id, oc.occurred_on, s.kind
      from activity_occurrences oc join activity_series s on s.id = oc.series_id
     where s.org_id = p_org and extract(year from oc.occurred_on) = p_year
  ),
  totals as (
    select m.key, sum(c.value)::bigint as total
      from activity_counts c join occ on occ.id = c.occurrence_id
      join activity_measures m on m.id = c.measure_id
     group by m.key
  ),
  weekly as (
    select date_trunc('week', occ.occurred_on)::date as wk, sum(c.value)::bigint as headcount
      from activity_counts c join occ on occ.id = c.occurrence_id
      join activity_measures m on m.id = c.measure_id
     where m.key = 'headcount' and occ.kind = 'gathering'
     group by 1
  )
  select jsonb_build_object(
    'year', p_year,
    'meetings', (select count(*) from occ),
    'totals', coalesce((select jsonb_object_agg(key, total) from totals), '{}'::jsonb),
    'avg_weekly_headcount', (select round(avg(headcount))::int from weekly),
    'weeks_recorded', (select count(*) from weekly),
    'weekly', coalesce((select jsonb_agg(jsonb_build_object('week', wk, 'headcount', headcount) order by wk) from weekly), '[]'::jsonb));
$$;
revoke all on function public._suite_year(uuid, int) from public, anon, authenticated;

create or replace function public._suite_index_year(p_org uuid, p_year int)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  v := _org_dashboard_core(p_org, make_date(p_year, 1, 1), make_date(p_year, 12, 31));
  -- Only what the Suite shows; never items, never anything per respondent.
  return jsonb_build_object(
    'n', v->'n', 'suppressed', v->'suppressed', 'min_group_n', v->'min_group_n',
    'index', v->'index', 'tiers', coalesce(v->'tiers', '{}'::jsonb));
end $$;
revoke all on function public._suite_index_year(uuid, int) from public, anon, authenticated;

create or replace function public.suite_overview(p_org_slug text, p_year int default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_org uuid := _suite_org(p_org_slug);
  v_year int := coalesce(p_year, extract(year from current_date)::int);
begin
  return jsonb_build_object(
    'year', v_year,
    'measures', _suite_measures(v_org),
    'this', _suite_year(v_org, v_year),
    'prior', _suite_year(v_org, v_year - 1),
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
