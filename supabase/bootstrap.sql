-- ============================================================================
-- The Jesus Following Index — full schema bootstrap
--
-- GENERATED FILE. Do not edit: change a migration and re-run
--   node scripts/build-bootstrap.mjs
--
-- Stands up a complete, empty database in one paste. Run it in a new Supabase
-- project's SQL editor, top to bottom, then:
--
--   1.  npm run db:seed            loads the current instrument version + the demo organisation
--   2.  select public.data_space_report();
--                                  verify the live space is empty before you
--                                  point anything real at it
--
-- Demo data is OPTIONAL and is deliberately NOT included here. The synthetic
-- seed files under supabase/ are run separately, and only against a database
-- that is meant to serve the sandbox. A database intended solely for live data
-- should never have them run against it — that is the cleanest separation
-- available, and it costs nothing.
--
-- Migrations included, in order:
--   0001_schema.sql
--   0002_rpcs.sql
--   0003_analytics.sql
--   0004_demo_flag.sql
--   0005_analytics_plus.sql
--   0006_demo_dashboard.sql
--   0007_branching_and_session_context.sql
--   0008_waitlist_and_access.sql
--   0009_data_spaces.sql
--   0010_roles_and_short_names.sql
--   0011_path_based_short_names.sql
--   0012_admin_worklist.sql
--   0013_networks.sql
--   0014_waves_and_survey_setup.sql
--   0015_fix_intelligence_data_contract.sql
--   0016_org_activation_status.sql
--   0017_org_benchmark_comparison.sql
--   0018_regional_map_layer.sql
--   0019_privacy_and_metadata_compliance.sql
--   0020_country_critical_mass_tier.sql
--   0021_insight_layer_reporting.sql
--   0022_worklist_country_source.sql
--   0023_reconcile_demo_dashboard.sql
--   0024_schema_migrations_ledger.sql
--   0025_reinstate_gender_and_city.sql
--   0026_exploration_index.sql
--   0027_fix_start_session_overload.sql
--   0028_distribution_links_and_admin_console.sql
--   0029_score_scale_1_to_5.sql
--   0030_platform_totals_seasons_consulting.sql
--   0031_my_context_add_slug.sql
--   0032_collab_overview.sql
--   0033_rooms_scoring_and_consulting_requests.sql
--   0034_onboarding.sql
--   0035_instrument_change_requests.sql
--   0036_public_campaign_fix_and_org_settings.sql
--   0037_org_logo_uploads.sql
--   0038_test_links_and_response_deletion.sql
--   0039_module_insights_and_instrument_adoption.sql
--   0040_single_instrument_no_core_only.sql
--   0041_collab_insights_and_export.sql
--   0042_pilot_safeguards.sql
--   0043_org_team_tiers.sql
--   0044_one_link_and_survey_versions.sql
--   0045_instrument_lock.sql
--   0046_view_only_share_links.sql
--   0047_non_followers_counted_scored_apart.sql
--   0048_collection_lock.sql
--   0049_readiness_advisory_consent.sql
--   0050_two_stage_retention.sql
--   0051_readiness_signoffs.sql
--   0052_breakdown_and_completion.sql
--   0053_two_level_consent.sql
--   0054_dashboard_panels_and_survey_messages.sql
--   0055_setup_call_follow_up.sql
--   0056_dashboard_tour_and_admin_comms.sql
--   0057_see_a_demo_short_name.sql
--   0058_consent_reference_all_countries.sql
--   0059_adopt_dropping_unscored.sql
--   0060_admin_platform_controls.sql
--   0061_reserve_pitch_short_name.sql
--   0062_waitlist_notify_guard.sql
--   0063_comms_stages.sql
--   0064_launch_settings.sql
--   0065_unlock_collection.sql
--   0066_rename_jesus_following_index.sql
--   0067_us_spelling_and_collab_name.sql
--   0068_activity_suite.sql
--   0069_suite_rollups_years_demo.sql
--   0070_consent_per_country.sql
--   0071_launch_plans.sql
--   0072_suite_reference_demo.sql
-- ============================================================================


-- ─── 0001_schema.sql ───────────────────────────────────────────────────

-- ============================================================================
-- NGJFI platform — core schema (migration 0001)
-- Multi-tenant, privacy-first. Respondents are ANONYMOUS (no PII, no auth).
-- Org admins / facilitators authenticate (see 0002 for auth + domain verify).
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Organisations (ministries / churches / networks)
-- ----------------------------------------------------------------------------
create table if not exists public.organisations (
  id              uuid primary key default gen_random_uuid(),
  slug            text unique not null,                 -- used in the URL: /sunrise
  name            text not null,
  logo_url        text,
  brand_color     text default '#e0742f',
  region          text,                                 -- one of the 11 NXT Move regions
  country         text,
  website_domain  text,                                 -- e.g. 'onehope.org' (apex, lowercased)
  membership_tier text not null default 'external'
                    check (membership_tier in ('collab_member','external')),
  verified        boolean not null default false,       -- set true once a website-domain email is confirmed
  consent_model   text,
  created_at      timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- Auth: profile mirror of auth.users + org membership/roles
-- ----------------------------------------------------------------------------
create table if not exists public.app_users (
  id         uuid primary key references auth.users(id) on delete cascade,
  email      text,
  full_name  text,
  created_at timestamptz not null default now()
);

create table if not exists public.org_members (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organisations(id) on delete cascade,
  user_id    uuid not null references public.app_users(id) on delete cascade,
  role       text not null default 'org_admin'
               check (role in ('org_admin','facilitator','collab_admin','researcher','super_admin')),
  status     text not null default 'active',
  created_at timestamptz not null default now(),
  unique (org_id, user_id)
);

-- ----------------------------------------------------------------------------
-- Instrument (versioned config) + expanded items for tagging/queries
-- ----------------------------------------------------------------------------
create table if not exists public.instrument_versions (
  id              uuid primary key default gen_random_uuid(),
  version         text unique not null,                 -- 'v0'
  scoring_version text not null default 'v0.1.0',
  status          text not null default 'draft'
                    check (status in ('draft','active','archived')),
  definition      jsonb,                                -- full instrument JSON (source of item text/options/i18n)
  created_at      timestamptz not null default now()
);

create table if not exists public.items (
  id                    uuid primary key default gen_random_uuid(),
  instrument_version_id uuid not null references public.instrument_versions(id) on delete cascade,
  key                   text not null,
  question_domain       text not null,                  -- follow|mission|world|screener|journey|demographic
  tier                  text not null,                  -- exposure|response|formation|multiplication|na
  type                  text not null,                  -- likert_5|yes_no|frequency|single_select|multi_select|screener
  scored                boolean not null default true,
  reverse_scored        boolean not null default false,
  scale                 jsonb,                          -- e.g. {"points":4}
  ord                   int,
  unique (instrument_version_id, key)
);

-- ----------------------------------------------------------------------------
-- Campaigns / survey instances (per org)
-- ----------------------------------------------------------------------------
create table if not exists public.campaigns (
  id                    uuid primary key default gen_random_uuid(),
  org_id                uuid not null references public.organisations(id) on delete cascade,
  slug                  text not null default 'default',
  instrument_version_id uuid not null references public.instrument_versions(id),
  scoring_version       text not null default 'v0.1.0',
  source_label          text,
  locale                text not null default 'en',
  active                boolean not null default true,
  created_at            timestamptz not null default now(),
  unique (org_id, slug)
);

-- ----------------------------------------------------------------------------
-- Respondent sessions (ANONYMOUS — NO PII) + responses
-- ----------------------------------------------------------------------------
create table if not exists public.sessions (
  id          uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  age_band    text,                                     -- band, never a birthdate
  gender      text,
  country     text,
  city        text,                                     -- optional, coarse
  locale      text not null default 'en',
  consent     jsonb,                                    -- consent flags (incl. parental for 13–17)
  completed   boolean not null default false,
  created_at  timestamptz not null default now()
  -- deliberately: no name, no email, no precise location, no IP
);

create table if not exists public.responses (
  id              uuid primary key default gen_random_uuid(),
  session_id      uuid not null references public.sessions(id) on delete cascade,
  item_id         uuid references public.items(id),
  item_key        text not null,
  raw_value       jsonb,
  normalized      numeric,                              -- 0..100, or null for diagnostic/invalid
  tier            text,
  question_domain text,
  created_at      timestamptz not null default now(),
  unique (session_id, item_id)
);

-- ----------------------------------------------------------------------------
-- Derived scores + geography benchmarks (critical-mass gated)
-- ----------------------------------------------------------------------------
create table if not exists public.scores (
  id              uuid primary key default gen_random_uuid(),
  scope           text not null,                        -- session|org|campaign|country|region|global
  org_id          uuid references public.organisations(id) on delete cascade,
  campaign_id     uuid references public.campaigns(id) on delete cascade,
  geography       text,
  index_score     numeric,
  tier_scores     jsonb,
  domain_scores   jsonb,
  matrix          jsonb,
  scoring_version text,
  n               int,
  period          text,
  created_at      timestamptz not null default now()
);

create table if not exists public.benchmarks (
  id          uuid primary key default gen_random_uuid(),
  geography   text not null,
  period      text not null,
  aggregates  jsonb,
  n           int not null default 0,
  gate_passed boolean not null default false,           -- true once n >= critical mass
  created_at  timestamptz not null default now(),
  unique (geography, period)
);

-- ----------------------------------------------------------------------------
-- Indexes
-- ----------------------------------------------------------------------------
create index if not exists idx_items_iv         on public.items(instrument_version_id);
create index if not exists idx_campaigns_org    on public.campaigns(org_id);
create index if not exists idx_sessions_campaign on public.sessions(campaign_id);
create index if not exists idx_responses_session on public.responses(session_id);
create index if not exists idx_responses_item    on public.responses(item_id);
create index if not exists idx_org_members_user  on public.org_members(user_id);
create index if not exists idx_org_members_org   on public.org_members(org_id);

-- ----------------------------------------------------------------------------
-- New-auth-user trigger: mirror auth.users into app_users
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.app_users (id, email)
  values (new.id, new.email)
  on conflict (id) do update set email = excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- Row Level Security
-- ============================================================================
alter table public.organisations      enable row level security;
alter table public.app_users          enable row level security;
alter table public.org_members        enable row level security;
alter table public.instrument_versions enable row level security;
alter table public.items              enable row level security;
alter table public.campaigns          enable row level security;
alter table public.sessions           enable row level security;
alter table public.responses          enable row level security;
alter table public.scores             enable row level security;
alter table public.benchmarks         enable row level security;

-- Public (anon + authenticated) READ for the survey to render:
create policy "orgs are publicly readable"
  on public.organisations for select to anon, authenticated using (true);

create policy "active instrument versions readable"
  on public.instrument_versions for select to anon, authenticated using (true);

create policy "items readable"
  on public.items for select to anon, authenticated using (true);

create policy "active campaigns readable"
  on public.campaigns for select to anon, authenticated using (active = true);

create policy "passed benchmarks readable"
  on public.benchmarks for select to anon, authenticated using (gate_passed = true);

-- Authenticated users manage their own profile:
create policy "users read own profile"
  on public.app_users for select to authenticated using (id = auth.uid());
create policy "users update own profile"
  on public.app_users for update to authenticated using (id = auth.uid());

-- Members can see their own memberships:
create policy "members read own memberships"
  on public.org_members for select to authenticated using (user_id = auth.uid());

-- Org admins can update their own org's branding:
create policy "org admins update their org"
  on public.organisations for update to authenticated
  using (exists (
    select 1 from public.org_members m
    where m.org_id = organisations.id and m.user_id = auth.uid()
      and m.role in ('org_admin','collab_admin','super_admin') and m.status = 'active'
  ));

-- NOTE: sessions, responses, and scores have NO anon/authenticated policies on
-- purpose. All writes happen through SECURITY DEFINER RPCs (migration 0002),
-- and orgs only ever read AGGREGATES via the org_dashboard() RPC — never rows.


-- ─── 0002_rpcs.sql ─────────────────────────────────────────────────────

-- ============================================================================
-- NGJFI platform — functions & RPCs (migration 0002)
--  * ngjfi_normalize      : 0–100 normalisation, mirrors src/lib/scoring.ts
--  * start_session/save_response/finish_session : anonymous respondent writes
--  * join_org_by_domain   : ministry verification by website-domain email match
--  * org_dashboard        : aggregates only, membership-gated (never raw rows)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Normalisation (kept in lockstep with the TypeScript engine)
-- ----------------------------------------------------------------------------
create or replace function public.ngjfi_normalize(
  p_type text, p_scored boolean, p_reverse boolean, p_scale jsonb, p_raw jsonb
) returns numeric
language plpgsql immutable as $$
declare base numeric; v numeric; points int; s text;
begin
  if not p_scored or p_raw is null then return null; end if;

  if p_type = 'likert_5' then
    begin v := (p_raw #>> '{}')::numeric; exception when others then return null; end;
    if v is null or v < 1 or v > 5 then return null; end if;
    base := ((v - 1) / 4.0) * 100;

  elsif p_type = 'yes_no' then
    s := lower(trim(both '"' from p_raw::text));
    if s in ('true','1','yes') then base := 100;
    elsif s in ('false','0','no') then base := 0;
    else return null; end if;

  elsif p_type = 'frequency' then
    points := coalesce((p_scale ->> 'points')::int, 4);
    if points < 2 then return null; end if;
    begin v := (p_raw #>> '{}')::numeric; exception when others then return null; end;
    if v is null or v < 0 or v > points - 1 or v <> floor(v) then return null; end if;
    base := (v / (points - 1)) * 100;

  else
    return null; -- single_select / multi_select / screener are diagnostic
  end if;

  if p_reverse then base := 100 - base; end if;
  return round(base, 4);
end;
$$;

-- ----------------------------------------------------------------------------
-- Anonymous respondent writes (SECURITY DEFINER; validated; no PII)
-- ----------------------------------------------------------------------------
create or replace function public.start_session(
  p_campaign_id uuid,
  p_age_band text default null,
  p_gender   text default null,
  p_country  text default null,
  p_city     text default null,
  p_locale   text default 'en',
  p_consent  jsonb default '{}'::jsonb
) returns uuid
language plpgsql security definer set search_path = public as $$
declare new_id uuid;
begin
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;
  insert into sessions (campaign_id, age_band, gender, country, city, locale, consent)
  values (p_campaign_id, p_age_band, p_gender, p_country, p_city,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb))
  returning id into new_id;
  return new_id;
end;
$$;

create or replace function public.save_response(
  p_session_id uuid, p_item_key text, p_raw jsonb
) returns void
language plpgsql security definer set search_path = public as $$
declare v_item public.items%rowtype; v_iv uuid; v_norm numeric;
begin
  select c.instrument_version_id into v_iv
  from sessions s join campaigns c on c.id = s.campaign_id
  where s.id = p_session_id;
  if v_iv is null then raise exception 'session not found'; end if;

  select * into v_item from items where instrument_version_id = v_iv and key = p_item_key;
  if not found then raise exception 'unknown item %', p_item_key; end if;

  v_norm := public.ngjfi_normalize(v_item.type, v_item.scored, v_item.reverse_scored, v_item.scale, p_raw);

  insert into responses (session_id, item_id, item_key, raw_value, normalized, tier, question_domain)
  values (p_session_id, v_item.id, p_item_key, p_raw, v_norm, v_item.tier, v_item.question_domain)
  on conflict (session_id, item_id)
    do update set raw_value = excluded.raw_value, normalized = excluded.normalized;
end;
$$;

create or replace function public.finish_session(p_session_id uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  update sessions set completed = true where id = p_session_id;
end;
$$;

-- ----------------------------------------------------------------------------
-- Ministry verification: claim/join an org using a confirmed website-domain email
--  (the email is already confirmed by Supabase Auth; here we match its domain)
-- ----------------------------------------------------------------------------
create or replace function public.join_org_by_domain(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_email_domain text;
  v_org public.organisations%rowtype;
begin
  if v_uid is null then raise exception 'authentication required'; end if;
  select email into v_email from auth.users where id = v_uid;
  if v_email is null then raise exception 'no email on account'; end if;
  v_email_domain := lower(split_part(v_email, '@', 2));

  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_org.website_domain is null then raise exception 'organisation has no website domain set'; end if;

  -- accept exact match or a subdomain of the ministry's domain
  if lower(v_org.website_domain) <> v_email_domain
     and v_email_domain not like ('%.' || lower(v_org.website_domain)) then
    return jsonb_build_object(
      'ok', false, 'reason', 'email_domain_mismatch',
      'email_domain', v_email_domain, 'expected', lower(v_org.website_domain));
  end if;

  insert into app_users (id, email) values (v_uid, v_email)
    on conflict (id) do update set email = excluded.email;

  insert into org_members (org_id, user_id, role)
  values (v_org.id, v_uid, 'org_admin')
  on conflict (org_id, user_id) do nothing;

  update organisations set verified = true where id = v_org.id;

  return jsonb_build_object('ok', true, 'org_id', v_org.id, 'role', 'org_admin');
end;
$$;

-- ----------------------------------------------------------------------------
-- Org dashboard: AGGREGATES ONLY, membership-gated. Never returns raw responses.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_tiers jsonb; v_domains jsonb; v_index numeric; v_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m
    where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select
    (select count(*) from r),
    (select jsonb_object_agg(tier, m) from
        (select tier, round(avg(normalized),1) as m from r group by tier) t),
    (select jsonb_object_agg(question_domain, m) from
        (select question_domain, round(avg(normalized),1) as m from r group by question_domain) d)
  into v_n, v_tiers, v_domains;

  select round(avg(value::numeric),1) into v_index
  from jsonb_each_text(coalesce(v_tiers, '{}'::jsonb))
  where key in ('exposure','response','formation','multiplication');

  return jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', coalesce(v_n, 0),
    'index', v_index,
    'tiers', coalesce(v_tiers, '{}'::jsonb),
    'domains', coalesce(v_domains, '{}'::jsonb)
  );
end;
$$;

-- ----------------------------------------------------------------------------
-- Grants
-- ----------------------------------------------------------------------------
grant execute on function public.start_session(uuid,text,text,text,text,text,jsonb) to anon, authenticated;
grant execute on function public.save_response(uuid,text,jsonb) to anon, authenticated;
grant execute on function public.finish_session(uuid) to anon, authenticated;
grant execute on function public.join_org_by_domain(text) to authenticated;
grant execute on function public.org_dashboard(text) to authenticated;


-- ─── 0003_analytics.sql ────────────────────────────────────────────────

-- ============================================================================
-- NGJFI platform — analytics RPCs (migration 0003)
--   * collab_intelligence(): aggregate cross-org picture (anon-readable; aggregates only)
--   * org_dashboard(): extended with 3x4 matrix + per-item means (membership-gated)
-- ============================================================================

create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s     on s.id = rsp.session_id
    join campaigns c    on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
  )
  select jsonb_build_object(
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from
                 (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from
                 (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m
                       from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band) a),
    'regions', (select jsonb_agg(jsonb_build_object('region', region, 'index', m, 'responses', n)
                          order by m desc) from
                 (select region, round(avg(normalized),1) m, count(distinct sid) n
                    from r where region is not null group by region) g)
  ) into result;
  return coalesce(result, '{}'::jsonb);
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Extended org dashboard (aggregates only, membership-gated)
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m
    where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', (select count(*) from r),
    'tiers',   (select jsonb_object_agg(tier, m) from
                 (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from
                 (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m
                       from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object(
                          'key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(*) n
                    from r group by item_key, question_domain, tier) z)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));

  return result;
end;
$$;

grant execute on function public.org_dashboard(text) to authenticated;


-- ─── 0004_demo_flag.sql ────────────────────────────────────────────────

-- ============================================================================
-- NGJFI platform — demo flag (migration 0004)
-- Marks synthetic/demo organisations so ALL demo data can be removed in one
-- command before official testing (see supabase/delete_demo_data.sql).
-- ============================================================================

alter table public.organisations
  add column if not exists is_demo boolean not null default false;

-- flag the earlier seed/demo orgs too, so teardown removes everything synthetic
update public.organisations set is_demo = true
where slug in ('sunrise','grace-cdmx','lighthouse-mnl','anchor-nairobi','cityreach-london','demo');


-- ─── 0005_analytics_plus.sql ───────────────────────────────────────────

-- ============================================================================
-- NGJFI platform — analytics extensions (migration 0005)
--   collab_intelligence(): + trend (by year), + findings (corr/quartiles), + countries (for the map)
--   org_dashboard(): + trend (index by year)
-- ============================================================================

create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                    where tier = 'multiplication' and age_band is not null group by age_band) a),
    'regions', (select jsonb_agg(jsonb_build_object('region', region, 'index', m, 'responses', n) order by m desc) from
                 (select region, round(avg(normalized),1) m, count(distinct sid) n from r where region is not null group by region) g),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;
  return coalesce(result, '{}'::jsonb);
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', (select count(*) from r),
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(*) n
                    from r group by item_key, question_domain, tier) z),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));
  return result;
end;
$$;

grant execute on function public.org_dashboard(text) to authenticated;


-- ─── 0006_demo_dashboard.sql ───────────────────────────────────────────

-- ============================================================================
-- NGJFI platform — public demo dashboard (migration 0006)
--
-- The prototype at jfindx.org has to be walkable end-to-end with no sign-in.
-- `org_dashboard` stays exactly as it is: membership-gated, for real ministries.
-- This adds a sibling that returns the SAME aggregate shape but ONLY for
-- organisations flagged `is_demo = true`, and grants it to `anon`.
--
-- Safety properties:
--   * hard-fails on any org where is_demo is false — no real ministry can leak
--     through this path, now or after real data lands;
--   * returns aggregates only (means and counts), never a raw response row;
--   * carries `demo: true` in the payload so the UI must label it;
--   * neutralised by supabase/delete_demo_data.sql teardown, since that deletes
--     the demo orgs this function is restricted to.
-- ============================================================================

create or replace function public.org_dashboard_demo(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_org public.organisations%rowtype; result jsonb;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if not coalesce(v_org.is_demo, false) then
    raise exception 'demo preview is only available for demo organisations';
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'demo', true,
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', (select count(*) from r),
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(*) n
                    from r group by item_key, question_domain, tier) z),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));
  return result;
end;
$$;

grant execute on function public.org_dashboard_demo(text) to anon, authenticated;

-- Convenience for the prototype landing: which orgs can be previewed publicly.
create or replace function public.demo_orgs()
returns jsonb
language sql security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('slug', slug, 'name', name) order by name), '[]'::jsonb)
  from organisations where is_demo = true;
$$;

grant execute on function public.demo_orgs() to anon, authenticated;


-- ─── 0007_branching_and_session_context.sql ────────────────────────────

-- ============================================================================
-- NGJFI platform — branching support + session context (migration 0007)
--
-- Two respondent-side RPCs the adaptive survey needs, plus the v1 instrument
-- switchover. Both are anonymous-callable for the same reason save_response is:
-- respondents never authenticate.
--
--   set_session_context  fixes the bug where age_band was asked as question 1
--                        but never written to sessions, leaving the Collab
--                        Intelligence "multiplication by age" breakdown empty
--                        for every real respondent (it read sessions.age_band,
--                        which only the seeded demo rows ever populated).
--
--   delete_response      lets the survey withdraw an answer when the respondent
--                        goes back and changes something that closes a branch
--                        they had already walked. Without it, a session could
--                        hold answers to questions the instrument's own rules
--                        say were never asked.
--
-- On skipped items: nothing is stored. Per the decision of 5 Aug 2026, a skipped
-- item is "not asked", NOT a structural zero — tier means are computed only over
-- respondents who reached that tier. Absence stays fully explainable because
-- `show_if` is a pure function of the instrument version plus the stored answers,
-- and responses bind to their instrument version. Note the consequence for
-- reading the dashboards: Formation and Multiplication scores now describe the
-- people who got that far, not the whole sample, so the journey funnel must be
-- read alongside the response counts at each tier rather than on its own.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Write an allow-listed demographic field onto the anonymous session.
-- The allow-list is the whole point: it keeps this from becoming a generic
-- "write any column" hole in a table that must never hold identifying data.
-- ----------------------------------------------------------------------------
create or replace function public.set_session_context(
  p_session_id uuid, p_field text, p_value text
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;

  if p_field not in ('age_band', 'gender', 'country', 'city') then
    raise exception 'field % is not settable from the survey', p_field;
  end if;

  -- Bounded: these are bands and coarse place names, never free text.
  if p_value is not null and length(p_value) > 64 then
    raise exception 'value too long for %', p_field;
  end if;

  if    p_field = 'age_band' then update sessions set age_band = p_value where id = p_session_id;
  elsif p_field = 'gender'   then update sessions set gender   = p_value where id = p_session_id;
  elsif p_field = 'country'  then update sessions set country  = p_value where id = p_session_id;
  elsif p_field = 'city'     then update sessions set city     = p_value where id = p_session_id;
  end if;
end;
$$;

grant execute on function public.set_session_context(uuid, text, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Withdraw a single answer from an in-progress session.
-- Scoped to one session and one item; a respondent can only ever affect the
-- session id they are holding, exactly as with save_response.
-- ----------------------------------------------------------------------------
create or replace function public.delete_response(
  p_session_id uuid, p_item_key text
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;
  delete from responses where session_id = p_session_id and item_key = p_item_key;
end;
$$;

grant execute on function public.delete_response(uuid, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Guard the free-text item. `who_is_jesus` is the only open-ended question in
-- the instrument and the only route by which identifying text could reach a
-- database designed to hold none. The UI caps length and warns the respondent;
-- this enforces the cap server-side so a crafted client cannot bypass it.
-- Moderation/redaction before any pilot is still an open operational item.
-- ----------------------------------------------------------------------------
create or replace function public.enforce_open_text_limit()
returns trigger
language plpgsql set search_path = public as $$
begin
  if jsonb_typeof(new.raw_value) = 'string'
     and length(new.raw_value #>> '{}') > 1000 then
    raise exception 'free-text answer exceeds the permitted length';
  end if;
  return new;
end;
$$;

drop trigger if exists responses_open_text_limit on public.responses;
create trigger responses_open_text_limit
  before insert or update on public.responses
  for each row execute function public.enforce_open_text_limit();

-- ----------------------------------------------------------------------------
-- Let a campaign field the NGC12 core on its own.
--
-- The design constraint from the working sessions is "1 question is best, 12 can
-- be done, 20 is the max". The full v1 instrument is 25 items, which is right for
-- a benchmark wave but too long for a camp queue or a conference floor. Rather
-- than cut real signal out of the instrument, a campaign chooses which set it
-- fields: 'core' runs only the twelve items flagged `core` in the JSON.
-- ----------------------------------------------------------------------------
alter table public.campaigns
  add column if not exists item_set text not null default 'full'
    check (item_set in ('full', 'core'));

comment on column public.campaigns.item_set is
  'full = every item in the instrument version; core = the NGC12 only (~2 minutes).';

-- ----------------------------------------------------------------------------
-- Instrument v1 becomes the active version; v0 is archived, not deleted, so
-- responses already bound to it stay interpretable ("never lock the instrument").
-- The v1 rows themselves are loaded by `npm run db:seed`, which reads the
-- canonical JSON — schema here, content there.
-- ----------------------------------------------------------------------------
update public.instrument_versions set status = 'archived' where version = 'v0';


-- ─── 0008_waitlist_and_access.sql ──────────────────────────────────────

-- ============================================================================
-- The Jesus Index — pre-rollout list + early-access requests (migration 0008)
--
-- THE SEPARATION THAT MATTERS
-- These tables hold real adult contact details, by design: a name-bearing email
-- address is the whole point of a waitlist. Respondent data holds none, also by
-- design. The two must never become joinable.
--
-- So: no foreign key, no shared identifier, and no view anywhere that puts a
-- waitlist row and a session row in the same result set. If a future feature
-- seems to need that join, the feature is wrong. Respondents stay anonymous —
-- that is not a setting, it is the architecture.
--
-- Writes go through SECURITY DEFINER RPCs granted to `anon`, exactly as
-- start_session/save_response do. There is deliberately no anon SELECT policy
-- on either table: the public can add themselves and can never read the list.
-- ============================================================================

create extension if not exists citext;

-- ----------------------------------------------------------------------------
-- Cohorts. Named neutrally on purpose — nothing here assumes "next gen", so an
-- adults or children cohort drops in without a schema change.
-- ----------------------------------------------------------------------------
create table if not exists public.cohorts (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,                    -- 'Argentina · Cohort 1'
  country     text,
  opens_note  text,                             -- human sequence text, never a public date
  capacity    int,
  status      text not null default 'forming'
                check (status in ('forming','open','closed')),
  created_at  timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- Organisational contacts on the pre-launch list.
-- ----------------------------------------------------------------------------
create table if not exists public.waitlist_contacts (
  id                  uuid primary key default gen_random_uuid(),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),

  -- express track
  email               citext not null unique,
  org_name            text not null,
  role                text not null,

  -- qualification track (all nullable — the whole track is optional)
  countries           text[],
  primary_country     text,
  region              text,
  reach_band          text,        -- bands are DATA, never an enum in code
  languages           text[],
  measures_today      text,
  decision_it_changes text,
  wants_setup_call    boolean,
  is_collab_member    boolean,

  -- pipeline
  cohort_id           uuid references public.cohorts(id) on delete set null,
  status              text not null default 'new'
                        check (status in ('new','qualified','cluster_assigned',
                                          'invited','onboarded','declined','bounced')),
  priority_score      int not null default 0,
  notes               text,

  -- referral: coverage, not queue-jumping
  referral_code       text unique,
  referred_by         uuid references public.waitlist_contacts(id) on delete set null,

  consent_updates     boolean not null default false,
  source              text
);

comment on table public.waitlist_contacts is
  'Adult organisational contacts. MUST NEVER be joined to sessions or responses.';

-- ----------------------------------------------------------------------------
-- Early-access requests. Separate from the waitlist because the questions,
-- the approval path and the retention story are all different: this is a small
-- list of named collaborators, not a marketing list.
-- ----------------------------------------------------------------------------
create table if not exists public.access_requests (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  email       citext not null,
  reason      text,
  status      text not null default 'requested'
                check (status in ('requested','approved','declined')),
  decided_at  timestamptz,
  notes       text
);

alter table public.cohorts           enable row level security;
alter table public.waitlist_contacts enable row level security;
alter table public.access_requests   enable row level security;
-- No anon SELECT policy on any of the three. Reads happen through the service
-- role from an internal tool, never through the browser's anon key.

-- ----------------------------------------------------------------------------
-- Join the list. Idempotent on email so a re-submission updates rather than
-- duplicating, and returns only the contact's own referral code — never the row.
-- ----------------------------------------------------------------------------
create or replace function public.waitlist_join(
  p_email text,
  p_org_name text,
  p_role text,
  p_consent boolean default false,
  p_referral_code text default null
) returns text
language plpgsql security definer set search_path = public as $$
declare v_ref uuid; v_code text; v_email citext;
begin
  v_email := lower(btrim(p_email))::citext;

  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'that does not look like an email address';
  end if;
  if length(v_email) > 254 or length(btrim(p_org_name)) = 0 or length(btrim(p_role)) = 0 then
    raise exception 'organisation and role are required';
  end if;

  if p_referral_code is not null then
    select id into v_ref from waitlist_contacts where referral_code = btrim(p_referral_code);
  end if;

  -- Short, unambiguous, case-insensitive code. Collisions retried by the unique index.
  v_code := lower(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));

  insert into waitlist_contacts (email, org_name, role, consent_updates, referral_code, referred_by, source)
  values (v_email, left(btrim(p_org_name), 200), left(btrim(p_role), 120),
          coalesce(p_consent, false), v_code, v_ref,
          case when v_ref is null then 'direct' else 'referral' end)
  on conflict (email) do update
    set org_name        = excluded.org_name,
        role            = excluded.role,
        consent_updates = excluded.consent_updates,
        referred_by     = coalesce(waitlist_contacts.referred_by, excluded.referred_by),
        updated_at      = now()
  returning referral_code into v_code;

  return v_code;
end;
$$;

grant execute on function public.waitlist_join(text, text, text, boolean, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- The optional qualification track. Whitelists its keys — a client cannot set
-- status, priority or cohort — and never inserts a new row.
-- ----------------------------------------------------------------------------
create or replace function public.waitlist_qualify(
  p_email text, p_payload jsonb
) returns void
language plpgsql security definer set search_path = public as $$
declare v_email citext; v_countries text[]; v_primary text; v_score int := 0; v_peers int;
begin
  v_email := lower(btrim(p_email))::citext;
  if not exists (select 1 from waitlist_contacts w where w.email = v_email) then
    raise exception 'not on the list yet';
  end if;

  select array(select left(btrim(x), 80) from jsonb_array_elements_text(
           coalesce(p_payload->'countries', '[]'::jsonb)) x where btrim(x) <> '')
    into v_countries;
  v_primary := v_countries[1];

  update waitlist_contacts w set
    countries           = nullif(v_countries, '{}'),
    primary_country     = v_primary,
    reach_band          = left(nullif(btrim(p_payload->>'reach_band'), ''), 40),
    languages           = nullif(array(select left(btrim(x), 60)
                            from jsonb_array_elements_text(coalesce(p_payload->'languages','[]'::jsonb)) x
                            where btrim(x) <> ''), '{}'),
    measures_today      = left(nullif(btrim(p_payload->>'measures_today'), ''), 2000),
    decision_it_changes = left(nullif(btrim(p_payload->>'decision_it_changes'), ''), 2000),
    wants_setup_call    = (p_payload->>'wants_setup_call')::boolean,
    is_collab_member    = (p_payload->>'is_collab_member')::boolean,
    status              = case when w.status = 'new' then 'qualified' else w.status end,
    updated_at          = now()
  where w.email = v_email;

  -- Priority orders cluster assembly. It is not a judgement about an
  -- organisation's worth, and the weights are deliberately legible so they can
  -- be argued with. Concentration dominates, because concentration is the only
  -- thing that actually unlocks a benchmark for anybody.
  select count(*) into v_peers
    from waitlist_contacts w
   where v_primary is not null and w.primary_country = v_primary and w.email <> v_email;

  select coalesce(
    (case when v_peers >= 3 then 40 else 0 end)
  + 25                                                              -- completed this track
  + (case when (p_payload->>'wants_setup_call')::boolean then 20 else 0 end)
  + (case when (p_payload->>'is_collab_member')::boolean then 15 else 0 end)
  + (case when p_payload->>'reach_band' in ('500–2,000','2,000–10,000','10,000+') then 10 else 0 end)
  + (case when length(btrim(coalesce(p_payload->>'decision_it_changes',''))) > 40 then 10 else 0 end)
  + 5 * (select count(*) from waitlist_contacts r
          where r.referred_by = (select id from waitlist_contacts where email = v_email))
  , 0) into v_score;

  update waitlist_contacts set priority_score = v_score where email = v_email;
end;
$$;

grant execute on function public.waitlist_qualify(text, jsonb) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Early-access request. Rate-limited to one open request per address per day so
-- an open endpoint cannot be used to flood a human's review queue.
-- ----------------------------------------------------------------------------
create or replace function public.access_request(
  p_email text, p_reason text default null
) returns void
language plpgsql security definer set search_path = public as $$
declare v_email citext;
begin
  v_email := lower(btrim(p_email))::citext;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'that does not look like an email address';
  end if;

  if exists (
    select 1 from access_requests a
     where a.email = v_email and a.status = 'requested' and a.created_at > now() - interval '1 day'
  ) then
    return;  -- already pending; silently succeed rather than leaking list state
  end if;

  insert into access_requests (email, reason)
  values (v_email, left(btrim(coalesce(p_reason, '')), 2000));
end;
$$;

grant execute on function public.access_request(text, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Public, aggregate-only coverage counts. Commitments, never results — the
-- landing page can show a country filling up without anything scored existing.
-- ----------------------------------------------------------------------------
create or replace function public.coverage_counts()
returns jsonb
language sql security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('country', country, 'orgs', n) order by n desc), '[]'::jsonb)
  from (
    select primary_country as country, count(*) n
      from waitlist_contacts
     where primary_country is not null and status <> 'declined'
     group by primary_country
  ) c;
$$;

grant execute on function public.coverage_counts() to anon, authenticated;


-- ─── 0009_data_spaces.sql ──────────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — data spaces (migration 0009)
--
-- THE PROBLEM THIS CLOSES
-- The sandbox needs the synthetic set to exist permanently: door 03 of the
-- landing page is a live walk through 26 invented organisations. The published
-- Index needs a pool that has never contained a fabricated row. Until now those
-- two requirements collided — `collab_intelligence()` joined `organisations`
-- with no `is_demo` filter, so the first real organisation's data would have
-- landed in a pool that was ~95% fiction, and /intelligence would have been
-- unpublishable.
--
-- The fix is not "remember to add a WHERE clause". It is two enforced spaces:
--
--   LIVE  — real organisations, real respondents. What /intelligence publishes.
--   DEMO  — synthetic organisations, flagged is_demo. What the sandbox reads.
--
-- Enforced, not merely filtered:
--   * the real analytics function cannot see demo rows — the filter is inside
--     the SECURITY DEFINER body, not a caller's responsibility;
--   * an organisation cannot change space once it holds responses, so real data
--     can never be relabelled as demo and demo data can never be laundered into
--     the published Index;
--   * a slug can never collide across spaces;
--   * the published view stays empty until a geography passes the critical-mass
--     gate, so /intelligence cannot publish a global picture built on nine
--     responses — which would break the integrity line more quietly, but just as
--     badly, as the demo would;
--   * `data_space_report()` lets anyone VERIFY the separation with a live query
--     rather than by reading this file, which is what the definition of done
--     actually requires.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Platform settings. The critical-mass gate is DATA, not a constant in code —
-- the working number is a placeholder, not a finding, and the researchers must
-- be able to move it without a deploy.
-- ----------------------------------------------------------------------------
create table if not exists public.platform_settings (
  key         text primary key,
  value       jsonb not null,
  note        text,
  updated_at  timestamptz not null default now()
);

alter table public.platform_settings enable row level security;

create policy "settings are publicly readable"
  on public.platform_settings for select using (true);

insert into public.platform_settings (key, value, note) values
  ('critical_mass_gate', '400'::jsonb,
   'Completed responses required in a geography before any benchmark for it is published. A placeholder, not a finding — see the open questions on /learn.'),
  ('publish_global_view', 'false'::jsonb,
   'While false, /intelligence reports its honest empty state instead of a global picture. Flip to true only once the live space has crossed the gate.')
on conflict (key) do nothing;

create or replace function public.setting_int(p_key text, p_default int)
returns int language sql stable set search_path = public as $$
  select coalesce((select value::text::int from platform_settings where key = p_key), p_default);
$$;

create or replace function public.setting_bool(p_key text, p_default boolean)
returns boolean language sql stable set search_path = public as $$
  select coalesce((select value::text::boolean from platform_settings where key = p_key), p_default);
$$;

-- ----------------------------------------------------------------------------
-- A space cannot change under an organisation that already holds data.
-- Without this, one UPDATE could move 79,000 fabricated responses into the
-- published Index, and no amount of care in the application would stop it.
-- ----------------------------------------------------------------------------
create or replace function public.lock_data_space()
returns trigger language plpgsql set search_path = public as $$
declare v_rows bigint;
begin
  if new.is_demo is distinct from old.is_demo then
    select count(*) into v_rows
      from responses rsp
      join sessions s  on s.id = rsp.session_id
      join campaigns c on c.id = s.campaign_id
     where c.org_id = old.id;

    if v_rows > 0 then
      raise exception
        'organisation "%" already holds % responses; its data space cannot be changed. Create a new organisation instead.',
        old.slug, v_rows;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists organisations_lock_data_space on public.organisations;
create trigger organisations_lock_data_space
  before update on public.organisations
  for each row execute function public.lock_data_space();

-- Slugs are already unique, which means a real organisation can never claim a
-- slug a demo organisation holds. Make the intent explicit for the next reader.
comment on column public.organisations.is_demo is
  'The data space. true = synthetic sandbox, excluded from every published figure. false = live. Immutable once the organisation holds responses (see trigger organisations_lock_data_space).';

-- ----------------------------------------------------------------------------
-- The published view. Live space only, and honest about being empty.
--
-- Replaces the unfiltered collab_intelligence() from 0005. Same return shape,
-- so nothing in the app changes except what it is allowed to see.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; v_gate int; v_total bigint; v_publish boolean;
begin
  v_gate    := setting_int('critical_mass_gate', 400);
  v_publish := setting_bool('publish_global_view', false);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  -- Never overclaim. Below the gate there is no global picture to report, and
  -- saying so plainly is the whole discipline.
  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'completions', v_total,
      'headline',  jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0)
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false          -- <<< the line this migration exists for
  ),
  ctry_n as (select country, count(distinct sid) n from r where country is not null group by country)
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'headline', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                   where tier = 'multiplication' and age_band is not null group by age_band) a),
    'regions', (select jsonb_agg(jsonb_build_object('region', region, 'index', m, 'responses', n) order by m desc) from
                 (select region, round(avg(normalized),1) m, count(distinct sid) n from r where region is not null group by region) g),
    -- Only geographies past the gate are ever named with a score.
    'countries', (select jsonb_agg(jsonb_build_object('country', country, 'n', n)) from ctry_n where n >= v_gate)
  ) into result;

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- The sandbox's own view. Demo space only, and it says so in the payload so the
-- UI is obliged to label it. Mirrors the pattern 0006 established.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true           -- the fiction, aggregated only within itself
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'headline', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                   where tier = 'multiplication' and age_band is not null group by age_band) a),
    'regions', (select jsonb_agg(jsonb_build_object('region', region, 'index', m, 'responses', n) order by m desc) from
                 (select region, round(avg(normalized),1) m, count(distinct sid) n from r where region is not null group by region) g),
    'countries', (select jsonb_agg(jsonb_build_object('country', country, 'n', n)) from
                   (select country, count(distinct sid) n from r where country is not null group by country) c)
  ) into result;
  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Verify the separation with a live query, not by reading SQL.
--   select public.data_space_report();
-- Run it after every seed, before every announcement, and in CI against a
-- throwaway database. If `live.responses` is not what you expect, stop.
-- ----------------------------------------------------------------------------
create or replace function public.data_space_report()
returns jsonb
language sql security definer set search_path = public as $$
  with per as (
    select o.is_demo,
           count(distinct o.id)  as orgs,
           count(distinct s.id)  as sessions,
           count(rsp.id)         as responses
      from organisations o
      left join campaigns c on c.org_id = o.id
      left join sessions  s on s.campaign_id = c.id
      left join responses rsp on rsp.session_id = s.id
     group by o.is_demo
  )
  select jsonb_build_object(
    'live', coalesce((select jsonb_build_object('orgs', orgs, 'sessions', sessions, 'responses', responses)
                        from per where is_demo = false), jsonb_build_object('orgs',0,'sessions',0,'responses',0)),
    'demo', coalesce((select jsonb_build_object('orgs', orgs, 'sessions', sessions, 'responses', responses)
                        from per where is_demo = true),  jsonb_build_object('orgs',0,'sessions',0,'responses',0)),
    'gate', setting_int('critical_mass_gate', 400),
    'global_view_published', setting_bool('publish_global_view', false),
    'checked_at', now()
  );
$$;

grant execute on function public.data_space_report() to anon, authenticated;


-- ─── 0010_roles_and_short_names.sql ────────────────────────────────────

-- ============================================================================
-- The Jesus Index — roles and short names (migration 0010)
--
-- Step 1 of the engine build. Nothing else in the spec can be built until a
-- signed-in person has a tier, because every screen above the respondent layer
-- is a different answer to "who is asking".
--
-- Three tiers, named neutrally so a facilitator tier drops in later without a
-- migration:
--
--   admin   — the backbone. Approves access, sets platform_settings, activates
--             instrument versions. Two people today; should stay under five.
--   collab  — Collab members, research panel, technical partners. Reads the
--             pooled picture INCLUDING below-gate geographies, which the public
--             view will never show. Never a single organisation's results.
--   org     — a participating ministry. Its own aggregates only, via the
--             existing org_members + website-domain verification.
--
-- No tier can read an individual response. That is not enforced here because it
-- is enforced by absence: there is no function anywhere that returns one.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- The tier lives on app_users, which handle_new_user() already populates on
-- sign-up. Default 'org' so a new sign-in is never accidentally privileged.
-- ----------------------------------------------------------------------------
alter table public.app_users
  add column if not exists role text not null default 'org'
    check (role in ('admin', 'collab', 'org'));

comment on column public.app_users.role is
  'Access tier. Set by an administrator, never by the client — see set_user_role().';

-- ----------------------------------------------------------------------------
-- The caller's own tier. Every protected surface resolves through this rather
-- than trusting anything the browser says about itself.
-- ----------------------------------------------------------------------------
create or replace function public.my_role()
returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select role from app_users where id = auth.uid()), 'anon');
$$;

grant execute on function public.my_role() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Only an administrator can change a tier, and never their own — so a single
-- compromised admin session cannot quietly promote itself further or lock the
-- other administrators out.
-- ----------------------------------------------------------------------------
create or replace function public.set_user_role(p_email text, p_role text)
returns void
language plpgsql security definer set search_path = public as $$
declare v_uid uuid;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can change a tier';
  end if;
  if p_role not in ('admin', 'collab', 'org') then
    raise exception 'unknown tier %', p_role;
  end if;

  select id into v_uid from auth.users where lower(email) = lower(btrim(p_email));
  if v_uid is null then
    raise exception 'no account for % — they must sign in once first', p_email;
  end if;
  if v_uid = auth.uid() then
    raise exception 'you cannot change your own tier';
  end if;

  update app_users set role = p_role where id = v_uid;
end;
$$;

grant execute on function public.set_user_role(text, text) to authenticated;

-- ----------------------------------------------------------------------------
-- Short names. `sn.jfindx.org` is the survey link, so this value ends up printed
-- on QR codes and posters — which is why it is validated hard and why renaming
-- is deliberately not a self-serve action.
-- ----------------------------------------------------------------------------
alter table public.organisations
  add column if not exists short_name text unique;

alter table public.organisations
  drop constraint if exists organisations_short_name_shape;

alter table public.organisations
  add constraint organisations_short_name_shape
    check (short_name is null or short_name ~ '^[a-z][a-z0-9-]{1,31}$');

comment on column public.organisations.short_name is
  'The subdomain: <short_name>.jfindx.org. Lowercase, 2–32 chars, no leading digit. Ends up on printed QR codes, so treat as permanent.';

-- Reserved names can never become an organisation's subdomain. Kept as DATA so
-- adding one later is an insert, not a deploy.
create table if not exists public.reserved_short_names (
  name   text primary key,
  reason text
);

alter table public.reserved_short_names enable row level security;

create policy "reserved names are publicly readable"
  on public.reserved_short_names for select using (true);

insert into public.reserved_short_names (name, reason) values
  ('index', 'the engine'), ('www', 'apex'), ('app', 'platform'), ('api', 'platform'),
  ('admin', 'platform'), ('demo', 'sandbox'), ('assets', 'platform'), ('static', 'platform'),
  ('mail', 'infrastructure'), ('smtp', 'infrastructure'), ('ftp', 'infrastructure'),
  ('collab', 'tier'), ('build', 'legacy route'), ('join', 'public'), ('learn', 'public'),
  ('tour', 'public'), ('access', 'public'), ('intelligence', 'public'), ('method', 'public'),
  ('privacy', 'public'), ('coverage', 'public'), ('support', 'reserved'), ('help', 'reserved'),
  ('status', 'reserved'), ('jfindx', 'brand'), ('jesusindex', 'brand'), ('jx', 'brand')
on conflict (name) do nothing;

create or replace function public.enforce_short_name()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.short_name is not null
     and exists (select 1 from reserved_short_names r where r.name = new.short_name) then
    raise exception '"%" is reserved and cannot be used as a short name', new.short_name;
  end if;
  return new;
end;
$$;

drop trigger if exists organisations_short_name_guard on public.organisations;
create trigger organisations_short_name_guard
  before insert or update on public.organisations
  for each row execute function public.enforce_short_name();

-- ----------------------------------------------------------------------------
-- Is a short name available? Public, because the org setup screen needs to say
-- so while someone types. Returns only a boolean — never the list.
-- ----------------------------------------------------------------------------
create or replace function public.short_name_available(p_name text)
returns boolean
language sql stable security definer set search_path = public as $$
  select p_name ~ '^[a-z][a-z0-9-]{1,31}$'
     and not exists (select 1 from reserved_short_names where name = p_name)
     and not exists (select 1 from organisations where short_name = p_name);
$$;

grant execute on function public.short_name_available(text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Two campaigns per organisation, not one.
--
-- The original research design had two avenues — influenced (their own network)
-- and uninfluenced (public) — and the platform only ever built the first. The
-- audience label is what makes "the young people we reach vs the young people
-- around us" answerable, which is the Index's most distinctive claim.
-- ----------------------------------------------------------------------------
alter table public.campaigns
  add column if not exists audience text not null default 'community'
    check (audience in ('community', 'public'));

comment on column public.campaigns.audience is
  'community = inside their own network (influenced). public = social/open link (uninfluenced). Compared side by side, never pooled silently.';

-- An organisation that drops non-core items is still fully readable to itself,
-- but must not be silently benchmarked against organisations running the whole
-- instrument. Flagged here; the UI explains it at the moment of the choice.
alter table public.campaigns
  add column if not exists is_partial boolean not null default false;

comment on column public.campaigns.is_partial is
  'True when non-core items were removed. Own results unaffected; excluded from benchmark comparison for the affected tiers.';

-- Presentation is theirs; the measure is not.
alter table public.organisations
  add column if not exists logo_url text,
  add column if not exists welcome_message text,
  add column if not exists closing_message text;

comment on column public.organisations.welcome_message is
  'The organisation''s own words before question one. This is where "make it ours" belongs — never in the item text, which must stay identical everywhere.';


-- ─── 0011_path_based_short_names.sql ───────────────────────────────────

-- ============================================================================
-- The Jesus Index — one public identifier (migration 0011)
--
-- DECISION: the survey link is jfindx.org/<short_name>, not <short_name>.jfindx.org.
--
-- Path-based costs almost nothing that matters. The URL is on screen for about
-- two seconds; the moment the survey opens it is fully theirs — their logo,
-- colour, name and welcome message. Most respondents arrive by QR code and never
-- read a URL at all. In exchange it ships today with no wildcard certificate, no
-- DNS migration off Squarespace (which would drag MX and TXT along with it), and
-- no single point of failure: a wildcard cert that fails to renew would break
-- EVERY organisation's link at once, and a path cannot do that.
--
-- Nothing from 0010 is wasted. short_name becomes the path segment instead of
-- the subdomain — same column, same shape, same reserved list. The reserved list
-- matters MORE on a path, because those names collide with real routes.
--
-- Upgrading later is additive: add the wildcard and 301 the path to the
-- subdomain. Both keep working, nothing needs reprinting.
--
-- THE PROBLEM THIS FIXES NOW, WHILE IT IS STILL FREE
-- /[org] currently matches on `slug`, and 0010 added `short_name`. Two public
-- identifiers that can drift is a bug waiting for its first support ticket —
-- an organisation would hand out one and find the other on their dashboard.
-- short_name becomes canonical; slug is backfilled from it and kept in lockstep.
-- Doing this after an organisation has printed a QR code would be expensive.
-- ============================================================================

-- Every existing organisation keeps working: its slug becomes its short name.
update public.organisations
   set short_name = slug
 where short_name is null
   and slug ~ '^[a-z][a-z0-9-]{1,31}$'
   and not exists (select 1 from public.reserved_short_names r where r.name = slug);

-- Anything that could not be adopted verbatim is visible rather than silent.
do $$
declare v_bad int;
begin
  select count(*) into v_bad from public.organisations where short_name is null;
  if v_bad > 0 then
    raise notice '% organisation(s) have no short name — they need one assigned before they can field.', v_bad;
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- Keep the two in lockstep so a lookup by either always lands in one place.
-- The application should read and write short_name only; slug survives as an
-- internal key so existing foreign relationships and demo data keep resolving.
-- ----------------------------------------------------------------------------
create or replace function public.sync_short_name()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.short_name is not null and new.short_name is distinct from new.slug then
    new.slug := new.short_name;
  elsif new.short_name is null then
    new.short_name := new.slug;
  end if;
  return new;
end;
$$;

drop trigger if exists organisations_sync_short_name on public.organisations;
create trigger organisations_sync_short_name
  before insert or update on public.organisations
  for each row execute function public.sync_short_name();

-- ----------------------------------------------------------------------------
-- Resolve an organisation for the public survey route. Returns presentation
-- only — never a score, never a member, never anything a competitor could use.
-- This is what /[org] should call instead of selecting from the table directly.
-- ----------------------------------------------------------------------------
create or replace function public.org_public(p_short_name text)
returns jsonb
language sql stable security definer set search_path = public as $$
  select case when o.id is null then null else jsonb_build_object(
    'short_name',      o.short_name,
    'name',            o.name,
    'brand_color',     o.brand_color,
    'country',         o.country,
    'logo_url',        o.logo_url,
    'welcome_message', o.welcome_message,
    'closing_message', o.closing_message,
    'is_demo',         o.is_demo
  ) end
  from public.organisations o
  where o.short_name = lower(btrim(p_short_name))
     or o.slug       = lower(btrim(p_short_name))
  limit 1;
$$;

grant execute on function public.org_public(text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- The two links an organisation hands out. One call, so the setup screen and
-- the print sheet can never disagree about what the links are.
-- ----------------------------------------------------------------------------
create or replace function public.org_links(p_short_name text)
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'community', jsonb_build_object(
      'url',   'https://jfindx.org/' || o.short_name,
      'label', 'Your community',
      'note',  'For the young people you already reach — camps, services, groups.'
    ),
    'public', jsonb_build_object(
      'url',   'https://jfindx.org/' || o.short_name || '/open',
      'label', 'Beyond your community',
      'note',  'For social media and the wider city — the young people you have not reached yet.'
    )
  )
  from public.organisations o
  where o.short_name = lower(btrim(p_short_name))
  limit 1;
$$;

grant execute on function public.org_links(text) to anon, authenticated;

-- Path-based means these names collide with real application routes, so the
-- reserved list is load-bearing rather than cosmetic. Add the rest of them.
insert into public.reserved_short_names (name, reason) values
  ('open', 'the public campaign suffix'),
  ('dashboard', 'org route'), ('settings', 'org route'), ('links', 'org route'),
  ('preview', 'org route'), ('team', 'org route'), ('waves', 'org route'),
  ('signin', 'auth'), ('signout', 'auth'), ('callback', 'auth'),
  ('_next', 'framework'), ('favicon.ico', 'framework'), ('robots.txt', 'framework'),
  ('sitemap.xml', 'framework'), ('manifest.json', 'framework')
on conflict (name) do nothing;


-- ─── 0012_admin_worklist.sql ───────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — the administrator's worklist (migration 0012)
--
-- One call behind the console. It is a WORKLIST, not a dashboard: the 2027
-- target is a chain of handovers that each need a person to notice them, so the
-- job of this function is to surface what is waiting on a human right now.
--
-- Everything it returns is aggregate or operational. It never returns an
-- individual response, because nothing does.
-- ============================================================================

create or replace function public.admin_worklist()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  if my_role() <> 'admin' then
    raise exception 'the worklist is for administrators';
  end if;

  select jsonb_build_object(
    'access_requests', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id, 'email', a.email, 'reason', a.reason,
        'status', a.status, 'created_at', a.created_at
      ) order by a.created_at desc)
      from access_requests a where a.status = 'requested'
    ), '[]'::jsonb),

    'people', coalesce((
      select jsonb_agg(jsonb_build_object('email', u.email, 'role', au.role) order by u.email)
      from app_users au join auth.users u on u.id = au.id
    ), '[]'::jsonb),

    -- Live organisations only. The 26 synthetic ones are not work.
    'organisations', coalesce((
      select jsonb_agg(jsonb_build_object(
        'short_name', o.short_name, 'name', o.name, 'country', o.country,
        'verified', o.verified, 'has_brand', (o.logo_url is not null or o.brand_color is not null),
        'campaigns', (select count(*) from campaigns c where c.org_id = o.id),
        'responses', (
          select count(*) from responses r
          join sessions s on s.id = r.session_id
          join campaigns c on c.id = s.campaign_id
          where c.org_id = o.id
        )
      ) order by o.name)
      from organisations o where o.is_demo = false
    ), '[]'::jsonb),

    -- How close each country is to unlocking a benchmark for everyone in it.
    -- Concentration is the constraint, so this is the number that steers effort.
    'clusters', coalesce((
      select jsonb_agg(jsonb_build_object('country', country, 'completions', n, 'orgs', orgs)
                       order by n desc)
      from (
        select o.country, count(distinct s.id) n, count(distinct o.id) orgs
        from organisations o
        join campaigns c on c.org_id = o.id
        join sessions s on s.campaign_id = c.id
        where o.is_demo = false and o.country is not null
        group by o.country
      ) k
    ), '[]'::jsonb),

    'instrument', (
      select jsonb_build_object('version', iv.version, 'status', iv.status,
                                'items', (select count(*) from items i where i.instrument_version_id = iv.id))
      from instrument_versions iv where iv.status = 'active' limit 1
    ),

    'settings', coalesce((
      select jsonb_object_agg(key, value) from platform_settings
    ), '{}'::jsonb),

    'spaces', data_space_report()
  ) into result;

  return result;
end;
$$;

grant execute on function public.admin_worklist() to authenticated;

-- ----------------------------------------------------------------------------
-- Decide an access request. Approving records the decision; it does not grant a
-- tier — that stays a separate, deliberate act via set_user_role(), so nobody
-- becomes an administrator as a side effect of a queue being cleared.
-- ----------------------------------------------------------------------------
create or replace function public.decide_access_request(p_id uuid, p_decision text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can decide access requests';
  end if;
  if p_decision not in ('approved', 'declined') then
    raise exception 'decision must be approved or declined';
  end if;
  update access_requests
     set status = p_decision, decided_at = now()
   where id = p_id and status = 'requested';
end;
$$;

grant execute on function public.decide_access_request(uuid, text) to authenticated;


-- ─── 0013_networks.sql ─────────────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — networks (migration 0013)
--
-- A gap in the model, not a naming question. Until now the world was
-- organisations plus tiers, and that cannot describe what NXT Move actually is.
--
--   Shoreline Church  FIELDS a survey. Respondents, links, its own dashboard.
--   NXT Move          FIELDS NOTHING. It CONTAINS organisations and needs to
--                     see across them.
--
-- Those are different objects. A network is not a bigger organisation, and
-- modelling it as one would mean either giving it phantom respondents or
-- special-casing it everywhere.
--
-- Membership is many-to-many on purpose: a church can sit in NXT Move AND a
-- denominational network AND a city cluster at the same time, and each of those
-- rolls up the same underlying responses without duplicating them.
--
-- WHAT A NETWORK MAY SEE
-- Aggregates across its member organisations, and — deliberately — the per-org
-- index for organisations that have consented to share it upward. That consent
-- is per-membership and defaults to FALSE. A network lead cannot silently see
-- a member church's score just by adding them.
-- ============================================================================

create table if not exists public.networks (
  id            uuid primary key default gen_random_uuid(),
  short_name    text unique not null,
  name          text not null,
  kind          text not null default 'network'
                  check (kind in ('network', 'denomination', 'cluster', 'backbone')),
  country       text,
  region        text,
  brand_color   text,
  logo_url      text,
  website_domain text,
  is_demo       boolean not null default false,
  created_at    timestamptz not null default now()
);

alter table public.networks
  drop constraint if exists networks_short_name_shape;
alter table public.networks
  add constraint networks_short_name_shape
    check (short_name ~ '^[a-z][a-z0-9-]{1,31}$');

comment on table public.networks is
  'A container of organisations. Fields nothing itself — it has no campaigns and no respondents.';

-- Networks and organisations share one namespace, so a link can never be
-- ambiguous about which kind of thing it points at.
create or replace function public.enforce_network_short_name()
returns trigger language plpgsql set search_path = public as $$
begin
  if exists (select 1 from reserved_short_names r where r.name = new.short_name) then
    raise exception '"%" is reserved', new.short_name;
  end if;
  if exists (select 1 from organisations o where o.short_name = new.short_name) then
    raise exception '"%" is already an organisation', new.short_name;
  end if;
  return new;
end;
$$;

drop trigger if exists networks_short_name_guard on public.networks;
create trigger networks_short_name_guard
  before insert or update on public.networks
  for each row execute function public.enforce_network_short_name();

-- ----------------------------------------------------------------------------
-- Membership. `shares_index` is the consent: an organisation agrees that this
-- particular network may see its own index, not just be counted in the pool.
-- Defaults to false, because being added to a network is not consent.
-- ----------------------------------------------------------------------------
create table if not exists public.network_members (
  network_id   uuid not null references public.networks(id) on delete cascade,
  org_id       uuid not null references public.organisations(id) on delete cascade,
  shares_index boolean not null default false,
  added_at     timestamptz not null default now(),
  primary key (network_id, org_id)
);

-- People who work at the network level rather than at one organisation.
create table if not exists public.network_members_users (
  network_id uuid not null references public.networks(id) on delete cascade,
  user_id    uuid not null references public.app_users(id) on delete cascade,
  status     text not null default 'active' check (status in ('active', 'invited', 'removed')),
  primary key (network_id, user_id)
);

alter table public.networks              enable row level security;
alter table public.network_members       enable row level security;
alter table public.network_members_users enable row level security;

create policy "networks are publicly readable" on public.networks for select using (true);

-- ----------------------------------------------------------------------------
-- The network console's payload. Aggregates across members, plus per-org rows
-- ONLY where that organisation consented to share upward.
-- ----------------------------------------------------------------------------
create or replace function public.network_console(p_short_name text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_net public.networks%rowtype; v_uid uuid := auth.uid(); result jsonb;
begin
  select * into v_net from networks where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'network not found'; end if;

  -- Administrators may look into any network. Everyone else must belong to it.
  if my_role() <> 'admin' and not exists (
    select 1 from network_members_users m
     where m.network_id = v_net.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this network';
  end if;

  with mem as (
    select o.id, o.short_name, o.name, o.country, nm.shares_index
      from network_members nm join organisations o on o.id = nm.org_id
     where nm.network_id = v_net.id
  ),
  r as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id sid, m.id oid, m.shares_index
      from mem m
      join campaigns c on c.org_id = m.id
      join sessions s on s.campaign_id = c.id
      join responses rsp on rsp.session_id = s.id
     where rsp.normalized is not null
  )
  select jsonb_build_object(
    'network', jsonb_build_object('short_name', v_net.short_name, 'name', v_net.name, 'kind', v_net.kind),
    'members', (select count(*) from mem),
    'headline', jsonb_build_object(
      'organisations', (select count(distinct oid) from r),
      'responses',     (select count(distinct sid) from r)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from
                 (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from
                 (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    -- Per-organisation rows appear only with that organisation's consent.
    'organisations', coalesce((
      select jsonb_agg(jsonb_build_object(
        'short_name', m.short_name, 'name', m.name, 'country', m.country,
        'shares_index', m.shares_index,
        'index', case when m.shares_index then (
          select round(avg(x.normalized),1) from r x where x.oid = m.id
        ) else null end,
        'responses', (select count(distinct x.sid) from r x where x.oid = m.id)
      ) order by m.name) from mem m
    ), '[]'::jsonb)
  ) into result;

  return result;
end;
$$;

grant execute on function public.network_console(text) to authenticated;

-- ----------------------------------------------------------------------------
-- An administrator opening someone else's console. This is the most sensitive
-- capability in the system, so it is read-only by construction, it is logged,
-- and it still cannot return an individual response — because nothing can.
-- ----------------------------------------------------------------------------
create table if not exists public.view_as_log (
  id         uuid primary key default gen_random_uuid(),
  viewed_at  timestamptz not null default now(),
  admin_id   uuid references public.app_users(id) on delete set null,
  subject_kind text not null check (subject_kind in ('organisation', 'network')),
  subject     text not null
);

alter table public.view_as_log enable row level security;

create or replace function public.view_as(p_kind text, p_short_name text)
returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can view another console';
  end if;
  if p_kind not in ('organisation', 'network') then
    raise exception 'kind must be organisation or network';
  end if;

  insert into view_as_log (admin_id, subject_kind, subject)
  values (auth.uid(), p_kind, lower(btrim(p_short_name)));

  if p_kind = 'network' then
    return network_console(p_short_name) || jsonb_build_object('viewed_as', true);
  else
    return org_dashboard_admin(p_short_name) || jsonb_build_object('viewed_as', true);
  end if;
end;
$$;

-- An admin-scoped read of one organisation. Same shape as org_dashboard, but
-- reached by tier rather than by membership. Aggregates only, as ever.
create or replace function public.org_dashboard_admin(p_short_name text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_org public.organisations%rowtype; result jsonb;
begin
  if my_role() <> 'admin' then raise exception 'administrators only'; end if;
  select * into v_org from organisations where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'organisation not found'; end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id sid, c.audience
      from responses rsp
      join sessions s on s.id = rsp.session_id
      join campaigns c on c.id = s.campaign_id
     where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'org', jsonb_build_object('short_name', v_org.short_name, 'name', v_org.name,
                              'country', v_org.country, 'verified', v_org.verified),
    'n', (select count(distinct sid) from r),
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    -- The comparison the Index exists to make possible.
    'by_audience', (select jsonb_object_agg(audience, m) from
                     (select audience, round(avg(normalized),1) m from r group by audience) a)
  ) into result;
  return result;
end;
$$;

grant execute on function public.org_dashboard_admin(text) to authenticated;
grant execute on function public.view_as(text, text) to authenticated;

-- Reserve the network route so it cannot be claimed as a short name.
insert into public.reserved_short_names (name, reason)
values ('network', 'network route'), ('networks', 'network route')
on conflict (name) do nothing;


-- ─── 0014_waves_and_survey_setup.sql ───────────────────────────────────

-- ============================================================================
-- The Jesus Index — survey setup at every tier (migration 0014)
--
-- The brief was "every tier can set up surveys". That sentence hides two
-- different verbs, and conflating them is what would break the arithmetic:
--
--   FIELD    run a survey and collect responses.
--            ALWAYS owned by exactly one organisation. Every response traces
--            to an owner that can be counted once — which is what stops a
--            church sitting in three networks from appearing three times in a
--            benchmark, and what makes "delete my data" answerable.
--
--   CONVENE  define a WAVE — version, item set, audiences, window, locales —
--            that organisations adopt in one click. Collects nothing itself.
--            This is what makes forty organisations comparable rather than
--            merely simultaneous.
--
-- So 0013's rule survives intact: a network still fields nothing AS a network.
-- When NXT Move wants to run its own camp survey it becomes an organisation
-- too and joins its own network. That is honest rather than a workaround —
-- the ministry and the container genuinely are different objects.
--
-- Nothing here changes an existing table's meaning, and nothing here touches
-- the respondent path.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1 · The second consent.
--
-- 0013 gave a membership `shares_index`: may this network SEE our number.
-- Fielding on our behalf is a bigger ask than seeing our score, so it gets its
-- own flag and its own default. Being added to a network is not consent to be
-- seen, and it is certainly not consent to be spoken for.
-- ----------------------------------------------------------------------------
alter table public.network_members
  add column if not exists manages_surveys boolean not null default false;

comment on column public.network_members.manages_surveys is
  'Consent: this network may create and edit campaigns on the organisation''s behalf. Defaults to false. Strictly stronger than shares_index.';

-- ----------------------------------------------------------------------------
-- 2 · Waves — the convening object.
--
-- A wave has no org_id, no campaign, no respondents and no link. It cannot
-- collect anything. It is a shape that campaigns are cut to, which is exactly
-- why an organisation that strips out non-core items drops out of the
-- comparison for those cells instead of quietly distorting it.
-- ----------------------------------------------------------------------------
create table if not exists public.waves (
  id                    uuid primary key default gen_random_uuid(),
  short_name            text unique not null,
  name                  text not null,
  instrument_version_id uuid not null references public.instrument_versions(id),
  item_set              text not null default 'core'
                          check (item_set in ('full', 'core')),
  -- Two audiences off one instrument. The comparison between them is the most
  -- useful thing a ministry gets out of the Index, so it is structural.
  audiences             text[] not null default array['community']::text[]
                          check (audiences <@ array['community','public']::text[]
                                 and array_length(audiences, 1) >= 1),
  locales               text[] not null default array['en']::text[],
  opens_on              date,
  closes_on             date,
  -- Who called it. A network convenes for its members; the Collab convenes for
  -- everyone. Null network_id means coalition-wide.
  convened_by_network_id uuid references public.networks(id) on delete set null,
  convened_by            uuid references public.app_users(id),
  is_demo                boolean not null default false,
  created_at             timestamptz not null default now()
);

alter table public.waves drop constraint if exists waves_short_name_shape;
alter table public.waves
  add constraint waves_short_name_shape
    check (short_name ~ '^[a-z][a-z0-9-]{1,39}$');

alter table public.waves drop constraint if exists waves_window_ordered;
alter table public.waves
  add constraint waves_window_ordered
    check (closes_on is null or opens_on is null or closes_on >= opens_on);

comment on table public.waves is
  'A convening shape. Owns no responses and has no link — organisations adopt it, which is what makes their campaigns comparable.';

create table if not exists public.wave_adoptions (
  wave_id     uuid not null references public.waves(id) on delete cascade,
  org_id      uuid not null references public.organisations(id) on delete cascade,
  campaign_id uuid references public.campaigns(id) on delete set null,
  adopted_by  uuid references public.app_users(id),
  adopted_at  timestamptz not null default now(),
  primary key (wave_id, org_id)
);

alter table public.waves          enable row level security;
alter table public.wave_adoptions enable row level security;

-- Waves are public knowledge — a season is an announcement, not a secret.
-- Adoptions are not: who has and has not fielded is the network's business.
drop policy if exists "waves are publicly readable" on public.waves;
create policy "waves are publicly readable" on public.waves for select using (true);

-- ----------------------------------------------------------------------------
-- 3 · May I field for this organisation?
--
-- One function, consulted by everything that writes a campaign, so the answer
-- cannot drift between surfaces. Returns the reason as text rather than a
-- boolean: the console needs to say "because NXT Move manages your surveys",
-- and the audit log needs to record which door someone came through.
-- ----------------------------------------------------------------------------
create or replace function public.field_authority(p_org_id uuid)
returns text
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_role text;
begin
  if v_uid is null then return null; end if;
  v_role := my_role();

  -- Their own house first: the common case should not depend on a tier.
  if exists (
    select 1 from org_members m
     where m.org_id = p_org_id and m.user_id = v_uid and m.status = 'active'
  ) then return 'own_organisation'; end if;

  -- A network may act for a member that said it could. Note manages_surveys,
  -- NOT shares_index — seeing a number and speaking for a ministry are
  -- different permissions and are deliberately not bundled.
  if exists (
    select 1
      from network_members nm
      join network_members_users nu on nu.network_id = nm.network_id
     where nm.org_id = p_org_id
       and nm.manages_surveys
       and nu.user_id = v_uid
       and nu.status = 'active'
  ) then return 'network_delegated'; end if;

  if v_role = 'admin'  then return 'administrator'; end if;
  if v_role = 'collab' then return 'collab';        end if;

  return null;
end;
$$;

grant execute on function public.field_authority(uuid) to authenticated;

-- Fielding for someone else leaves a trace. Same discipline as view_as_log:
-- acting on a ministry's behalf is a normal thing to need and an abnormal
-- thing to do quietly.
create table if not exists public.campaign_action_log (
  id         uuid primary key default gen_random_uuid(),
  actor      uuid references public.app_users(id),
  org_id     uuid not null references public.organisations(id) on delete cascade,
  authority  text not null,
  action     text not null,
  detail     jsonb,
  created_at timestamptz not null default now()
);
alter table public.campaign_action_log enable row level security;

-- ----------------------------------------------------------------------------
-- 4 · campaign_upsert — the one entry point.
--
-- Every tier's "set up a survey" ends here. The tier check happens inside the
-- function body, never in the client, so a surface cannot forget it.
-- ----------------------------------------------------------------------------
create or replace function public.campaign_upsert(
  p_org_short_name  text,
  p_audience        text default 'community',
  p_item_set        text default 'core',
  p_locale          text default 'en',
  p_wave_short_name text default null,
  p_source_label    text default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org    public.organisations%rowtype;
  v_wave   public.waves%rowtype;
  v_auth   text;
  v_iv     uuid;
  v_camp   uuid;
  v_slug   text;
begin
  if p_audience not in ('community', 'public') then
    raise exception 'audience must be community or public';
  end if;
  if p_item_set not in ('full', 'core') then
    raise exception 'item set must be full or core';
  end if;

  select * into v_org from organisations o
   where o.short_name = lower(btrim(p_org_short_name));
  if not found then raise exception 'organisation not found'; end if;

  v_auth := field_authority(v_org.id);
  if v_auth is null then
    raise exception 'not authorised to field for "%"', v_org.short_name;
  end if;

  -- A wave, if adopted, fixes the shape. That is the entire point of a wave:
  -- the organisation does not get to keep its own item set and still claim to
  -- be part of the season.
  if p_wave_short_name is not null then
    select * into v_wave from waves w where w.short_name = lower(btrim(p_wave_short_name));
    if not found then raise exception 'wave not found'; end if;
    if v_wave.is_demo <> v_org.is_demo then
      raise exception 'a % wave cannot be adopted by a % organisation',
        case when v_wave.is_demo then 'sandbox' else 'live' end,
        case when v_org.is_demo  then 'sandbox' else 'live' end;
    end if;
    if p_audience <> all (v_wave.audiences) then
      raise exception 'wave "%" does not field the % audience', v_wave.short_name, p_audience;
    end if;
    v_iv       := v_wave.instrument_version_id;
    p_item_set := v_wave.item_set;
  else
    select id into v_iv from instrument_versions where status = 'active'
     order by created_at desc limit 1;
    if v_iv is null then
      raise exception 'no active instrument version — run npm run db:seed first';
    end if;
  end if;

  -- One campaign per organisation per audience. The two links are two
  -- campaigns off one instrument, which is what makes them comparable.
  v_slug := case when p_audience = 'public' then 'open' else 'default' end;

  insert into campaigns as c
    (org_id, slug, instrument_version_id, locale, active, source_label, item_set, audience)
  values
    (v_org.id, v_slug, v_iv, p_locale, true, p_source_label, p_item_set, p_audience)
  on conflict (org_id, slug) do update
     set instrument_version_id = excluded.instrument_version_id,
         locale                = excluded.locale,
         item_set              = excluded.item_set,
         audience              = excluded.audience,
         active                = true
  returning c.id into v_camp;

  if v_wave.id is not null then
    insert into wave_adoptions (wave_id, org_id, campaign_id, adopted_by)
    values (v_wave.id, v_org.id, v_camp, auth.uid())
    on conflict (wave_id, org_id) do update set campaign_id = excluded.campaign_id;
  end if;

  -- Only log when someone acted for a house that is not their own. Logging a
  -- youth pastor editing their own survey would bury the entries that matter.
  if v_auth <> 'own_organisation' then
    insert into campaign_action_log (actor, org_id, authority, action, detail)
    values (auth.uid(), v_org.id, v_auth, 'campaign_upsert',
            jsonb_build_object('audience', p_audience, 'item_set', p_item_set,
                               'wave', v_wave.short_name));
  end if;

  return jsonb_build_object(
    'campaign_id', v_camp,
    'authority',   v_auth,
    'audience',    p_audience,
    'item_set',    p_item_set,
    'links',       org_links(v_org.short_name)
  );
end;
$$;

grant execute on function public.campaign_upsert(text, text, text, text, text, text) to authenticated;

-- ----------------------------------------------------------------------------
-- 5 · wave_upsert — convening.
-- ----------------------------------------------------------------------------
create or replace function public.wave_upsert(
  p_short_name   text,
  p_name         text,
  p_item_set     text default 'core',
  p_audiences    text[] default array['community','public']::text[],
  p_locales      text[] default array['en']::text[],
  p_opens_on     date default null,
  p_closes_on    date default null,
  p_network      text default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_role text := my_role(); v_net public.networks%rowtype; v_iv uuid; v_id uuid;
begin
  if v_role not in ('admin', 'collab') and p_network is null then
    raise exception 'only the Collab or an administrator may convene coalition-wide';
  end if;

  if p_network is not null then
    select * into v_net from networks n where n.short_name = lower(btrim(p_network));
    if not found then raise exception 'network not found'; end if;
    if v_role <> 'admin' and not exists (
      select 1 from network_members_users u
       where u.network_id = v_net.id and u.user_id = auth.uid() and u.status = 'active'
    ) then raise exception 'not authorised for this network'; end if;
  end if;

  select id into v_iv from instrument_versions where status = 'active'
   order by created_at desc limit 1;
  if v_iv is null then raise exception 'no active instrument version'; end if;

  insert into waves as w
    (short_name, name, instrument_version_id, item_set, audiences, locales,
     opens_on, closes_on, convened_by_network_id, convened_by)
  values
    (lower(btrim(p_short_name)), p_name, v_iv, p_item_set, p_audiences, p_locales,
     p_opens_on, p_closes_on, v_net.id, auth.uid())
  on conflict (short_name) do update
     set name       = excluded.name,
         item_set   = excluded.item_set,
         audiences  = excluded.audiences,
         locales    = excluded.locales,
         opens_on   = excluded.opens_on,
         closes_on  = excluded.closes_on
  returning w.id into v_id;

  return jsonb_build_object('wave_id', v_id, 'short_name', lower(btrim(p_short_name)));
end;
$$;

grant execute on function public.wave_upsert(text, text, text, text[], text[], date, date, text) to authenticated;

-- ----------------------------------------------------------------------------
-- 6 · my_context — what the console needs to route.
--
-- One round trip on load: who am I, what tier, and which houses am I inside.
-- Without this the console would have to guess its own shape from failures.
-- ----------------------------------------------------------------------------
create or replace function public.my_context()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then return jsonb_build_object('signed_in', false); end if;

  return jsonb_build_object(
    'signed_in', true,
    'email',     (select email from app_users where id = v_uid),
    'role',      my_role(),
    'orgs',      coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', o.short_name, 'name', o.name, 'is_demo', o.is_demo)
             order by o.name)
        from org_members m join organisations o on o.id = m.org_id
       where m.user_id = v_uid and m.status = 'active'), '[]'::jsonb),
    'networks',  coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', n.short_name, 'name', n.name, 'kind', n.kind)
             order by n.name)
        from network_members_users u join networks n on n.id = u.network_id
       where u.user_id = v_uid and u.status = 'active'), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.my_context() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 7 · Band A at the other three tiers.
--
-- A worklist, not a dashboard: every row is something waiting on a person. If
-- one of these returns empty, nobody is blocked — which is why they are
-- allowed to be empty and the other bands are not.
-- ----------------------------------------------------------------------------
create or replace function public.org_worklist(p_short_name text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype; v_items jsonb := '[]'::jsonb; v_n bigint;
begin
  select * into v_org from organisations o where o.short_name = lower(btrim(p_short_name));
  if not found then raise exception 'organisation not found'; end if;
  if field_authority(v_org.id) is null then
    raise exception 'not authorised for this organisation';
  end if;

  if not exists (select 1 from campaigns c where c.org_id = v_org.id and c.active) then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', 'Your survey is not live yet', 'action', 'Finish setup');
  end if;

  if v_org.logo_url is null then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', 'Your logo is not set — respondents see ours', 'action', 'Upload');
  end if;

  if v_org.welcome_message is null or v_org.closing_message is null then
    v_items := v_items || jsonb_build_object(
      'urgency', 'low', 'label', 'Your welcome and closing messages are the defaults', 'action', 'Edit');
  end if;

  select count(*) into v_n
    from responses r join sessions s on s.id = r.session_id
    join campaigns c on c.id = s.campaign_id
   where c.org_id = v_org.id;

  if v_n = 0 and exists (select 1 from campaigns c where c.org_id = v_org.id and c.active) then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', 'Your survey is live but nobody has answered yet', 'action', 'Share the link');
  end if;

  return jsonb_build_object(
    'org',       jsonb_build_object('short_name', v_org.short_name, 'name', v_org.name,
                                    'is_demo', v_org.is_demo),
    'responses', v_n,
    'links',     org_links(v_org.short_name),
    'items',     v_items
  );
end;
$$;

create or replace function public.network_worklist(p_short_name text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_net public.networks%rowtype; v_items jsonb := '[]'::jsonb; v_c bigint;
begin
  select * into v_net from networks n where n.short_name = lower(btrim(p_short_name));
  if not found then raise exception 'network not found'; end if;
  if my_role() <> 'admin' and not exists (
    select 1 from network_members_users u
     where u.network_id = v_net.id and u.user_id = auth.uid() and u.status = 'active'
  ) then raise exception 'not authorised for this network'; end if;

  select count(*) into v_c from network_members nm
    where nm.network_id = v_net.id
      and not exists (select 1 from campaigns c where c.org_id = nm.org_id and c.active);
  if v_c > 0 then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', v_c || ' member' || case when v_c = 1 then '' else 's' end
        || ' have not fielded', 'action', 'Send the link');
  end if;

  select count(*) into v_c from network_members nm
    where nm.network_id = v_net.id and not nm.shares_index;
  if v_c > 0 then
    v_items := v_items || jsonb_build_object(
      'urgency', 'low', 'label', v_c || ' member' || case when v_c = 1 then ' has' else 's have' end
        || ' not consented to share upward — you see them in the aggregate only',
      'action', 'Ask');
  end if;

  -- The network itself is an organisation only once it has chosen to be one.
  if not exists (
    select 1 from network_members nm join organisations o on o.id = nm.org_id
     where nm.network_id = v_net.id and o.short_name <> v_net.short_name
       and o.name = v_net.name
  ) then
    v_items := v_items || jsonb_build_object(
      'urgency', 'low',
      'label', v_net.name || ' cannot field its own survey yet — it exists as a network, not an organisation',
      'action', 'Create it');
  end if;

  return jsonb_build_object(
    'network', jsonb_build_object('short_name', v_net.short_name, 'name', v_net.name,
                                  'kind', v_net.kind),
    'items',   v_items
  );
end;
$$;

create or replace function public.collab_worklist()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_items jsonb := '[]'::jsonb; v_gate int; v_c bigint;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'not authorised';
  end if;

  v_gate := setting_int('critical_mass_gate', 400);

  -- Coverage, not volume. The same sixty organisations spread across forty
  -- countries unlocks nothing; concentrated in ten it unlocks all ten. So the
  -- worklist ranks by who is CLOSEST to a benchmark, not by who has the most.
  v_items := (
    select coalesce(jsonb_agg(jsonb_build_object(
             'urgency', 'high',
             'label', x.country || ' is ' || (v_gate - x.completions)
                      || ' completions from its first benchmark',
             'meta', x.completions || ' / ' || v_gate,
             'action', 'See who can close it')
           order by x.completions desc), '[]'::jsonb)
      from (
        select s.country, count(*) as completions
          from sessions s
          join campaigns c on c.id = s.campaign_id
          join organisations o on o.id = c.org_id
         where s.completed and o.is_demo = false and s.country is not null
         group by s.country
        having count(*) < v_gate
      ) x
  );

  select count(*) into v_c
    from organisations o
   where o.is_demo = false
     and not exists (select 1 from campaigns c where c.org_id = o.id and c.active);
  if v_c > 0 then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high',
      'label', v_c || ' organisation' || case when v_c = 1 then '' else 's' end
        || ' joined and never fielded', 'action', 'Nudge');
  end if;

  return jsonb_build_object(
    'gate',  v_gate,
    'waves', coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', w.short_name, 'name', w.name, 'item_set', w.item_set,
               'audiences', w.audiences, 'opens_on', w.opens_on, 'closes_on', w.closes_on,
               'adopted', (select count(*) from wave_adoptions a where a.wave_id = w.id))
             order by w.created_at desc)
        from waves w where w.is_demo = false), '[]'::jsonb),
    'items', v_items
  );
end;
$$;

grant execute on function public.org_worklist(text)     to authenticated;
grant execute on function public.network_worklist(text) to authenticated;
grant execute on function public.collab_worklist()      to authenticated;

-- ----------------------------------------------------------------------------
-- 8 · The organisations a caller may field for. Powers step 00 of the wizard.
-- ----------------------------------------------------------------------------
create or replace function public.fieldable_orgs()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_role text;
begin
  if v_uid is null then return '[]'::jsonb; end if;
  v_role := my_role();

  return coalesce((
    select jsonb_agg(x order by x->>'name')
      from (
        select distinct on (o.id) jsonb_build_object(
                 'short_name', o.short_name,
                 'name',       o.name,
                 'is_demo',    o.is_demo,
                 'authority',  field_authority(o.id)) as x
          from organisations o
         where field_authority(o.id) is not null
           -- An administrator may field for anyone, but listing every sandbox
           -- organisation would bury the live ones that matter.
           and (v_role not in ('admin','collab') or o.is_demo = false)
      ) s), '[]'::jsonb);
end;
$$;

grant execute on function public.fieldable_orgs() to authenticated;


-- ─── 0015_fix_intelligence_data_contract.sql ───────────────────────────

-- ============================================================================
-- NGJFI platform — fix the collab_intelligence() data contract regression
-- introduced by 0009_data_spaces.sql (migration 0015)
--
-- ROOT CAUSE OF THE "Application error: a client-side exception has occurred"
-- crash on /intelligence and /demo/intelligence:
--
-- 0009 rewrote collab_intelligence() and collab_intelligence_demo() to add the
-- is_demo split (a real and necessary fix — demo data must never contaminate
-- the real global view). Its own comment claims "same return shape, so
-- nothing in the app changes except what it is allowed to see." That was not
-- accurate. Three things changed silently:
--
--   1. The summary object's key changed from 'totals' (0005, and still what
--      src/components/index/IntelligenceView.tsx reads) to 'headline'. The
--      component does `d.totals.responses` with no optional chaining — once
--      `published` data as actually returned, `d.totals` is `undefined` and
--      that line throws a TypeError, which Next.js surfaces as the generic
--      "Application error" screen. /demo/intelligence hits this on every
--      load, because collab_intelligence_demo() has no publish gate at all.
--   2. 'trend' and 'findings' were dropped entirely from both functions —
--      the "Movement over time" and "What the data reveals" sections on
--      /intelligence silently stopped rendering (no crash, just missing).
--   3. 'countries[].tiers' (used to colour the tier-by-tier map) was dropped
--      — only 'country' and 'n' remained, so the map always shows every
--      country as "no data" grey regardless of the selected tier.
--
-- This migration keeps the one thing 0009 needed to add (is_demo filtering)
-- and restores everything 0005 used to return on top of it. No frontend
-- change is required — IntelligenceView.tsx already expects this exact shape.
-- ============================================================================

create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; v_gate int; v_total bigint; v_publish boolean;
begin
  v_gate    := setting_int('critical_mass_gate', 400);
  v_publish := setting_bool('publish_global_view', false);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  -- Never overclaim. Below the gate there is no global picture to report.
  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'completions', v_total,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0)
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false          -- the line 0009 exists for; kept
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                   where tier = 'multiplication' and age_band is not null group by age_band) a),
    'regions', (select jsonb_agg(jsonb_build_object('region', region, 'index', m, 'responses', n) order by m desc) from
                 (select region, round(avg(normalized),1) m, count(distinct sid) n from r where region is not null group by region) g),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b),
    -- Only geographies past the gate are ever named with a score — same rule
    -- 0009 applied, now carrying per-tier detail so the map can switch tiers.
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Demo mirror. Same restoration, demo space, no publish gate (the sandbox is
-- always "on" by design — see 0006 / 0009).
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true           -- the fiction, aggregated only within itself
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                   where tier = 'multiplication' and age_band is not null group by age_band) a),
    'regions', (select jsonb_agg(jsonb_build_object('region', region, 'index', m, 'responses', n) order by m desc) from
                 (select region, round(avg(normalized),1) m, count(distinct sid) n from r where region is not null group by region) g),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;
  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Verify: run against a project with demo data seeded.
--   select public.collab_intelligence_demo() -> 'totals';        -- populated
--   select public.collab_intelligence_demo() -> 'trend';         -- non-null if >1 year of demo data
--   select public.collab_intelligence_demo() -> 'findings';      -- populated
--   select public.collab_intelligence_demo() -> 'countries' -> 0 -> 'tiers'; -- populated
-- ============================================================================


-- ─── 0016_org_activation_status.sql ────────────────────────────────────

-- ============================================================================
-- The Jesus Index — organisation activation status (migration 0016)
--
-- Item 5 from the batch request: "toggle activation status (open, pause, or
-- shut down access) for any organization space." campaigns already had an
-- `active` flag (one campaign, one link), but nothing let an administrator
-- pause an ORGANISATION as a whole — every campaign it owns, in one action,
-- without having to find and flip each one.
-- ============================================================================

alter table public.organisations
  add column if not exists status text not null default 'active'
    check (status in ('active', 'paused', 'closed'));

comment on column public.organisations.status is
  'active: normal. paused: existing links stop accepting new sessions, reversible, org-visible. closed: same effect, intended as durable — the two are the same mechanism, status is the only difference.';

-- ----------------------------------------------------------------------------
-- start_session() now also refuses on behalf of a paused/closed organisation,
-- not just an inactive campaign. Two different, distinguishable messages, so
-- the frontend can tell a respondent something true rather than a generic
-- failure -- and so this is not confused with the campaign-level `active`
-- flag, which still means "this specific link," not "this organisation."
-- ----------------------------------------------------------------------------
create or replace function public.start_session(
  p_campaign_id uuid,
  p_age_band text default null,
  p_gender   text default null,
  p_country  text default null,
  p_city     text default null,
  p_locale   text default 'en',
  p_consent  jsonb default '{}'::jsonb
) returns uuid
language plpgsql security definer set search_path = public as $$
declare new_id uuid; v_org_status text;
begin
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;

  select o.status into v_org_status
  from campaigns c join organisations o on o.id = c.org_id
  where c.id = p_campaign_id;

  if v_org_status = 'paused' then
    raise exception 'organisation access is paused';
  elsif v_org_status = 'closed' then
    raise exception 'organisation access is closed';
  end if;

  insert into sessions (campaign_id, age_band, gender, country, city, locale, consent)
  values (p_campaign_id, p_age_band, p_gender, p_country, p_city,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb))
  returning id into new_id;
  return new_id;
end;
$$;

grant execute on function public.start_session(uuid,text,text,text,text,text,jsonb) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Admin-only status changes. Same shape as set_user_role() and
-- decide_access_request(): the check is the first line, and the action is
-- logged nowhere special because my_role() itself is the audit trail --
-- only an administrator's session can ever reach this branch.
-- ----------------------------------------------------------------------------
create or replace function public.set_org_status(p_short_name text, p_status text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can change an organisation''s status';
  end if;
  if p_status not in ('active', 'paused', 'closed') then
    raise exception 'status must be active, paused, or closed';
  end if;
  update organisations set status = p_status where short_name = p_short_name;
  if not found then
    raise exception 'no organisation with short_name %', p_short_name;
  end if;
end;
$$;

grant execute on function public.set_org_status(text, text) to authenticated;

-- ----------------------------------------------------------------------------
-- admin_worklist() gains status per organisation, and a fourth item: any org
-- an admin left paused/closed for more than a beat is worth a second look,
-- the same way "has a live survey and no responses" already is.
-- ----------------------------------------------------------------------------
create or replace function public.admin_worklist()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  if my_role() <> 'admin' then
    raise exception 'the worklist is for administrators';
  end if;

  select jsonb_build_object(
    'access_requests', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id, 'email', a.email, 'reason', a.reason,
        'status', a.status, 'created_at', a.created_at
      ) order by a.created_at desc)
      from access_requests a where a.status = 'requested'
    ), '[]'::jsonb),

    'people', coalesce((
      select jsonb_agg(jsonb_build_object('email', u.email, 'role', au.role) order by u.email)
      from app_users au join auth.users u on u.id = au.id
    ), '[]'::jsonb),

    -- Live organisations only. The 26 synthetic ones are not work.
    'organisations', coalesce((
      select jsonb_agg(jsonb_build_object(
        'short_name', o.short_name, 'name', o.name, 'country', o.country,
        'verified', o.verified, 'has_brand', (o.logo_url is not null or o.brand_color is not null),
        'status', o.status,
        'campaigns', (select count(*) from campaigns c where c.org_id = o.id),
        'responses', (
          select count(*) from responses r
          join sessions s on s.id = r.session_id
          join campaigns c on c.id = s.campaign_id
          where c.org_id = o.id
        )
      ) order by o.name)
      from organisations o where o.is_demo = false
    ), '[]'::jsonb),

    -- How close each country is to unlocking a benchmark for everyone in it.
    -- Concentration is the constraint, so this is the number that steers effort.
    'clusters', coalesce((
      select jsonb_agg(jsonb_build_object('country', country, 'completions', n, 'orgs', orgs)
                       order by n desc)
      from (
        select o.country, count(distinct s.id) n, count(distinct o.id) orgs
        from organisations o
        join campaigns c on c.org_id = o.id
        join sessions s on s.campaign_id = c.id
        where o.is_demo = false and o.country is not null
        group by o.country
      ) k
    ), '[]'::jsonb),

    'instrument', (
      select jsonb_build_object('version', iv.version, 'status', iv.status,
                                'items', (select count(*) from items i where i.instrument_version_id = iv.id))
      from instrument_versions iv where iv.status = 'active' limit 1
    ),

    'settings', coalesce((
      select jsonb_object_agg(key, value) from platform_settings
    ), '{}'::jsonb),

    'spaces', data_space_report()
  ) into result;

  return result;
end;
$$;

grant execute on function public.admin_worklist() to authenticated;

-- ----------------------------------------------------------------------------
-- org_worklist() gains the same status awareness. Paused/closed surfaces as a
-- Band A item -- the console already renders exactly this shape for "your
-- logo is not set" etc, so this needs no new UI, just a truthful item.
-- ----------------------------------------------------------------------------
create or replace function public.org_worklist(p_short_name text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype; v_items jsonb := '[]'::jsonb; v_n bigint;
begin
  select * into v_org from organisations o where o.short_name = lower(btrim(p_short_name));
  if not found then raise exception 'organisation not found'; end if;
  if field_authority(v_org.id) is null then
    raise exception 'not authorised for this organisation';
  end if;

  if v_org.status = 'paused' then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label',
      'Your access is paused by an administrator — your links stop accepting new responses until this is lifted',
      'action', 'Contact an administrator');
  elsif v_org.status = 'closed' then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label',
      'Your access is closed by an administrator — your links no longer accept new responses',
      'action', 'Contact an administrator');
  end if;

  if not exists (select 1 from campaigns c where c.org_id = v_org.id and c.active) then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', 'Your survey is not live yet', 'action', 'Finish setup');
  end if;

  if v_org.logo_url is null then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', 'Your logo is not set — respondents see ours', 'action', 'Upload');
  end if;

  if v_org.welcome_message is null or v_org.closing_message is null then
    v_items := v_items || jsonb_build_object(
      'urgency', 'low', 'label', 'Your welcome and closing messages are the defaults', 'action', 'Edit');
  end if;

  select count(*) into v_n
    from responses r join sessions s on s.id = r.session_id
    join campaigns c on c.id = s.campaign_id
   where c.org_id = v_org.id;

  if v_n = 0 and exists (select 1 from campaigns c where c.org_id = v_org.id and c.active) then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high', 'label', 'Your survey is live but nobody has answered yet', 'action', 'Share the link');
  end if;

  return jsonb_build_object(
    'org',       jsonb_build_object('short_name', v_org.short_name, 'name', v_org.name,
                                    'is_demo', v_org.is_demo, 'status', v_org.status),
    'responses', v_n,
    'links',     org_links(v_org.short_name),
    'items',     v_items
  );
end;
$$;

grant execute on function public.org_worklist(text) to authenticated;


-- ─── 0017_org_benchmark_comparison.sql ─────────────────────────────────

-- ============================================================================
-- The Jesus Index — org-facing benchmark comparison (migration 0017)
--
-- Item 7 from the batch request: a comparison toggle on an org's own
-- dashboard, contrasting their result against a country baseline and a
-- global baseline. Same critical-mass discipline as collab_intelligence():
-- a number is never shown for a geography that has not passed the gate, and
-- every figure that IS shown carries its own n.
--
-- Deliberately excludes the requesting org's own responses from whichever
-- baseline it is being compared against — "how do you compare to others",
-- not "how do you compare to a pool you are already part of".
-- ============================================================================

create or replace function public.org_benchmark(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_gate int;
  v_publish_global boolean;
  v_country_n bigint;
  v_country_tiers jsonb;
  v_country_index numeric;
  v_global_n bigint;
  v_global_tiers jsonb;
  v_global_index numeric;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_gate := setting_int('critical_mass_gate', 400);
  v_publish_global := setting_bool('publish_global_view', false);

  -- Country baseline: same country, live space, every org except this one.
  if v_org.country is not null then
    with country_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.country = v_org.country
        and o.id <> v_org.id
        and rsp.normalized is not null
    )
    select
      (select count(distinct sid) from country_r),
      (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from country_r group by tier) t)
    into v_country_n, v_country_tiers;
  end if;

  if v_country_n >= v_gate then
    select round(avg(value::numeric),1) into v_country_index
    from jsonb_each_text(coalesce(v_country_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_country_tiers := null;
  end if;

  -- Global baseline: every country, live space, every org except this one —
  -- gated on BOTH the critical-mass count and the separate publish_global_view
  -- switch, matching collab_intelligence()'s own public-facing gate. A number
  -- not fit to publish on /intelligence should not reach an org privately either.
  if v_publish_global then
    with global_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.id <> v_org.id
        and rsp.normalized is not null
    )
    select
      (select count(distinct sid) from global_r),
      (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from global_r group by tier) t)
    into v_global_n, v_global_tiers;
  end if;

  if v_global_n >= v_gate then
    select round(avg(value::numeric),1) into v_global_index
    from jsonb_each_text(coalesce(v_global_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_global_tiers := null;
  end if;

  return jsonb_build_object(
    'gate', v_gate,
    'country', jsonb_build_object(
      'geography', v_org.country,
      'available', v_country_n >= v_gate,
      'n', coalesce(v_country_n, 0),
      'index', v_country_index,
      'tiers', v_country_tiers
    ),
    'global', jsonb_build_object(
      'available', v_publish_global and v_global_n >= v_gate,
      'n', coalesce(v_global_n, 0),
      'index', v_global_index,
      'tiers', v_global_tiers
    )
  );
end;
$$;

grant execute on function public.org_benchmark(text) to authenticated;


-- ─── 0018_regional_map_layer.sql ───────────────────────────────────────

-- ============================================================================
-- NGJFI platform — regional heat map layer (migration 0018)
--
-- Items 6/8/7's remaining piece: the world map only ever showed individual
-- countries, positioned by a hand-placed pixel grid (TILES in
-- IntelligenceView.tsx) that only covers the ~26 demo countries. That's fine
-- for the sandbox but doesn't scale to a real organisation in a country
-- nobody hand-positioned. Regions (the 11 NXT Move regions, already a column
-- on organisations) don't have that problem — there are only 11 of them, so
-- the map can lay them out generically instead of by hardcoded pixel.
--
-- collab_intelligence() already returned a 'regions' array, but only a single
-- blended index — no per-tier breakdown, so the map's existing tier switcher
-- couldn't drive a regional view the way it already drives the country one.
-- This adds regions[].tiers, the same shape countries[].tiers already has.
--
-- Also closes a real gap while touching this code: regions were NEVER
-- critical-mass gated, unlike countries. A region with one small org in it
-- could be named with a score. Now gated identically.
-- ============================================================================

create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; v_gate int; v_total bigint; v_publish boolean;
begin
  v_gate    := setting_int('critical_mass_gate', 400);
  v_publish := setting_bool('publish_global_view', false);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'completions', v_total,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0)
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                   where tier = 'multiplication' and age_band is not null group by age_band) a),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_gate),
    -- Same gate as countries — a region is only ever named with a score once
    -- ITS OWN n passes the critical-mass threshold, never inherited from the
    -- global total being published.
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region and rn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- Demo mirror. Same addition, demo space, no gate (matches how countries
-- already work here — the sandbox is always "on" by design, see 0006/0009).
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb;
begin
  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m from r
                   where tier = 'multiplication' and age_band is not null group by age_band) a),
    'trend',   (select jsonb_agg(jsonb_build_object('year', yr, 'index', idx) order by yr) from
                 (select yr, round(avg(tm),1) idx from
                    (select extract(year from created_at)::int yr, tier, avg(normalized) tm
                       from r group by extract(year from created_at)::int, tier) a
                  group by yr) b),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;
  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;


-- ─── 0019_privacy_and_metadata_compliance.sql ──────────────────────────

-- ============================================================================
-- The Jesus Index — privacy & metadata compliance confirmation (migration 0019)
--
-- Response to the closing data-model review. Four separate changes:
--
--   1. Metadata narrowed to exactly what was approved: organisation, country
--      (region is derived from the org, never stored per-session), age band,
--      language, survey date, survey version. gender and city are DROPPED —
--      not just stopped in the UI, the columns themselves are gone.
--   2. A general small-group floor (min_group_n, default 10) alongside the
--      existing critical-mass gate (400, for naming a geography). The two
--      are different things: 400 is "is this claim big enough to publish",
--      10 is "is this specific number too small to show at all, to anyone,
--      ever" — a k-anonymity floor, not a publication threshold.
--   3. org_dashboard() now honours that floor: an organisation with fewer
--      than min_group_n completions sees its own count (never hidden — "of
--      those who completed the Index" needs the n to mean anything) but no
--      derived score, the same way a country below 400 gets no score on
--      /intelligence.
--   4. by_age on collab_intelligence()/_demo() gets the same floor per age
--      band — it was the one breakdown on that page with no group-size
--      check at all.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Metadata: drop what was never approved.
-- ----------------------------------------------------------------------------
alter table public.sessions drop column if exists gender;
alter table public.sessions drop column if exists city;

create or replace function public.set_session_context(
  p_session_id uuid, p_field text, p_value text
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;

  if p_field not in ('age_band', 'country') then
    raise exception 'field % is not settable from the survey', p_field;
  end if;

  if p_value is not null and length(p_value) > 64 then
    raise exception 'value too long for %', p_field;
  end if;

  if    p_field = 'age_band' then update sessions set age_band = p_value where id = p_session_id;
  elsif p_field = 'country'  then update sessions set country  = p_value where id = p_session_id;
  end if;
end;
$$;

grant execute on function public.set_session_context(uuid, text, text) to anon, authenticated;

-- start_session() drops the gender/city parameters it accepted but the
-- frontend never actually passed (session context is set per-item via
-- set_session_context, above, not at session creation) -- keeping them would
-- have been a live way to write metadata that no longer has a column.
--
-- RECONCILED with migration 0016 (organisation activation status): that
-- migration's own start_session() redefinition still had gender/city and
-- runs before this one (16 < 19), so without this, 0019 would have silently
-- reverted 0016's organisation-status check the moment both were applied in
-- sequence. This version carries both: the pause/closed guard from 0016,
-- and the gender/city removal from this migration.
create or replace function public.start_session(
  p_campaign_id uuid,
  p_age_band text default null,
  p_country  text default null,
  p_locale   text default 'en',
  p_consent  jsonb default '{}'::jsonb
) returns uuid
language plpgsql security definer set search_path = public as $$
declare new_id uuid; v_org_status text;
begin
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;

  select o.status into v_org_status
  from campaigns c join organisations o on o.id = c.org_id
  where c.id = p_campaign_id;

  if v_org_status = 'paused' then
    raise exception 'organisation access is paused';
  elsif v_org_status = 'closed' then
    raise exception 'organisation access is closed';
  end if;

  insert into sessions (campaign_id, age_band, country, locale, consent)
  values (p_campaign_id, p_age_band, p_country,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb))
  returning id into new_id;
  return new_id;
end;
$$;

grant execute on function public.start_session(uuid,text,text,text,jsonb) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 2. The small-group floor, alongside (not instead of) critical_mass_gate.
-- ----------------------------------------------------------------------------
insert into platform_settings (key, value, note)
values ('min_group_n', '10'::jsonb, 'Any group, filter, or organisation below this many respondents shows n but no derived score, anywhere on the platform. Separate from critical_mass_gate (400), which governs when a GEOGRAPHY may be named at all.')
on conflict (key) do nothing;

-- ----------------------------------------------------------------------------
-- 3. org_dashboard(): honour the floor. Also fixes a real pre-existing bug
-- caught while adding this -- 'n' was count(*) over response ROWS, not
-- count(distinct session), so a 3-respondent org answering a 24-item Index
-- reported n=72. That bug would have made a respondent-count gate meaningless,
-- so it's fixed here rather than filed separately.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb;
  v_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select count(distinct sid) into v_n from r;

  -- Below the floor: n is real and always shown ("of those who completed the
  -- Index" needs it to mean something) -- everything derived from it is not.
  if v_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', v_n,
    'suppressed', false,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z),
    'trend',   blended_trend(v_org.id, v_org.is_demo)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));
  return result;
end;
$$;

grant execute on function public.org_dashboard(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 4. by_age on collab_intelligence()/_demo(): the one breakdown on that page
-- with no group-size check at all until now. Everything else here is
-- identical to migration 0018 (regions[].tiers, the same-org region gate) --
-- only the by_age subquery and its new min_group_n variable are new.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; v_gate int; v_total bigint; v_publish boolean; v_min_group_n int;
begin
  v_gate         := setting_int('critical_mass_gate', 400);
  v_publish      := setting_bool('publish_global_view', false);
  v_min_group_n  := setting_int('min_group_n', 10);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'completions', v_total,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0)
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    -- min_group_n floor: an age band with too few respondents is omitted,
    -- not zero-filled -- the frontend already treats a missing key as "no
    -- data" for every other breakdown on this page.
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, false),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_gate),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region and rn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; v_min_group_n int;
begin
  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, true),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;
  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. Retention: row-level data gone after 24 months, anonymous aggregate
-- kept -- AND that aggregate is actually read by the trend charts, not just
-- written. "Row-level" means sessions and responses -- individual answers
-- tied to one respondent's visit. Before deleting a batch, this folds its
-- contribution into a permanent, already-anonymous yearly aggregate (org +
-- year + domain + tier -> mean + n) so "movement over time" keeps years that
-- have aged out of the raw tables. The merge is weighted by n, so running
-- this monthly and having it repeatedly touch the same org/year bucket as
-- more of that year ages past the cutoff stays mathematically correct, not
-- just additive.
--
-- is_demo is captured at archive time (not looked up live at read time)
-- specifically so a trend query never needs to trust that an archived row's
-- parent organisation still exists and is still correctly flagged -- the
-- live/demo space split, which this platform treats as close to sacred, is
-- baked into the row itself and survives independently.
--
-- Deliberately a callable function, not a database-level cron job — pg_cron
-- may not be enabled on every tier, and Jurie should be able to see it run
-- (or run it by hand) rather than have it fire silently. A scheduled
-- workflow calling this via the Management API, the same pattern the repo
-- already uses for the weekly keepalive, is the natural way to automate it
-- once someone wants that.
-- ----------------------------------------------------------------------------
create table if not exists public.retained_aggregates (
  org_id          uuid not null references public.organisations(id) on delete cascade,
  is_demo         boolean not null,
  year            int not null,
  question_domain text not null,
  tier            text not null,
  mean            numeric,
  n               int not null,
  updated_at      timestamptz not null default now(),
  primary key (org_id, year, question_domain, tier)
);

alter table public.retained_aggregates enable row level security;
-- No policies: only ever read via the security-definer RPCs below, same
-- posture as every other aggregate table on this platform.

create or replace function public.purge_stale_respondent_data(p_cutoff_months int default 24)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_cutoff timestamptz := now() - (p_cutoff_months || ' months')::interval;
  v_archived_rows int;
  v_deleted_sessions int;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can purge respondent data';
  end if;

  with stale as (
    select rsp.question_domain, rsp.tier, rsp.normalized,
           extract(year from s.created_at)::int as yr, c.org_id, o.is_demo
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where s.created_at < v_cutoff and rsp.normalized is not null
  ),
  agg as (
    select org_id, is_demo, yr, question_domain, tier, round(avg(normalized),1) m, count(*) n
    from stale group by org_id, is_demo, yr, question_domain, tier
  )
  insert into retained_aggregates (org_id, is_demo, year, question_domain, tier, mean, n)
  select org_id, is_demo, yr, question_domain, tier, m, n from agg
  on conflict (org_id, year, question_domain, tier) do update
    set mean = round(
          ((retained_aggregates.mean * retained_aggregates.n) + (excluded.mean * excluded.n))
          / nullif(retained_aggregates.n + excluded.n, 0), 1),
        n = retained_aggregates.n + excluded.n,
        updated_at = now();

  get diagnostics v_archived_rows = row_count;

  -- responses cascade-delete with their session (0001: on delete cascade)
  delete from sessions where created_at < v_cutoff;
  get diagnostics v_deleted_sessions = row_count;

  return jsonb_build_object(
    'cutoff', v_cutoff,
    'sessions_deleted', v_deleted_sessions,
    'aggregate_buckets_touched', v_archived_rows
  );
end;
$$;

grant execute on function public.purge_stale_respondent_data(int) to authenticated;

-- ----------------------------------------------------------------------------
-- Shared helper: a year-by-year index trend, blending live responses with
-- whatever's already been archived-and-deleted for the same years. One
-- function, called from org_dashboard() (p_org_id set) and both
-- collab_intelligence() variants (p_org_id null, p_is_demo chooses the
-- space). Centralised so the three trend queries can't quietly drift apart
-- the way start_session() just did across two branches.
--
-- DELIBERATELY NOT granted to anon/authenticated: it takes a raw org_id and
-- has no authorisation check of its own -- that check belongs to whichever
-- caller decided p_org_id was allowed. It only needs to be callable by the
-- functions below, which reach it as their own (already security-definer)
-- role, not as the original request's role -- granting it directly would
-- let anyone read any organisation's trend by guessing a uuid.
-- ----------------------------------------------------------------------------
create or replace function public.blended_trend(p_org_id uuid, p_is_demo boolean)
returns jsonb
language sql stable security definer set search_path = public as $$
  with live as (
    select extract(year from s.created_at)::int as yr, rsp.question_domain as dom, rsp.tier,
           avg(rsp.normalized) as m, count(*) as n
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = p_is_demo
      and (p_org_id is null or o.id = p_org_id)
    group by 1, 2, 3
  ),
  archived as (
    select year as yr, question_domain as dom, tier, mean as m, n
    from retained_aggregates
    where is_demo = p_is_demo
      and (p_org_id is null or org_id = p_org_id)
  ),
  combined as (
    select yr, dom, tier, m, n from live
    union all
    select yr, dom, tier, m, n from archived
  ),
  yearly_tier as (
    -- n-weighted, so a year straddling the retention cutoff (partly archived,
    -- partly still live) still produces one correct mean, not two competing ones.
    select yr, tier, sum(m * n) / nullif(sum(n), 0) as tm
    from combined group by yr, tier
  )
  select coalesce(jsonb_agg(jsonb_build_object('year', yr, 'index', round(idx::numeric, 1)) order by yr), '[]'::jsonb)
  from (select yr, avg(tm) as idx from yearly_tier group by yr) y;
$$;

-- No grant to anon/authenticated -- see note above. org_dashboard() and
-- collab_intelligence()/_demo() already own or run as a role that can call
-- it directly; that's the only path to it.


-- ─── 0020_country_critical_mass_tier.sql ───────────────────────────────

-- ============================================================================
-- The Jesus Index — tiered critical-mass gate: country vs. everything else
-- (migration 0020)
--
-- CLAUDE.md §3 non-negotiable #1 was updated: the critical-mass gate is now
-- explicitly TIERED by geography level, not one global number.
--
--   City/area level  — the existing gate, critical_mass_gate (400). Applies
--                       to naming an organisation, a region, or the platform
--                       as a whole (the "is there enough here to say anything
--                       at all" check already in collab_intelligence()).
--   Country level     — a SEPARATE, higher threshold. A country view only
--                       activates once that country's respondents reach
--                       country_critical_mass_gate (2000). Below that, the
--                       country stays hidden exactly like any other
--                       under-threshold geography — even if individual orgs
--                       or the org's region inside it have independently
--                       cleared their own, smaller gate. Each level is
--                       checked independently; clearing one says nothing
--                       about the other.
--
-- Before this migration, every call site reused critical_mass_gate (400) for
-- countries too — collab_intelligence()'s countries[] array, and
-- org_benchmark()'s country baseline. A country with as few as 400
-- respondents (plausibly one or two active orgs) could be named on
-- /intelligence and in an org's own benchmark comparison. That is exactly
-- the small-town-style over-disclosure risk the non-negotiable now calls out
-- explicitly, one level up: a country is a bigger bucket than a city, but a
-- handful of concentrated orgs can still make 400 respondents in one country
-- functionally identify which two or three organisations they came from.
--
-- Deliberately NOT touched:
--   * collab_intelligence_demo() — synthetic data is never gated by either
--     threshold, matching the platform's existing convention that the demo
--     space illustrates what the product looks like at scale rather than
--     enforcing real-world disclosure limits on invented respondents.
--   * regions[] — a region (11 NXT Move regions) is coarser than a country,
--     not finer, so it stays on critical_mass_gate (400), unchanged.
--   * the platform-wide "is anything published yet" check in
--     collab_intelligence() (v_total < v_gate) — that gates whether the page
--     shows anything at all, not whether one specific country is named.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. The new setting. Versioned config, per non-negotiable #3 — not a
-- constant baked into a function body.
-- ----------------------------------------------------------------------------
insert into platform_settings (key, value, note)
values (
  'country_critical_mass_gate',
  '2000'::jsonb,
  'Completed responses required from a single country before that country may be named with a score anywhere on the platform (collab_intelligence() countries[], org_benchmark()''s country baseline). Separate from and higher than critical_mass_gate (400), which continues to govern organisations, regions, and the platform-wide publish check. Clearing this says nothing about whether any city/org inside the country has cleared its own, smaller gate, or vice versa — the two levels are checked independently.'
)
on conflict (key) do nothing;

-- ----------------------------------------------------------------------------
-- 2. collab_intelligence(): countries[] now gated on the country threshold,
-- not the general one. Everything else (regions[], the top-level publish
-- check, funnel/domains/matrix/by_age/trend) is unchanged from 0019.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  result jsonb; v_gate int; v_country_gate int; v_total bigint; v_publish boolean; v_min_group_n int;
begin
  v_gate         := setting_int('critical_mass_gate', 400);
  v_country_gate := setting_int('country_critical_mass_gate', 2000);
  v_publish      := setting_bool('publish_global_view', false);
  v_min_group_n  := setting_int('min_group_n', 10);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'country_gate', v_country_gate,
      'completions', v_total,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0)
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'country_gate', v_country_gate,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, false),
    -- COUNTRY: gated on v_country_gate (2000), not v_gate. A country with
    -- 400-1999 respondents now shows in totals.countries (it's counted) but
    -- is never named with a score in this array until it independently
    -- clears the higher bar.
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_country_gate),
    -- REGION: unchanged, still v_gate (400) — coarser than a country, not finer.
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region and rn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    )
  ) into result;

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 3. org_benchmark(): the country baseline now needs v_country_gate (2000)
-- respondents from that country (excluding the requesting org's own, as
-- before), not the general 400. The global baseline is unchanged — it is not
-- "a geography" being named, it is the whole live population, and stays
-- behind the existing publish_global_view + critical_mass_gate pairing.
-- ----------------------------------------------------------------------------
create or replace function public.org_benchmark(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_gate int;
  v_country_gate int;
  v_publish_global boolean;
  v_country_n bigint;
  v_country_tiers jsonb;
  v_country_index numeric;
  v_global_n bigint;
  v_global_tiers jsonb;
  v_global_index numeric;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_gate           := setting_int('critical_mass_gate', 400);
  v_country_gate   := setting_int('country_critical_mass_gate', 2000);
  v_publish_global := setting_bool('publish_global_view', false);

  -- Country baseline: same country, live space, every org except this one.
  if v_org.country is not null then
    with country_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.country = v_org.country
        and o.id <> v_org.id
        and rsp.normalized is not null
    )
    select
      (select count(distinct sid) from country_r),
      (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from country_r group by tier) t)
    into v_country_n, v_country_tiers;
  end if;

  if v_country_n >= v_country_gate then
    select round(avg(value::numeric),1) into v_country_index
    from jsonb_each_text(coalesce(v_country_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_country_tiers := null;
  end if;

  -- Global baseline: every country, live space, every org except this one —
  -- gated on BOTH the critical-mass count and the separate publish_global_view
  -- switch, matching collab_intelligence()'s own public-facing gate. A number
  -- not fit to publish on /intelligence should not reach an org privately either.
  if v_publish_global then
    with global_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.id <> v_org.id
        and rsp.normalized is not null
    )
    select
      (select count(distinct sid) from global_r),
      (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from global_r group by tier) t)
    into v_global_n, v_global_tiers;
  end if;

  if v_global_n >= v_gate then
    select round(avg(value::numeric),1) into v_global_index
    from jsonb_each_text(coalesce(v_global_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_global_tiers := null;
  end if;

  return jsonb_build_object(
    'gate', v_gate,
    'country', jsonb_build_object(
      'geography', v_org.country,
      'available', v_country_n >= v_country_gate,
      'gate', v_country_gate,
      'n', coalesce(v_country_n, 0),
      'index', v_country_index,
      'tiers', v_country_tiers
    ),
    'global', jsonb_build_object(
      'available', v_publish_global and v_global_n >= v_gate,
      'n', coalesce(v_global_n, 0),
      'index', v_global_index,
      'tiers', v_global_tiers
    )
  );
end;
$$;

grant execute on function public.org_benchmark(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 4. data_space_report(): surface the new threshold alongside the existing
-- one so the admin console (and anyone auditing settings) sees both tiers,
-- not just one.
-- ----------------------------------------------------------------------------
create or replace function public.data_space_report()
returns jsonb
language sql security definer set search_path = public as $$
  with per as (
    select o.is_demo,
           count(distinct o.id)  as orgs,
           count(distinct s.id)  as sessions,
           count(rsp.id)         as responses
      from organisations o
      left join campaigns c on c.org_id = o.id
      left join sessions  s on s.campaign_id = c.id
      left join responses rsp on rsp.session_id = s.id
     group by o.is_demo
  )
  select jsonb_build_object(
    'live', coalesce((select jsonb_build_object('orgs', orgs, 'sessions', sessions, 'responses', responses)
                        from per where is_demo = false), jsonb_build_object('orgs',0,'sessions',0,'responses',0)),
    'demo', coalesce((select jsonb_build_object('orgs', orgs, 'sessions', sessions, 'responses', responses)
                        from per where is_demo = true),  jsonb_build_object('orgs',0,'sessions',0,'responses',0)),
    'gate', setting_int('critical_mass_gate', 400),
    'country_gate', setting_int('country_critical_mass_gate', 2000),
    'global_view_published', setting_bool('publish_global_view', false),
    'checked_at', now()
  );
$$;

grant execute on function public.data_space_report() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. collab_worklist(): the same inconsistency, caught by the same review.
-- This is the Collab-facing worklist ("Norway is 140 completions from its
-- first benchmark") — it is entirely ABOUT which countries are closing in on
-- a nameable benchmark, so it must use country_critical_mass_gate, not the
-- general 400. Left as 400, it would tell an admin a country is "done" at a
-- count the platform will then refuse to actually publish on /intelligence —
-- the worklist and the publish gate silently disagreeing with each other.
--
-- The returned 'gate' key keeps its name (no frontend change needed — Console
-- reads it generically as "the gate this worklist is about") but now carries
-- the country value. org/region readiness has no equivalent worklist item
-- today; if one is added later it should return its own key rather than
-- overload this one.
-- ----------------------------------------------------------------------------
create or replace function public.collab_worklist()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_items jsonb := '[]'::jsonb; v_gate int; v_c bigint;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'not authorised';
  end if;

  v_gate := setting_int('country_critical_mass_gate', 2000);

  -- Coverage, not volume. The same sixty organisations spread across forty
  -- countries unlocks nothing; concentrated in ten it unlocks all ten. So the
  -- worklist ranks by who is CLOSEST to a benchmark, not by who has the most.
  v_items := (
    select coalesce(jsonb_agg(jsonb_build_object(
             'urgency', 'high',
             'label', x.country || ' is ' || (v_gate - x.completions)
                      || ' completions from its first benchmark',
             'meta', x.completions || ' / ' || v_gate,
             'action', 'See who can close it')
           order by x.completions desc), '[]'::jsonb)
      from (
        select s.country, count(*) as completions
          from sessions s
          join campaigns c on c.id = s.campaign_id
          join organisations o on o.id = c.org_id
         where s.completed and o.is_demo = false and s.country is not null
         group by s.country
        having count(*) < v_gate
      ) x
  );

  select count(*) into v_c
    from organisations o
   where o.is_demo = false
     and not exists (select 1 from campaigns c where c.org_id = o.id and c.active);
  if v_c > 0 then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high',
      'label', v_c || ' organisation' || case when v_c = 1 then '' else 's' end
        || ' joined and never fielded', 'action', 'Nudge');
  end if;

  return jsonb_build_object(
    'gate',  v_gate,
    'waves', coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', w.short_name, 'name', w.name, 'item_set', w.item_set,
               'audiences', w.audiences, 'opens_on', w.opens_on, 'closes_on', w.closes_on,
               'adopted', (select count(*) from wave_adoptions a where a.wave_id = w.id))
             order by w.created_at desc)
        from waves w where w.is_demo = false), '[]'::jsonb),
    'items', v_items
  );
end;
$$;

grant execute on function public.collab_worklist() to authenticated;


-- ─── 0021_insight_layer_reporting.sql ──────────────────────────────────

-- ============================================================================
-- The Jesus Index — Drivers & Journey reporting (migration 0021)
--
-- CLAUDE.md non-negotiables #6 and #9: Drivers and Journey are unscored
-- ("insight layers") but they are still respondent data, and they were being
-- collected (instrument v3, PR #21/#23) with nowhere to see them — not on the
-- org dashboard, not on Collab Intelligence. This closes that gap:
--
--   #6 — "report them as aggregate option-selection rates only, never tied
--        to an individual, and gate them behind the same critical-mass rule
--        as scores."
--   #9 — "reported alongside the Index, not folded into it by default."
--
-- One new function, insight_aggregates(), computes option-selection rates
-- for every item tagged question_domain in ('drivers','journey'), scoped
-- either to one org or to a whole live/demo population. It is added as a new
-- top-level 'insights' key on org_dashboard(), collab_intelligence() and
-- collab_intelligence_demo() — never merged into 'tiers', 'domains', 'matrix'
-- or 'index', which stay exactly as they were. Non-negotiable #9 in the
-- database itself, not just convention: those three functions never read
-- question_domain in ('drivers','journey') anywhere in their score
-- computation, and this migration doesn't add any.
--
-- WHY OPTION COUNTS, NOT MEANS: Drivers/Journey items are multi_select
-- (respondents pick 0..N of a fixed list) — there is no numeric "mean" to a
-- set of choices, so the only honest aggregate is "what share of respondents
-- picked each option", per item, never per respondent.
--
-- PRIVACY: same floor as everywhere else. insight_aggregates() takes
-- min_group_n and, per item, returns n always (so "we asked this of N
-- people" is never hidden) but 'options' only once that item's own n clears
-- the floor — an item with fewer respondents than the floor (plausible here
-- specifically because Drivers/Journey sit behind an extra opt-in step,
-- continue_to_extras, so their n can be smaller than the org's overall
-- completions) shows n and nothing else, exactly like org_dashboard()'s
-- existing organisation-level suppression.
--
-- SCOPE, deliberately: org_dashboard_demo() (the signed-out /demo/dashboard
-- preview) is NOT touched here. It was already stale before this PR — it
-- never picked up 0019's min_group_n floor or the count(distinct session)
-- fix, and it computes trend inline instead of via blended_trend(). Bolting
-- insights onto it would mean reconciling all of that first, which is a
-- separate, pre-existing gap and not part of this change. The signed-out
-- demo preview will not show a Drivers/Journey panel until that's done.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. insight_aggregates(): the shared helper. Not granted to anon/authenticated
-- — same posture as blended_trend() — it takes a raw org_id with no
-- authorisation check of its own; that check belongs to whichever caller
-- decided p_org_id was allowed, and callers reach it as their own
-- (already security-definer) role.
-- ----------------------------------------------------------------------------
create or replace function public.insight_aggregates(
  p_org_id uuid, p_is_demo boolean, p_min_group_n int
)
returns jsonb
language sql stable security definer set search_path = public as $$
  with r as (
    select rsp.item_key, rsp.raw_value, s.id as sid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.question_domain in ('drivers', 'journey')
      and o.is_demo = p_is_demo
      and (p_org_id is null or o.id = p_org_id)
  ),
  -- n per item = respondents who reached and submitted it, even with an
  -- empty selection ("none of these") — same "n is always real" principle
  -- as org_dashboard()'s own suppression.
  item_n as (
    select item_key, count(distinct sid) as n from r group by item_key
  ),
  -- One row per (item, selected option, respondent). Defensive typeof guard:
  -- these items are multi_select today (a JSON array), but question_domain
  -- is versioned config, not a type guarantee — a future single_select or
  -- open_text item tagged into these domains must degrade to zero option
  -- rows rather than throw, since jsonb_array_elements_text errors on a
  -- non-array scalar.
  opt_counts as (
    select r.item_key, opt.value as option_value, count(distinct r.sid) as n
    from r,
      jsonb_array_elements_text(
        case when jsonb_typeof(r.raw_value) = 'array' then r.raw_value else '[]'::jsonb end
      ) as opt(value)
    group by r.item_key, opt.value
  )
  select coalesce(jsonb_object_agg(
    item_n.item_key,
    jsonb_build_object(
      'n', item_n.n,
      'options', case when item_n.n >= p_min_group_n
        then coalesce(
          (select jsonb_object_agg(oc.option_value, oc.n) from opt_counts oc where oc.item_key = item_n.item_key),
          '{}'::jsonb
        )
        else null end
    )
  ), '{}'::jsonb)
  from item_n;
$$;

-- ----------------------------------------------------------------------------
-- 2. org_dashboard(): add 'insights'. Below the org's own min_group_n floor,
-- everything is already suppressed (including, now, insights); above it,
-- insight_aggregates() applies its own per-item floor on top, since an
-- individual Drivers/Journey item's n can be smaller than the org's overall
-- completions (continue_to_extras is an opt-in step, not everyone who
-- finishes the Index says yes to the extras).
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb;
  v_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select count(distinct sid) into v_n from r;

  -- Below the floor: n is real and always shown ("of those who completed the
  -- Index" needs it to mean something) -- everything derived from it is not.
  if v_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', v_n,
    'suppressed', false,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z),
    'trend',   blended_trend(v_org.id, v_org.is_demo),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));
  return result;
end;
$$;

grant execute on function public.org_dashboard(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 3. collab_intelligence(): add 'insights', gated the same way the rest of
-- the page is — the early "not published yet" stub gets an empty object;
-- the real computation only runs once the platform-wide publish gate has
-- already passed, on top of which insight_aggregates() applies its own
-- per-item min_group_n floor.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  result jsonb; v_gate int; v_country_gate int; v_total bigint; v_publish boolean; v_min_group_n int;
begin
  v_gate         := setting_int('critical_mass_gate', 400);
  v_country_gate := setting_int('country_critical_mass_gate', 2000);
  v_publish      := setting_bool('publish_global_view', false);
  v_min_group_n  := setting_int('min_group_n', 10);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'country_gate', v_country_gate,
      'completions', v_total,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0),
      'insights',  '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'country_gate', v_country_gate,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, false),
    -- COUNTRY: gated on v_country_gate (2000), not v_gate. A country with
    -- 400-1999 respondents now shows in totals.countries (it's counted) but
    -- is never named with a score in this array until it independently
    -- clears the higher bar.
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_country_gate),
    -- REGION: unchanged, still v_gate (400) — coarser than a country, not finer.
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region and rn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    ),
    'insights', insight_aggregates(null, false, v_min_group_n)
  ) into result;

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. collab_intelligence_demo(): add 'insights'. No publish/critical-mass
-- gate here at all, matching every other field this function already
-- returns — synthetic data has never been gated, by existing convention
-- (see migration 0020). insight_aggregates()'s own min_group_n floor still
-- applies, since the demo data's per-item n can genuinely vary.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; v_min_group_n int;
begin
  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, true),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    ),
    'insights', insight_aggregates(null, true, v_min_group_n)
  ) into result;
  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;


-- ─── 0022_worklist_country_source.sql ──────────────────────────────────

-- ============================================================================
-- The Jesus Index — collab_worklist() country source, reconciled (migration 0022)
--
-- Flagged in the review that produced migrations 0020/0021 and left for a
-- separate change: collab_worklist() ranked countries by sessions.country
-- (the respondent's own self-reported demographic answer) while every other
-- geography query on the platform — collab_intelligence()'s countries[],
-- org_benchmark()'s country baseline, the regions rollups — uses
-- organisations.country (the organisation's registered country).
--
-- Two different things were both called "country" and silently disagreed:
-- a Kenyan respondent answering a UK-registered ministry's survey while
-- travelling would count toward Kenya in the worklist ("Kenya needs 40 more
-- completions") but toward the UK everywhere else the platform names a
-- country. Concentration is the whole point of this worklist's ranking
-- ("the same sixty organisations spread across forty countries unlocks
-- nothing; concentrated in ten it unlocks all ten") — a worklist counting a
-- different "country" than the gate it's steering toward can recommend
-- effort that never actually closes the gap collab_intelligence() checks.
--
-- Fix: collab_worklist() now uses organisations.country, matching
-- collab_intelligence() and org_benchmark(). This is the only change —
-- ranking logic, the "never fielded" nudge, and the returned shape are
-- otherwise identical to the version in migration 0014.
--
-- Deliberately NOT a schema change: sessions.country (the respondent's own
-- answer) still exists and is still collected — this migration only changes
-- which "country" collab_worklist() reads for its own ranking, to agree with
-- the rest of the platform. Whether a future rollup should ever use the
-- respondent's self-reported country instead of the organisation's is a
-- separate, larger question this migration deliberately does not settle.
-- ============================================================================

create or replace function public.collab_worklist()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_items jsonb := '[]'::jsonb; v_gate int; v_c bigint;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'not authorised';
  end if;

  v_gate := setting_int('country_critical_mass_gate', 2000);

  -- Coverage, not volume. The same sixty organisations spread across forty
  -- countries unlocks nothing; concentrated in ten it unlocks all ten. So the
  -- worklist ranks by who is CLOSEST to a benchmark, not by who has the most.
  --
  -- o.country, not s.country: this must count completions the same way
  -- collab_intelligence()'s countries[] does, or "Kenya is 40 away" can
  -- describe a gap that closing doesn't actually close.
  v_items := (
    select coalesce(jsonb_agg(jsonb_build_object(
             'urgency', 'high',
             'label', x.country || ' is ' || (v_gate - x.completions)
                      || ' completions from its first benchmark',
             'meta', x.completions || ' / ' || v_gate,
             'action', 'See who can close it')
           order by x.completions desc), '[]'::jsonb)
      from (
        select o.country, count(*) as completions
          from sessions s
          join campaigns c on c.id = s.campaign_id
          join organisations o on o.id = c.org_id
         where s.completed and o.is_demo = false and o.country is not null
         group by o.country
        having count(*) < v_gate
      ) x
  );

  select count(*) into v_c
    from organisations o
   where o.is_demo = false
     and not exists (select 1 from campaigns c where c.org_id = o.id and c.active);
  if v_c > 0 then
    v_items := v_items || jsonb_build_object(
      'urgency', 'high',
      'label', v_c || ' organisation' || case when v_c = 1 then '' else 's' end
        || ' joined and never fielded', 'action', 'Nudge');
  end if;

  return jsonb_build_object(
    'gate',  v_gate,
    'waves', coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', w.short_name, 'name', w.name, 'item_set', w.item_set,
               'audiences', w.audiences, 'opens_on', w.opens_on, 'closes_on', w.closes_on,
               'adopted', (select count(*) from wave_adoptions a where a.wave_id = w.id))
             order by w.created_at desc)
        from waves w where w.is_demo = false), '[]'::jsonb),
    'items', v_items
  );
end;
$$;

grant execute on function public.collab_worklist() to authenticated;


-- ─── 0023_reconcile_demo_dashboard.sql ─────────────────────────────────

-- ============================================================================
-- The Jesus Index — reconcile org_dashboard_demo() with org_dashboard() (migration 0023)
--
-- Flagged during the Drivers/Journey reporting review and left for a
-- separate change: org_dashboard_demo() (the signed-out /demo/dashboard
-- preview) was never updated when migration 0019 fixed org_dashboard() —
-- it drifted on three points:
--
--   1. No min_group_n floor. A demo org with a handful of synthetic
--      responses could still show a derived score, which is exactly the
--      suppression 0019 added everywhere else on the platform.
--   2. The same n-counting bug 0019 fixed in org_dashboard(): 'n' was
--      count(*) over response ROWS (one row per item answered), not
--      count(distinct session) — a 3-respondent demo org answering a
--      24-item Index reported n=72, not 3.
--   3. Trend computed inline from raw responses instead of via
--      blended_trend(), so a demo org's "movement over time" ignores
--      the retention-archive blending every other trend chart already
--      gets.
--
-- Fix: org_dashboard_demo()'s body is now structurally identical to
-- org_dashboard()'s (post-0021), with only the is_demo guard and the anon
-- grant kept — both of which are this function's entire reason to exist as
-- a separate sibling rather than reusing org_dashboard() directly. This
-- includes migration 0021's 'insights' key (Drivers/Journey option rates),
-- now that 0021 has merged — the demo preview should show the same panels
-- the real dashboard does, not a strict subset of them.
-- ============================================================================

create or replace function public.org_dashboard_demo(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype; result jsonb;
  v_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if not coalesce(v_org.is_demo, false) then
    raise exception 'demo preview is only available for demo organisations';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select count(distinct sid) into v_n from r;

  -- Same suppression as org_dashboard(): n is real and always shown,
  -- everything derived from it is not, below the floor.
  if v_n < v_min_group_n then
    return jsonb_build_object(
      'demo', true,
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'demo', true,
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', v_n,
    'suppressed', false,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z),
    'trend',   blended_trend(v_org.id, v_org.is_demo),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));
  return result;
end;
$$;

grant execute on function public.org_dashboard_demo(text) to anon, authenticated;


-- ─── 0024_schema_migrations_ledger.sql ─────────────────────────────────

-- ============================================================================
-- The Jesus Index — track which migrations have been applied (migration 0024)
--
-- Until 16 September 2026 nothing recorded what this database had actually run.
-- Every migration was applied by hand, and the only record that 0021 had landed
-- was that org_dashboard() answered with an 'insights' key. That works until the
-- day someone forgets, and then the deployed application calls a function that
-- does not exist with no way to tell from the outside.
--
-- JFI Publish now applies migrations itself and writes to this table. The table
-- is created here so it is part of the tracked schema rather than a thing that
-- exists only because a service made it once.
--
-- 'baselined' marks the twenty-three migrations that were applied by hand before
-- this existed. They were recorded, not re-run — re-running 0001 against a live
-- database is not a thing you do to prove a point.
--
-- Idempotent: safe to run against a database that already has the table.
-- ============================================================================

create table if not exists public.schema_migrations (
  filename    text primary key,
  checksum    text        not null,
  applied_at  timestamptz not null default now(),
  applied_by  text,
  baselined   boolean     not null default false
);

comment on table public.schema_migrations is
  'One row per applied migration file. Written by JFI Publish. baselined = true means the row records a migration applied by hand before automated application existed, and its SQL was never executed by the publisher.';

comment on column public.schema_migrations.checksum is
  'sha256 of the migration file as applied. A mismatch means the file was edited after the fact — the publisher refuses to proceed rather than guess which side is right.';

-- Deployment history is not public data. The service reaches this table through
-- the Management API, which bypasses RLS, so no policy is needed here.
revoke all on public.schema_migrations from anon, authenticated;


-- ─── 0025_reinstate_gender_and_city.sql ────────────────────────────────

-- ============================================================================
-- The Jesus Index — reinstate gender, add city/area (migration 0025)
--
-- Instrument v4 (Youth-Collab-Survey-Augmented_F.docx) asks both branches a
-- "What best describes your gender?" question and, separately, "In which
-- city or area do you live?" — reopening two decisions migration 0019 made
-- during the approved-metadata privacy review:
--
--   * gender was DROPPED there ("never approved"). v4 REINSTATES it: an
--     explicit, deliberate decision for this version, made by the person who
--     owns the instrument content, not a silent reversal of 0019. It is
--     still a single_select from a fixed, non-identifying option list
--     (male/female/other/prefer_not_say), still asked with no name/email/
--     precise location, and still reported only in aggregate — same posture
--     as every other demographic field.
--
--   * city was ALSO dropped there, and is ADDED BACK here — but this time
--     with the current project's non-negotiable #1 explicitly in mind: a
--     free-text city/area is a real re-identification risk for a small town,
--     independent of the existing country-level critical-mass gate (migration
--     0020). This migration only adds the column and lets it be written; the
--     CITY-LEVEL critical-mass gate that non-negotiable #1 requires before any
--     city-scoped figure is ever shown is NOT implemented here — no query in
--     this codebase groups by city yet, so there is nothing to gate. Flagged
--     explicitly so it isn't forgotten: build the city-tier gate (mirroring
--     0020's country-tier pattern) before any surface reports by city.
--
-- Both columns are exactly what they were before 0019 dropped them: coarse,
-- optional, respondent-supplied text/category, no PII, written the same way
-- age_band/country already are — through set_session_context(), never
-- start_session(), so nothing new is exposed to anon beyond an allow-listed
-- column write on a session the caller already owns implicitly (RLS on
-- sessions has no anon policies at all; this RPC is SECURITY DEFINER and
-- validates the session exists, same as today).
-- ============================================================================

alter table public.sessions add column if not exists gender text;
alter table public.sessions add column if not exists city   text; -- optional, coarse (city/area free text)

create or replace function public.set_session_context(
  p_session_id uuid, p_field text, p_value text
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;

  if p_field not in ('age_band', 'country', 'gender', 'city') then
    raise exception 'field % is not settable from the survey', p_field;
  end if;

  if p_value is not null and length(p_value) > 64 then
    raise exception 'value too long for %', p_field;
  end if;

  if    p_field = 'age_band' then update sessions set age_band = p_value where id = p_session_id;
  elsif p_field = 'country'  then update sessions set country  = p_value where id = p_session_id;
  elsif p_field = 'gender'   then update sessions set gender   = p_value where id = p_session_id;
  elsif p_field = 'city'     then update sessions set city     = p_value where id = p_session_id;
  end if;
end;
$$;

grant execute on function public.set_session_context(uuid, text, text) to anon, authenticated;


-- ─── 0026_exploration_index.sql ────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — the Exploration Index (migration 0026)
--
-- Instrument v4 gives respondents on the Unengaged branch (see
-- instrument.v4.json's version note) a full 24-item parallel measure, using
-- the SAME domain x tier cells as the official Index. The draft this was
-- built from says outright: "it does not make the scores equivalent." This
-- migration is the database half of honouring that: a second, completely
-- separate figure (the "Exploration Index"), computed the exact same way as
-- the official Index, that never contributes to it and is never summed or
-- averaged with it anywhere.
--
-- Mechanism: items.branch and responses.branch carry the instrument's own
-- `branch` tag ("engaged" | "unengaged" | null) through to every stored
-- response — the same pattern tier/question_domain already use (denormalised
-- onto the response row at write time, from the versioned instrument, never
-- hard-coded as a list of item keys in SQL). org_dashboard(),
-- collab_intelligence() and collab_intelligence_demo() then aggregate twice:
-- once excluding branch = 'unengaged' (unchanged behaviour — this is
-- 'index'/'tiers'/'domains'/'matrix', exactly as before), and once including
-- ONLY branch = 'unengaged' (new — 'exploration_index' etc.), and the two
-- are never combined.
--
-- src/lib/scoring.ts (the TS engine used for any client-side/dev computation)
-- got the identical split in the same PR.
-- ============================================================================

alter table public.items     add column if not exists branch text; -- 'engaged' | 'unengaged' | null
alter table public.responses add column if not exists branch text;

-- ----------------------------------------------------------------------------
-- 1. save_response(): carry the item's branch tag onto the response row,
-- exactly like tier/question_domain already are.
-- ----------------------------------------------------------------------------
create or replace function public.save_response(
  p_session_id uuid, p_item_key text, p_raw jsonb
) returns void
language plpgsql security definer set search_path = public as $$
declare v_item public.items%rowtype; v_iv uuid; v_norm numeric;
begin
  select c.instrument_version_id into v_iv
  from sessions s join campaigns c on c.id = s.campaign_id
  where s.id = p_session_id;
  if v_iv is null then raise exception 'session not found'; end if;

  select * into v_item from items where instrument_version_id = v_iv and key = p_item_key;
  if not found then raise exception 'unknown item %', p_item_key; end if;

  v_norm := public.ngjfi_normalize(v_item.type, v_item.scored, v_item.reverse_scored, v_item.scale, p_raw);

  insert into responses (session_id, item_id, item_key, raw_value, normalized, tier, question_domain, branch)
  values (p_session_id, v_item.id, p_item_key, p_raw, v_norm, v_item.tier, v_item.question_domain, v_item.branch)
  on conflict (session_id, item_id)
    do update set raw_value = excluded.raw_value, normalized = excluded.normalized, branch = excluded.branch;
end;
$$;

grant execute on function public.save_response(uuid, text, jsonb) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 2. org_dashboard(): exclude branch = 'unengaged' from the existing 'r' CTE
-- (so 'tiers'/'domains'/'matrix'/'index'/'items'/'n' behave exactly as
-- before — this is the defensive half of "never blended"), and add a second
-- 're' CTE + 'exploration_*' keys computed the identical way. Suppression:
-- the official figures keep their existing v_n / v_min_group_n gate,
-- unchanged; the exploration figures get their OWN independent v_explore_n
-- gate against the same v_min_group_n floor, since an org can clear one
-- without clearing the other.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb; result2 jsonb;
  v_n bigint; v_explore_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
  )
  select count(distinct sid) into v_n from r;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
  )
  select count(distinct sid) into v_explore_n from re;

  -- Below the floor: n is real and always shown ("of those who completed the
  -- Index" needs it to mean something) -- everything derived from it is not.
  -- The official and exploration figures are suppressed independently.
  if v_n < v_min_group_n and v_explore_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb,
      'exploration_n', v_explore_n, 'exploration_suppressed', true,
      'exploration_index', null, 'exploration_tiers', '{}'::jsonb,
      'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', v_n,
    'suppressed', v_n < v_min_group_n,
    'tiers',   case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t) end,
    'domains', case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d) end,
    'matrix',  case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y) end,
    'items',   case when v_n < v_min_group_n then '[]'::jsonb else
               (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, round(avg(normalized),1) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z) end,
    'trend',   blended_trend(v_org.id, v_org.is_demo),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  if v_n >= v_min_group_n then
    result := result || jsonb_build_object('index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('index', null);
  end if;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
  )
  select jsonb_build_object(
    'exploration_n', v_explore_n,
    'exploration_suppressed', v_explore_n < v_min_group_n,
    'exploration_tiers',   case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from re group by tier) t) end,
    'exploration_domains', case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from re group by question_domain) d) end,
    'exploration_matrix',  case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from re group by question_domain, tier) x
                  group by question_domain) y) end
  ) into result2;

  result := result || result2;

  if v_explore_n >= v_min_group_n then
    result := result || jsonb_build_object('exploration_index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('exploration_index', null);
  end if;

  return result;
end;
$$;

grant execute on function public.org_dashboard(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 3. collab_intelligence(): same split. 'funnel'/'domains'/'matrix' exclude
-- branch = 'unengaged' (defensive, matches 0021's own comment that these
-- three never read question_domain in ('drivers','journey') -- now also
-- true of branch = 'unengaged'). 'exploration_funnel'/'exploration_domains'/
-- 'exploration_matrix'/'exploration_index'/'exploration_n' are new, gated by
-- the same platform-wide publish/critical-mass gate as everything else on
-- this page (unlike org_dashboard(), there is no separate per-org floor
-- here to apply independently).
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  result jsonb; result2 jsonb; v_gate int; v_country_gate int; v_total bigint; v_publish boolean; v_min_group_n int;
begin
  v_gate         := setting_int('critical_mass_gate', 400);
  v_country_gate := setting_int('country_critical_mass_gate', 2000);
  v_publish      := setting_bool('publish_global_view', false);
  v_min_group_n  := setting_int('min_group_n', 10);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'country_gate', v_country_gate,
      'completions', v_total,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0),
      'insights',  '{}'::jsonb,
      'exploration_n', 0, 'exploration_index', null,
      'exploration_funnel', '{}'::jsonb, 'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
      and (rsp.branch is distinct from 'unengaged')
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'country_gate', v_country_gate,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, false),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_country_gate),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region and rn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    ),
    'insights', insight_aggregates(null, false, v_min_group_n)
  ) into result;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id as sid, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
      and rsp.branch = 'unengaged'
  )
  select jsonb_build_object(
    'exploration_n', (select count(distinct sid) from re),
    'exploration_funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from re group by tier) t),
    'exploration_domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from re group by question_domain) d),
    'exploration_matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from re group by question_domain, tier) x
                  group by question_domain) y)
  ) into result2;

  result := result || result2;

  result := result || jsonb_build_object(
    'exploration_index',
    case when (result->>'exploration_n')::bigint >= v_min_group_n
      then (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_funnel','{}'::jsonb))
              where key in ('exposure','response','formation','multiplication'))
      else null
    end
  );

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. collab_intelligence_demo(): same split, no publish/critical-mass gate
-- (matches every other field here, per 0021's own comment -- synthetic data
-- has never been gated).
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; result2 jsonb; v_min_group_n int;
begin
  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
      and (rsp.branch is distinct from 'unengaged')
  ),
  ctry_tier as (
    select country, tier, round(avg(normalized),1) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, round(avg(normalized),1) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, round(avg(normalized),1) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, true),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select round(avg(mm),1) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    ),
    'insights', insight_aggregates(null, true, v_min_group_n)
  ) into result;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id as sid, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
      and rsp.branch = 'unengaged'
  )
  select jsonb_build_object(
    'exploration_n', (select count(distinct sid) from re),
    'exploration_funnel',  (select jsonb_object_agg(tier, m) from (select tier, round(avg(normalized),1) m from re group by tier) t),
    'exploration_domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, round(avg(normalized),1) m from re group by question_domain) d),
    'exploration_matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, round(avg(normalized),1) m from re group by question_domain, tier) x
                  group by question_domain) y)
  ) into result2;

  result := result || result2;

  result := result || jsonb_build_object(
    'exploration_index',
    case when (result->>'exploration_n')::bigint >= v_min_group_n
      then (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_funnel','{}'::jsonb))
              where key in ('exposure','response','formation','multiplication'))
      else null
    end
  );

  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;


-- ─── 0027_fix_start_session_overload.sql ───────────────────────────────

-- ============================================================================
-- The Jesus Index — fix start_session() overload ambiguity (migration 0027)
--
-- PRE-EXISTING BUG, unrelated to v4: migration 0019 changed start_session()'s
-- signature from 7 params (p_campaign_id, p_age_band, p_gender, p_country,
-- p_city, p_locale, p_consent) to 5 (p_campaign_id, p_age_band, p_country,
-- p_locale, p_consent), dropping p_gender/p_city. `create or replace
-- function` only replaces a function with the identical argument signature,
-- so this did not replace the old 7-arg function -- it created a second,
-- overloaded start_session() alongside it. Nothing ever dropped the old one.
--
-- Result: PostgREST cannot resolve which overload a call to
-- rpc('start_session', { p_campaign_id, p_locale }) means (both accept those
-- two), and returns PGRST203 "Could not choose the best candidate function."
-- Every call to start_session() -- i.e. every attempt to begin the survey,
-- for every organisation -- has been failing since 0019 was applied.
--
-- Fix: drop the orphaned 7-arg overload. The 5-arg version from 0019 (and
-- carried forward unchanged by 0025's set_session_context() work) is the one
-- application code actually calls; it's the only one that should exist.
-- ============================================================================

drop function if exists public.start_session(uuid, text, text, text, text, text, jsonb);

-- Confirm exactly one start_session() remains, with the expected signature.
do $$
declare v_count int;
begin
  select count(*) into v_count
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname = 'start_session';

  if v_count <> 1 then
    raise exception 'expected exactly 1 start_session() after this migration, found %', v_count;
  end if;
end $$;


-- ─── 0028_distribution_links_and_admin_console.sql ─────────────────────

-- ============================================================================
-- The Jesus Index — distribution links ("rooms") + the admin org console
-- (migration 0028)
--
-- Everything from this PR's Supabase-touching work, as one migration: a
-- named, rename-able distribution link an org can hand out (with its own
-- active window), and the staff-facing admin console detail that reads it
-- back alongside an org's countries, responses and real sign-in members.
--
-- PART 1 — distribution links ("rooms"). Locked Phase 2 brief: an org can
-- create multiple named, rename-able distribution links, each with its own
-- active date/time window. Responses captured through a link aggregate to
-- that link's own scoped view AND roll up into the org's total (they are
-- still ordinary sessions on the org's existing campaign — a link only tags
-- which door a respondent came through). A link's own view is NEVER
-- compared to the Collab (CLAUDE.md: "compare to Collab" stays house-level
-- only) — nothing below returns a compare baseline for a link, by
-- construction.
--
-- SCORING: deliberately NOT included. The brief itself flags the room-level
-- minimum-n privacy gate as an open research question (should a room need
-- its own critical-mass floor before showing a score, same as orgs and
-- countries do?). Per an explicit decision on this PR, rooms ship with NO
-- scores yet — org_distribution_links() returns only a response count and a
-- place descriptor (aggregate, not tied to any one respondent's answers).
-- Add scoring once researchers set a real per-room threshold; until then
-- there is nothing here for a missing gate to fail to protect.
--
-- PLACES: "which cities and countries a link's responses came from," so an
-- org can see at a glance what spaces it's sending a link to. This reads
-- sessions.city/country (already collected as ordinary demographic
-- questions, same as everywhere else on the platform) as a DISTINCT list —
-- never a per-respondent row, never combined with an answer or a score. Not
-- shown to any org until the SAME privacy bar as everywhere else applies:
-- aggregate only, respondent stays anonymous.
--
-- PART 2 — the admin org console. Ports the locked "Admin Console" demo
-- (JFINDX Redesign Demo artifact, Admin.dc.html) into the real /build
-- console's existing Band D ("The roll"): clicking an organisation opens a
-- detail panel with its survey links (Community/Open + any rooms), which
-- countries it's reached, how many responses it's gathered, and who its
-- signed-in admins are — no password field anywhere, because JFINDX has
-- none; every sign-in is Supabase Auth's one-time email link.
--
-- Deliberately NOT a new "primary contact" field. The demo's mockup used
-- one, but this repo already has a real concept for that — org_members rows
-- (people who signed in and self-claimed access via join_org_by_domain(),
-- migration 0002) — and adding a second, parallel, staff-typed "contact"
-- field would duplicate that and could drift from who can actually sign in.
-- So admin_org_detail() surfaces the REAL members instead of inventing one.
-- An org with nobody signed in yet correctly shows an empty list, not a
-- fabricated contact.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. distribution_links
-- ----------------------------------------------------------------------------
create table if not exists public.distribution_links (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references public.organisations(id) on delete cascade,
  name         text not null,
  slug         text not null,
  -- Which of the org's two existing campaigns (community/open) this link
  -- feeds. Not a new instrument or scoring path — see CAMPAIGN_SLUG in
  -- src/components/survey/Survey.tsx. Config, not a hardcoded branch.
  audience     text not null default 'community' check (audience in ('community', 'public')),
  active_from  timestamptz,
  active_to    timestamptz,
  created_at   timestamptz not null default now(),
  created_by   uuid references auth.users(id),
  unique (org_id, slug)
);

alter table public.distribution_links enable row level security;

-- No direct client SELECT/INSERT policies: every read and write goes through
-- the security-definer RPCs below (org_distribution_links /
-- upsert_distribution_link / resolve_distribution_link / admin_org_detail),
-- matching this repo's existing convention (org_dashboard(), org_benchmark(),
-- etc. — never raw table access from the browser for anything org- or
-- respondent-scoped).
revoke all on public.distribution_links from anon, authenticated;

-- ----------------------------------------------------------------------------
-- 2. sessions gains an optional tag — which link (if any) a respondent came
-- through. Nullable: the two existing fixed audience links (community/open)
-- keep working exactly as before with no link at all.
-- ----------------------------------------------------------------------------
alter table public.sessions
  add column if not exists distribution_link_id uuid references public.distribution_links(id) on delete set null;

create index if not exists sessions_distribution_link_id_idx
  on public.sessions (distribution_link_id) where distribution_link_id is not null;

-- ----------------------------------------------------------------------------
-- 3. start_session(): drop the 5-arg version from 0019/0025 and recreate
-- with one new optional trailing param, p_distribution_link_slug. This MUST
-- be an explicit drop, not just create-or-replace — 0027 is exactly the bug
-- that happens when a signature changes without one (a silent second
-- overload, PostgREST then can't pick between them).
-- ----------------------------------------------------------------------------
drop function if exists public.start_session(uuid, text, text, text, jsonb);

create or replace function public.start_session(
  p_campaign_id uuid,
  p_age_band text default null,
  p_country  text default null,
  p_locale   text default 'en',
  p_consent  jsonb default '{}'::jsonb,
  p_distribution_link_slug text default null
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  new_id uuid;
  v_org_status text;
  v_org_id uuid;
  v_link_id uuid;
  v_now timestamptz := now();
begin
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;

  select o.status, o.id into v_org_status, v_org_id
  from campaigns c join organisations o on o.id = c.org_id
  where c.id = p_campaign_id;

  if v_org_status = 'paused' then
    raise exception 'organisation access is paused';
  elsif v_org_status = 'closed' then
    raise exception 'organisation access is closed';
  end if;

  if p_distribution_link_slug is not null then
    select l.id into v_link_id
    from distribution_links l
    where l.org_id = v_org_id and l.slug = p_distribution_link_slug;

    if v_link_id is null then
      raise exception 'link not found';
    end if;

    if not exists (
      select 1 from distribution_links l
      where l.id = v_link_id
        and (l.active_from is null or l.active_from <= v_now)
        and (l.active_to   is null or l.active_to   >= v_now)
    ) then
      raise exception 'link is not open right now';
    end if;
  end if;

  insert into sessions (campaign_id, age_band, country, locale, consent, distribution_link_id)
  values (p_campaign_id, p_age_band, p_country,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb), v_link_id)
  returning id into new_id;
  return new_id;
end;
$$;

grant execute on function public.start_session(uuid, text, text, text, jsonb, text) to anon, authenticated;

do $$
declare v_count int;
begin
  select count(*) into v_count
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname = 'start_session';

  if v_count <> 1 then
    raise exception 'expected exactly 1 start_session() after this migration, found %', v_count;
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- 4. resolve_distribution_link(): public, read-only — lets the respondent
-- survey route (jfindx.org/<org>/l/<link>) find which audience/instrument a
-- link feeds and whether it is currently open, WITHOUT exposing the table
-- directly or any response data.
-- ----------------------------------------------------------------------------
create or replace function public.resolve_distribution_link(p_org_slug text, p_link_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org_id uuid; v_link record; v_now timestamptz := now();
begin
  select id into v_org_id from organisations where slug = p_org_slug;
  if v_org_id is null then raise exception 'organisation not found'; end if;

  select * into v_link from distribution_links where org_id = v_org_id and slug = p_link_slug;
  if not found then raise exception 'link not found'; end if;

  return jsonb_build_object(
    'name', v_link.name,
    'audience', v_link.audience,
    'active_from', v_link.active_from,
    'active_to', v_link.active_to,
    'is_open', (v_link.active_from is null or v_link.active_from <= v_now)
           and (v_link.active_to   is null or v_link.active_to   >= v_now)
  );
end;
$$;

grant execute on function public.resolve_distribution_link(text, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. org_distribution_links(): the links panel an org sees on its own
-- dashboard — AND, since admin/collab staff need to read the exact same
-- list for any org from the admin console (part 2 below), authorised for
-- both: the org's own active members, or platform staff. No score of any
-- kind (see header note) — response count + a place descriptor only, both
-- plain aggregates.
--
-- NAMED DELIBERATELY NOT "org_links" — that name is already taken by
-- org_links(text) in migration 0011 (the two fixed community/open URLs an
-- org hands out; still used by campaign_upsert()-adjacent admin RPCs in
-- 0014/0016). `create or replace function public.org_links(text)` would have
-- silently REPLACED that function instead of erroring, since Postgres
-- overloads by argument type, not name or param name, and text = text. This
-- is the same class of bug migration 0027 had to fix for start_session() —
-- caught here before it shipped.
-- ----------------------------------------------------------------------------
create or replace function public.org_distribution_links(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_now timestamptz := now();
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or (
    not exists (select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active')
    and my_role() not in ('admin', 'collab')
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id,
      'name', l.name,
      'slug', l.slug,
      'audience', l.audience,
      'active_from', l.active_from,
      'active_to', l.active_to,
      'status', case
        when l.active_from is not null and l.active_from > v_now then 'scheduled'
        when l.active_to   is not null and l.active_to   < v_now then 'ended'
        else 'active'
      end,
      'n', coalesce(cnt.n, 0),
      -- Distinct "City, Country" (or just Country) strings this link's
      -- responses came from — an aggregate set, never a per-respondent row,
      -- never joined to an answer or a score. Capped at 8 so a room with many
      -- distinct places reads as a summary, not a directory; places_total
      -- carries the real count so the UI can say "+N more".
      'places', coalesce(places.list, '[]'::jsonb),
      'places_total', coalesce(places.total, 0)
    ) order by l.created_at desc)
    from distribution_links l
    left join (
      select s.distribution_link_id, count(*) n
      from sessions s
      where s.distribution_link_id is not null and s.completed
      group by s.distribution_link_id
    ) cnt on cnt.distribution_link_id = l.id
    left join lateral (
      select
        jsonb_agg(numbered.place order by numbered.place) filter (where numbered.rn <= 8) as list,
        max(numbered.rn) as total
      from (
        select distinct_places.place, row_number() over (order by distinct_places.place) as rn
        from (
          select distinct
                 trim(both ', ' from coalesce(s.city, '') ||
                      case when s.city is not null and s.country is not null then ', ' else '' end ||
                      coalesce(s.country, '')) as place
          from sessions s
          where s.distribution_link_id = l.id and s.completed and (s.city is not null or s.country is not null)
        ) distinct_places
      ) numbered
    ) places on true
    where l.org_id = v_org.id
  ), '[]'::jsonb);
end;
$$;

grant execute on function public.org_distribution_links(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 6. upsert_distribution_link(): create a new link, or rename/reschedule an
-- existing one (p_id supplied). Members only, own org only — creating and
-- editing links stays an org's own act, never something staff do on their
-- behalf from the admin console.
-- ----------------------------------------------------------------------------
create or replace function public.upsert_distribution_link(
  p_org_slug text,
  p_name text,
  p_slug text,
  p_id uuid default null,
  p_audience text default 'community',
  p_active_from timestamptz default null,
  p_active_to timestamptz default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_id uuid;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  if p_name is null or length(trim(p_name)) = 0 then raise exception 'name is required'; end if;
  if p_slug is null or p_slug !~ '^[a-z0-9][a-z0-9-]{0,63}$' then raise exception 'slug must be lowercase letters, numbers and hyphens'; end if;
  if p_audience not in ('community', 'public') then raise exception 'audience must be community or public'; end if;

  if p_id is not null then
    update distribution_links
       set name = trim(p_name), slug = p_slug, audience = p_audience,
           active_from = p_active_from, active_to = p_active_to
     where id = p_id and org_id = v_org.id
    returning id into v_id;
    if v_id is null then raise exception 'link not found'; end if;
  else
    insert into distribution_links (org_id, name, slug, audience, active_from, active_to, created_by)
    values (v_org.id, trim(p_name), p_slug, p_audience, p_active_from, p_active_to, v_uid)
    returning id into v_id;
  end if;

  return jsonb_build_object('id', v_id);
exception
  when unique_violation then
    raise exception 'a link with that URL already exists for this organisation';
end;
$$;

grant execute on function public.upsert_distribution_link(text, text, text, uuid, text, timestamptz, timestamptz) to authenticated;

-- ----------------------------------------------------------------------------
-- 7. admin_org_detail(p_org_slug): the staff-facing per-org summary behind
-- the admin console's "Links & access" panel. Admin or Collab tier only
-- (my_role(), same guard as admin_worklist()/collab_worklist()).
--
-- 'countries': distinct count + list of countries that org's respondents
-- reported — same count(distinct country) pattern collab_intelligence()
-- (migration 0021) already uses globally, scoped here to one org_id via
-- campaigns. This is aggregate geography, never a respondent row: no age,
-- no score, no city-level granularity returned here (city-level place
-- detail is what org_distribution_links()'s 'places' already covers, per
-- link, capped and aggregate — this stays coarser, at country level, for
-- the whole org at a glance).
--
-- 'responses': distinct COMPLETED SESSIONS, not response rows — matches
-- org_dashboard()'s own 'n', not admin_worklist()'s raw response-row count
-- (which is answers, not respondents, and would read as a much bigger,
-- more confusing number here).
--
-- 'members': org_members joined to app_users — the platform's one real
-- concept of "who can sign in to this org" (self-claimed via
-- join_org_by_domain()). No email is returned for anyone who is not an
-- active member of THIS org — this is not a platform-wide people list
-- (that's admin_worklist()'s existing 'people' key, unchanged).
-- ----------------------------------------------------------------------------
create or replace function public.admin_org_detail(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype; v_responses bigint; v_countries jsonb; v_country_count int;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'the org console is for administrators and the Collab';
  end if;

  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  select count(distinct s.id) into v_responses
    from sessions s
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and s.completed;

  select
    coalesce(jsonb_agg(x.country order by x.country), '[]'::jsonb),
    coalesce(count(*), 0)
  into v_countries, v_country_count
  from (
    select distinct s.country
    from sessions s
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and s.completed and s.country is not null
  ) x;

  return jsonb_build_object(
    'org', jsonb_build_object(
      'slug', v_org.slug,
      'short_name', v_org.short_name,
      'name', v_org.name,
      'website_domain', v_org.website_domain,
      'verified', v_org.verified,
      'status', v_org.status
    ),
    'responses', coalesce(v_responses, 0),
    'countries', v_countries,
    'countries_count', v_country_count,
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
        'name', coalesce(au.full_name, au.email),
        'email', au.email,
        'role', m.role,
        'status', m.status
      ) order by m.created_at)
      from org_members m
      join app_users au on au.id = m.user_id
      where m.org_id = v_org.id
    ), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.admin_org_detail(text) to authenticated;


-- ─── 0029_score_scale_1_to_5.sql ───────────────────────────────────────

-- ============================================================================
-- The Jesus Index — report scores on a 1–5 scale, not 0–100 (migration 0029)
--
-- Every scored item in the live instrument (instrument.v4.json) is a
-- likert_5 item, so "1–5" is not a rebrand of the same number — it is the
-- actual raw Likert mean of what respondents answered. A tier/domain/matrix
-- cell of "3.4" now means "the average answer across these items was a 3.4
-- on a 1–5 scale," which a researcher or ministry leader can read without
-- translation, the way "62.3 out of 100" never quite could.
--
-- What did NOT change, on purpose:
--   - ngjfi_normalize() and responses.normalized stay exactly as they were:
--     every response is still stored normalised to 0–100 internally. This
--     is deliberate, not an oversight — it is the one common scale that can
--     absorb yes_no/frequency items too if the instrument ever adds scored
--     ones (today it has none), it keeps every already-stored response
--     re-scorable without a backfill, and it keeps retained_aggregates
--     (the purge-and-archive table) internally consistent with freshly
--     computed live figures, so blended_trend() can keep blending them
--     together exactly as before.
--   - Every internal aggregation (avg(), the correlation in
--     findings.formation_corr/formation_mult_r2, the n-weighted blend in
--     blended_trend()) is computed on that same internal 0–100 figures,
--     completely unchanged. Correlation is scale-invariant under a linear
--     transform anyway, so formation_mult_r2/formation_corr need no change
--     at all.
--
-- What DID change: every function below that used to hand a 0–100 number to
-- a client now converts it to 1–5 at the exact point it becomes an output
-- value, via the new ngjfi_to_5() helper. Anywhere a number is DERIVED from
-- an already-converted value inside the same function (e.g. "index" is the
-- mean of four already-converted tier scores; a region's "index" is the
-- mean of its already-converted tier object) needed NO code change — the
-- transform is linear, so the mean of converted values equals the
-- converted mean, and that identity is relied on deliberately throughout
-- this migration rather than converting the same number twice.
--
-- SCORING_VERSION bumps from v0.1.0 to v0.2.0: the scoring MATH is
-- identical (same items, same weights, same aggregation), but what the
-- number returned to a client means changed, which is exactly the kind of
-- fact a report generated before vs. after this migration needs to be able
-- to tell apart. src/lib/scoring.ts gets the identical version bump.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 0. The single conversion point. new = 1 + (old / 100) * 4, rounded to one
-- decimal — the inverse of likert_5's own (v-1)/4*100 normalisation, so for
-- every currently-scored item this is exactly the raw Likert mean, not an
-- approximation of it.
-- ----------------------------------------------------------------------------
create or replace function public.ngjfi_to_5(p_v numeric)
returns numeric
language sql immutable as $$
  select case when p_v is null then null else round(1 + (p_v / 100.0) * 4, 1) end;
$$;

comment on function public.ngjfi_to_5(numeric) is
  'Converts an internal 0-100 normalised mean to the 1-5 scale every client-facing score is now reported on. Null-safe. Inverse of the likert_5 branch of ngjfi_normalize().';

-- ----------------------------------------------------------------------------
-- 1. org_dashboard() — tiers/domains/matrix/items and their exploration
-- twins are leaf outputs, converted. index/exploration_index are derived
-- from the (now-converted) tiers objects — unchanged, correct for free.
-- Structurally identical to migration 0026's version otherwise.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb; result2 jsonb;
  v_n bigint; v_explore_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
  )
  select count(distinct sid) into v_n from r;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
  )
  select count(distinct sid) into v_explore_n from re;

  if v_n < v_min_group_n and v_explore_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb,
      'exploration_n', v_explore_n, 'exploration_suppressed', true,
      'exploration_index', null, 'exploration_tiers', '{}'::jsonb,
      'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', v_n,
    'suppressed', v_n < v_min_group_n,
    'scale', 5,
    'tiers',   case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t) end,
    'domains', case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d) end,
    'matrix',  case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y) end,
    'items',   case when v_n < v_min_group_n then '[]'::jsonb else
               (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z) end,
    'trend',   blended_trend(v_org.id, v_org.is_demo),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  if v_n >= v_min_group_n then
    result := result || jsonb_build_object('index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('index', null);
  end if;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
  )
  select jsonb_build_object(
    'exploration_n', v_explore_n,
    'exploration_suppressed', v_explore_n < v_min_group_n,
    'exploration_tiers',   case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t) end,
    'exploration_domains', case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d) end,
    'exploration_matrix',  case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                  group by question_domain) y) end
  ) into result2;

  result := result || result2;

  if v_explore_n >= v_min_group_n then
    result := result || jsonb_build_object('exploration_index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('exploration_index', null);
  end if;

  return result;
end;
$$;

grant execute on function public.org_dashboard(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 2. org_dashboard_demo() — same treatment, structurally identical to 0023.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard_demo(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype; result jsonb;
  v_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if not coalesce(v_org.is_demo, false) then
    raise exception 'demo preview is only available for demo organisations';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select count(distinct sid) into v_n from r;

  if v_n < v_min_group_n then
    return jsonb_build_object(
      'demo', true,
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'demo', true,
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'n', v_n,
    'suppressed', false,
    'scale', 5,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'items',   (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z),
    'trend',   blended_trend(v_org.id, v_org.is_demo),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
       where key in ('exposure','response','formation','multiplication')));
  return result;
end;
$$;

grant execute on function public.org_dashboard_demo(text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 3. collab_intelligence() — funnel/domains/matrix/by_age/country+region
-- tiers/exploration_* are leaf outputs, converted. regions[].index is
-- derived from an already-converted tiers object — unchanged. mult_top/
-- mult_bottom ARE converted (they're displayed directly), which means the
-- formation_mult_r2/formation_corr/org_means (f, mm) intermediates stay on
-- the raw 0-100 scale throughout (untouched — correlation is scale
-- invariant, so this is correct either way), and the client-side ratio that
-- reads mult_top/mult_bottom needs its own fix — see IntelligenceView.tsx.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  result jsonb; result2 jsonb; v_gate int; v_country_gate int; v_total bigint; v_publish boolean; v_min_group_n int;
begin
  v_gate         := setting_int('critical_mass_gate', 400);
  v_country_gate := setting_int('country_critical_mass_gate', 2000);
  v_publish      := setting_bool('publish_global_view', false);
  v_min_group_n  := setting_int('min_group_n', 10);

  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space',     'live',
      'published', false,
      'reason',    case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate',      v_gate,
      'country_gate', v_country_gate,
      'completions', v_total,
      'scale', 5,
      'totals',    jsonb_build_object('responses', 0, 'orgs', 0, 'countries', 0, 'regions', 0, 'languages', 0),
      'insights',  '{}'::jsonb,
      'exploration_n', 0, 'exploration_index', null,
      'exploration_funnel', '{}'::jsonb, 'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
      and (rsp.branch is distinct from 'unengaged')
  ),
  ctry_tier as (
    select country, tier, ngjfi_to_5(avg(normalized)) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, ngjfi_to_5(avg(normalized)) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'live',
    'published', true,
    'gate', v_gate,
    'country_gate', v_country_gate,
    'scale', 5,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, false),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country and cn.n >= v_country_gate),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region and rn.n >= v_gate),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select ngjfi_to_5(avg(mm)) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select ngjfi_to_5(avg(mm)) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    ),
    'insights', insight_aggregates(null, false, v_min_group_n)
  ) into result;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id as sid, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
      and rsp.branch = 'unengaged'
  )
  select jsonb_build_object(
    'exploration_n', (select count(distinct sid) from re),
    'exploration_funnel',  (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t),
    'exploration_domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d),
    'exploration_matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                  group by question_domain) y)
  ) into result2;

  result := result || result2;

  result := result || jsonb_build_object(
    'exploration_index',
    case when (result->>'exploration_n')::bigint >= v_min_group_n
      then (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_funnel','{}'::jsonb))
              where key in ('exposure','response','formation','multiplication'))
      else null
    end
  );

  return result;
end;
$$;

grant execute on function public.collab_intelligence() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. collab_intelligence_demo() — same treatment as #3, is_demo = true.
-- ----------------------------------------------------------------------------
create or replace function public.collab_intelligence_demo()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare result jsonb; result2 jsonb; v_min_group_n int;
begin
  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized,
           s.age_band, s.locale, s.id as sid, s.created_at,
           o.region, o.country, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
      and (rsp.branch is distinct from 'unengaged')
  ),
  ctry_tier as (
    select country, tier, ngjfi_to_5(avg(normalized)) m from r where country is not null group by country, tier
  ),
  ctry_n as (
    select country, count(distinct sid) n from r where country is not null group by country
  ),
  rgn_tier as (
    select region, tier, ngjfi_to_5(avg(normalized)) m from r where region is not null group by region, tier
  ),
  rgn_n as (
    select region, count(distinct sid) n from r where region is not null group by region
  ),
  org_means as (
    select oid,
           avg(normalized) filter (where tier = 'formation') as f,
           avg(normalized) filter (where tier = 'multiplication') as mm
    from r group by oid
  )
  select jsonb_build_object(
    'space', 'demo',
    'published', true,
    'demo', true,
    'scale', 5,
    'totals', jsonb_build_object(
      'responses', (select count(distinct sid) from r),
      'orgs',      (select count(distinct oid) from r),
      'countries', (select count(distinct country) from r where country is not null),
      'regions',   (select count(distinct region) from r where region is not null),
      'languages', (select count(distinct locale) from r where locale is not null)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y),
    'by_age',  (select jsonb_object_agg(age_band, m) from
                 (select age_band, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n from r
                    where tier = 'multiplication' and age_band is not null
                    group by age_band having count(distinct sid) >= v_min_group_n) a),
    'trend',   blended_trend(null, true),
    'countries', (select jsonb_agg(jsonb_build_object('country', ct.country, 'n', cn.n, 'tiers', ct.tiers)) from
                   (select country, jsonb_object_agg(tier, m) tiers from ctry_tier group by country) ct
                   join ctry_n cn on cn.country = ct.country),
    'regions', (select jsonb_agg(jsonb_build_object('region', rt.region, 'n', rn.n, 'tiers', rt.tiers,
                                                     'index', (select round(avg(value::numeric),1) from jsonb_each_text(rt.tiers)
                                                               where key in ('exposure','response','formation','multiplication')))
                                 order by rn.n desc) from
                 (select region, jsonb_object_agg(tier, m) tiers from rgn_tier group by region) rt
                 join rgn_n rn on rn.region = rt.region),
    'findings', jsonb_build_object(
      'formation_mult_r2', (select round((corr(f, mm)^2)*100)::int from org_means where f is not null and mm is not null),
      'formation_corr',    (select round(corr(f, mm)::numeric, 2) from org_means where f is not null and mm is not null),
      'mult_top',          (select ngjfi_to_5(avg(mm)) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 4),
      'mult_bottom',       (select ngjfi_to_5(avg(mm)) from (select mm, ntile(4) over (order by mm) q from org_means where mm is not null) z where q = 1)
    ),
    'insights', insight_aggregates(null, true, v_min_group_n)
  ) into result;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id as sid, o.id as oid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = true
      and rsp.branch = 'unengaged'
  )
  select jsonb_build_object(
    'exploration_n', (select count(distinct sid) from re),
    'exploration_funnel',  (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t),
    'exploration_domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d),
    'exploration_matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                  group by question_domain) y)
  ) into result2;

  result := result || result2;

  result := result || jsonb_build_object(
    'exploration_index',
    case when (result->>'exploration_n')::bigint >= v_min_group_n
      then (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_funnel','{}'::jsonb))
              where key in ('exposure','response','formation','multiplication'))
      else null
    end
  );

  return result;
end;
$$;

grant execute on function public.collab_intelligence_demo() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. network_console() — funnel/domains and per-org index are leaf outputs.
-- ----------------------------------------------------------------------------
create or replace function public.network_console(p_short_name text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_net public.networks%rowtype; v_uid uuid := auth.uid(); result jsonb;
begin
  select * into v_net from networks where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'network not found'; end if;

  if my_role() <> 'admin' and not exists (
    select 1 from network_members_users m
     where m.network_id = v_net.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this network';
  end if;

  with mem as (
    select o.id, o.short_name, o.name, o.country, nm.shares_index
      from network_members nm join organisations o on o.id = nm.org_id
     where nm.network_id = v_net.id
  ),
  r as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id sid, m.id oid, m.shares_index
      from mem m
      join campaigns c on c.org_id = m.id
      join sessions s on s.campaign_id = c.id
      join responses rsp on rsp.session_id = s.id
     where rsp.normalized is not null
  )
  select jsonb_build_object(
    'network', jsonb_build_object('short_name', v_net.short_name, 'name', v_net.name, 'kind', v_net.kind),
    'members', (select count(*) from mem),
    'scale', 5,
    'headline', jsonb_build_object(
      'organisations', (select count(distinct oid) from r),
      'responses',     (select count(distinct sid) from r)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from
                 (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from
                 (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'organisations', coalesce((
      select jsonb_agg(jsonb_build_object(
        'short_name', m.short_name, 'name', m.name, 'country', m.country,
        'shares_index', m.shares_index,
        'index', case when m.shares_index then (
          select ngjfi_to_5(avg(x.normalized)) from r x where x.oid = m.id
        ) else null end,
        'responses', (select count(distinct x.sid) from r x where x.oid = m.id)
      ) order by m.name) from mem m
    ), '[]'::jsonb)
  ) into result;

  return result;
end;
$$;

grant execute on function public.network_console(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 6. org_dashboard_admin() — tiers/domains/by_audience are leaf outputs.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard_admin(p_short_name text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_org public.organisations%rowtype; result jsonb;
begin
  if my_role() <> 'admin' then raise exception 'administrators only'; end if;
  select * into v_org from organisations where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'organisation not found'; end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id sid, c.audience
      from responses rsp
      join sessions s on s.id = rsp.session_id
      join campaigns c on c.id = s.campaign_id
     where c.org_id = v_org.id and rsp.normalized is not null
  )
  select jsonb_build_object(
    'org', jsonb_build_object('short_name', v_org.short_name, 'name', v_org.name,
                              'country', v_org.country, 'verified', v_org.verified),
    'n', (select count(distinct sid) from r),
    'scale', 5,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'by_audience', (select jsonb_object_agg(audience, m) from
                     (select audience, ngjfi_to_5(avg(normalized)) m from r group by audience) a)
  ) into result;
  return result;
end;
$$;

grant execute on function public.org_dashboard_admin(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 7. org_benchmark() — country/global tiers objects are leaf outputs; the
-- country_index/global_index scalars are derived from those same
-- (now-converted) tiers objects and need no separate change.
-- ----------------------------------------------------------------------------
create or replace function public.org_benchmark(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_gate int;
  v_country_gate int;
  v_publish_global boolean;
  v_country_n bigint;
  v_country_tiers jsonb;
  v_country_index numeric;
  v_global_n bigint;
  v_global_tiers jsonb;
  v_global_index numeric;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_gate           := setting_int('critical_mass_gate', 400);
  v_country_gate   := setting_int('country_critical_mass_gate', 2000);
  v_publish_global := setting_bool('publish_global_view', false);

  if v_org.country is not null then
    with country_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.country = v_org.country
        and o.id <> v_org.id
        and rsp.normalized is not null
    )
    select
      (select count(distinct sid) from country_r),
      (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from country_r group by tier) t)
    into v_country_n, v_country_tiers;
  end if;

  if v_country_n >= v_country_gate then
    select round(avg(value::numeric),1) into v_country_index
    from jsonb_each_text(coalesce(v_country_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_country_tiers := null;
  end if;

  if v_publish_global then
    with global_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.id <> v_org.id
        and rsp.normalized is not null
    )
    select
      (select count(distinct sid) from global_r),
      (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from global_r group by tier) t)
    into v_global_n, v_global_tiers;
  end if;

  if v_global_n >= v_gate then
    select round(avg(value::numeric),1) into v_global_index
    from jsonb_each_text(coalesce(v_global_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_global_tiers := null;
  end if;

  return jsonb_build_object(
    'gate', v_gate,
    'scale', 5,
    'country', jsonb_build_object(
      'geography', v_org.country,
      'available', v_country_n >= v_country_gate,
      'gate', v_country_gate,
      'n', coalesce(v_country_n, 0),
      'index', v_country_index,
      'tiers', v_country_tiers
    ),
    'global', jsonb_build_object(
      'available', v_publish_global and v_global_n >= v_gate,
      'n', coalesce(v_global_n, 0),
      'index', v_global_index,
      'tiers', v_global_tiers
    )
  );
end;
$$;

grant execute on function public.org_benchmark(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 8. blended_trend() — the ONLY change is the final conversion at the return
-- statement. `live`/`archived`/`combined`/`yearly_tier` all keep computing
-- on the raw 0-100 scale internally, so a live figure and an archived
-- retained_aggregates.mean (which is NOT rescaled by this migration, and
-- never will need to be) blend together exactly as they did before —
-- there is no scale-mixing hazard here precisely because the conversion
-- happens once, at the very end, after the blend.
-- ----------------------------------------------------------------------------
create or replace function public.blended_trend(p_org_id uuid, p_is_demo boolean)
returns jsonb
language sql stable security definer set search_path = public as $$
  with live as (
    select extract(year from s.created_at)::int as yr, rsp.question_domain as dom, rsp.tier,
           avg(rsp.normalized) as m, count(*) as n
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = p_is_demo
      and (p_org_id is null or o.id = p_org_id)
    group by 1, 2, 3
  ),
  archived as (
    select year as yr, question_domain as dom, tier, mean as m, n
    from retained_aggregates
    where is_demo = p_is_demo
      and (p_org_id is null or org_id = p_org_id)
  ),
  combined as (
    select yr, dom, tier, m, n from live
    union all
    select yr, dom, tier, m, n from archived
  ),
  yearly_tier as (
    select yr, tier, sum(m * n) / nullif(sum(n), 0) as tm
    from combined group by yr, tier
  )
  select coalesce(jsonb_agg(jsonb_build_object('year', yr, 'index', ngjfi_to_5(idx)) order by yr), '[]'::jsonb)
  from (select yr, avg(tm) as idx from yearly_tier group by yr) y;
$$;


-- ─── 0030_platform_totals_seasons_consulting.sql ───────────────────────

-- ============================================================================
-- The Jesus Index — platform totals, org dashboard season picker, and the
-- consulting-question feature (migration 0030)
--
-- Three independent, additive pieces for this PR. Nothing here touches an
-- existing function's signature or behaviour — org_dashboard(),
-- collab_intelligence() and every other 0029 body are untouched.
--
--   1. platform_totals()        — ungated public counter for the homepage.
--   2. org_seasons() /
--      org_dashboard_season()   — a full season picker for the org dashboard.
--   3. consulting_questions +
--      submit_consulting_question() /
--      list_consulting_questions() — "what do we do with this?" repository.
-- ============================================================================


-- ============================================================================
-- 1. platform_totals() — ungated public counter for the homepage.
--
-- A bare count of live organisations-with-at-least-one-response and live
-- responses. Deliberately NOT gated behind the critical-mass check that
-- guards every SCORE on the platform (collab_intelligence(), org_benchmark()):
-- CLAUDE.md non-negotiable #1 is "never overclaim" about a BENCHMARK — a raw
-- headcount carries no score, no tier, no domain and no geography breakdown,
-- so it is not the thing that gate protects. Mirrors the existing is_demo
-- split pattern (0009): explicit `o.is_demo = false`, enforced inside the
-- SECURITY DEFINER body, not left to the caller.
--
-- "responses" counts distinct completed-response SESSIONS, matching this
-- repo's existing vocabulary for that word everywhere a totals object is
-- returned (collab_intelligence()'s totals.responses, admin_org_detail()'s
-- responses) — never a raw response-row count, which would silently read as
-- a much bigger, more confusing number than "how many people took the Index".
--
-- Returns: jsonb { "orgs": int, "responses": int }
-- ----------------------------------------------------------------------------
create or replace function public.platform_totals()
returns jsonb
language sql stable security definer set search_path = public as $$
  with r as (
    select s.id as sid, c.org_id
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and o.is_demo = false
  )
  select jsonb_build_object(
    'orgs',      (select count(distinct org_id) from r),
    'responses', (select count(distinct sid) from r)
  );
$$;

comment on function public.platform_totals() is
  'Ungated public counter for the marketing homepage: live org count + live response count only. No score, no benchmark, so it is exempt from the critical-mass gate that guards collab_intelligence()/org_benchmark() — see CLAUDE.md non-negotiable #1.';

grant execute on function public.platform_totals() to anon, authenticated;


-- ============================================================================
-- 2. Season picker — org_seasons() + org_dashboard_season()
--
-- The season boundary is VERSIONED CONFIG (CLAUDE.md "never hardcode"), not a
-- June-1 constant baked into function logic. Reuses the existing generic
-- key-value config table, platform_settings (introduced in 0009 for exactly
-- this purpose — the critical-mass gate is already stored the same way), so
-- no new config table is created. One new row:
--   ('season_boundary', '{"month": 6, "day": 1}')
-- Editable by an administrator without a deploy, the same as every other
-- platform_settings row.
--
-- A "season" is a rolling window starting on (season_boundary.month,
-- season_boundary.day) of some year Y and ending the day before the same
-- date in year Y+1 — e.g. with the default boundary, season 2025 runs
-- 2025-06-01 .. 2026-05-31 and is labelled "2025–2026". Which years exist is
-- never hardcoded: org_seasons() derives them from the org's own response
-- timestamps.
--
-- Both functions use sessions.created_at as the respondent-completion
-- timestamp for bucketing — the same column blended_trend() (0029) already
-- reads for its own year-based bucketing, and the column org_dashboard()'s
-- own `r` CTE already selects (s.created_at) for exactly this kind of use.
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- 2a. season_boundary config row. `on conflict do nothing` so re-running this
-- migration (or a fresh bootstrap that already seeded it) is a no-op.
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('season_boundary', '{"month": 6, "day": 1}'::jsonb,
   'Month/day a "season" starts on for the org dashboard season picker (default: Jun 1, so a season reads like a school year, e.g. 2025-06-01..2026-05-31 = "2025-2026"). Data, not a hardcoded constant in org_seasons()/org_dashboard_season() — move it without a deploy.')
on conflict (key) do nothing;

-- ----------------------------------------------------------------------------
-- 2b. org_seasons(p_org_slug) — every season the org has at least one live
-- response in, most recent first, plus a leading "All time" pseudo-entry.
-- Same authorisation contract as org_dashboard()/org_distribution_links():
-- an active member of the org only.
--
-- Returns: jsonb array of
--   { "label": text, "start": date|null, "end": date|null, "n": int }
-- ----------------------------------------------------------------------------
create or replace function public.org_seasons(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_boundary jsonb;
  v_month int;
  v_day int;
  v_total bigint;
  v_seasons jsonb;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_boundary := coalesce((select value from platform_settings where key = 'season_boundary'), '{"month":6,"day":1}'::jsonb);
  v_month := coalesce((v_boundary->>'month')::int, 6);
  v_day   := coalesce((v_boundary->>'day')::int, 1);

  with r as (
    select distinct s.id as sid, s.created_at
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
  ),
  bucketed as (
    select sid,
           -- Which season-year a session's completion timestamp falls in:
           -- on/after this year's boundary date -> this year; before it ->
           -- the previous year's season (which started the prior boundary
           -- date and is still running).
           case when ROW(extract(month from created_at)::int, extract(day from created_at)::int)
                     >= ROW(v_month, v_day)
                then extract(year from created_at)::int
                else extract(year from created_at)::int - 1
           end as season_year
    from r
  ),
  per_season as (
    select season_year, count(*) as n
    from bucketed
    group by season_year
  )
  select jsonb_agg(
           jsonb_build_object(
             'label', season_year::text || '–' || (season_year + 1)::text,
             'start', make_date(season_year, v_month, v_day),
             'end',   make_date(season_year + 1, v_month, v_day) - 1,
             'n', n
           ) order by season_year desc
         )
    into v_seasons
    from per_season;

  select count(*) into v_total from r;

  return jsonb_build_array(
           jsonb_build_object('label', 'All time', 'start', null, 'end', null, 'n', v_total)
         ) || coalesce(v_seasons, '[]'::jsonb);
end;
$$;

comment on function public.org_seasons(text) is
  'Every season (rolling window from platform_settings.season_boundary) the org has at least one live response in, most recent first, prefixed with an "All time" pseudo-entry. Drives the org dashboard season-picker dropdown.';

grant execute on function public.org_seasons(text) to authenticated;

-- ----------------------------------------------------------------------------
-- 2c. org_dashboard_season(p_org_slug, p_season_start, p_season_end) — same
-- output shape/contract as org_dashboard() (0029), with an optional date
-- range applied on sessions.created_at. When both bounds are null this is
-- behaviourally identical to org_dashboard() (the "All time" case), so the
-- frontend can call this one function for every entry in org_seasons().
--
-- Structurally a straight copy of org_dashboard()'s body (0029) with one
-- addition: `v_season_filter` (a boolean built once from the two params) is
-- ANDed into each of the four response-selecting CTEs. blended_trend() and
-- insight_aggregates() are left calling with the org's full history, exactly
-- as org_dashboard() does — those are their own already-time-aware views
-- (the year-by-year trend, and the insight thresholds), not the season-cut
-- headline this function adds.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard_season(
  p_org_slug text,
  p_season_start date default null,
  p_season_end date default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid(); v_org public.organisations%rowtype; result jsonb; result2 jsonb;
  v_n bigint; v_explore_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select count(distinct sid) into v_n from r;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select count(distinct sid) into v_explore_n from re;

  if v_n < v_min_group_n and v_explore_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'season', jsonb_build_object('start', p_season_start, 'end', p_season_end),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb,
      'exploration_n', v_explore_n, 'exploration_suppressed', true,
      'exploration_index', null, 'exploration_tiers', '{}'::jsonb,
      'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'season', jsonb_build_object('start', p_season_start, 'end', p_season_end),
    'n', v_n,
    'suppressed', v_n < v_min_group_n,
    'scale', 5,
    'tiers',   case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t) end,
    'domains', case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d) end,
    'matrix',  case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y) end,
    'items',   case when v_n < v_min_group_n then '[]'::jsonb else
               (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z) end,
    'trend',   blended_trend(v_org.id, v_org.is_demo),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  if v_n >= v_min_group_n then
    result := result || jsonb_build_object('index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('index', null);
  end if;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select jsonb_build_object(
    'exploration_n', v_explore_n,
    'exploration_suppressed', v_explore_n < v_min_group_n,
    'exploration_tiers',   case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t) end,
    'exploration_domains', case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d) end,
    'exploration_matrix',  case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                  group by question_domain) y) end
  ) into result2;

  result := result || result2;

  if v_explore_n >= v_min_group_n then
    result := result || jsonb_build_object('exploration_index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('exploration_index', null);
  end if;

  return result;
end;
$$;

comment on function public.org_dashboard_season(text, date, date) is
  'Same contract as org_dashboard(), with an optional [p_season_start, p_season_end] filter on sessions.created_at. Both null = identical to org_dashboard() (the "All time" case) — the frontend can call this one function for every org_seasons() entry.';

grant execute on function public.org_dashboard_season(text, date, date) to authenticated;


-- ============================================================================
-- 3. Consulting-question feature — "what do we do with this?"
--
-- A free-text question an org submits from its dashboard, landing in a
-- repository the Collab/admin can review. Aggregate-adjacent staff tooling,
-- not a score — no individual response is exposed either way, but this is
-- still org-identified free text, so writes require an authenticated,
-- active org member (mirrors upsert_distribution_link(), 0028) and the
-- review list requires staff tier (mirrors admin_org_detail(), 0028).
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- 3a. consulting_questions. No direct client SELECT/INSERT policies — every
-- read and write goes through the SECURITY DEFINER RPCs below, matching this
-- repo's existing convention for every org- or respondent-scoped table
-- (distribution_links, sessions, responses, scores).
-- ----------------------------------------------------------------------------
create table if not exists public.consulting_questions (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organisations(id) on delete cascade,
  prompt     text not null,
  created_at timestamptz not null default now()
);

alter table public.consulting_questions enable row level security;

revoke all on public.consulting_questions from anon, authenticated;

create index if not exists idx_consulting_questions_org on public.consulting_questions(org_id);

-- ----------------------------------------------------------------------------
-- 3b. submit_consulting_question(p_org_slug, p_prompt) — an authenticated,
-- active org member asks "what do we do with this?" from their own
-- dashboard. Same org-slug lookup + org_members authorisation check as
-- upsert_distribution_link() (0028). Anonymous respondents can never call
-- this (it is not part of the respondent survey path, and is granted to
-- `authenticated` only, not `anon`).
-- ----------------------------------------------------------------------------
create or replace function public.submit_consulting_question(p_org_slug text, p_prompt text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_id uuid; v_prompt text;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_prompt := trim(p_prompt);
  if v_prompt is null or length(v_prompt) = 0 then
    raise exception 'a question is required';
  end if;
  if length(v_prompt) > 4000 then
    raise exception 'question is too long';
  end if;

  insert into consulting_questions (org_id, prompt)
  values (v_org.id, v_prompt)
  returning id into v_id;

  return jsonb_build_object('id', v_id);
end;
$$;

comment on function public.submit_consulting_question(text, text) is
  'Org dashboard "what do we do with this?" submission. Inserts one consulting_questions row for the calling user''s own org. Requires an authenticated, active org member — see org_members check.';

grant execute on function public.submit_consulting_question(text, text) to authenticated;

-- ----------------------------------------------------------------------------
-- 3c. list_consulting_questions() — the Collab/admin-facing repository view.
-- Staff tooling, not an org-scoped endpoint: gated with the same my_role()
-- check admin_org_detail() (0028) uses for its own staff-only surface, not
-- the org_members check above. Granted to `authenticated` only (matching
-- every other my_role()-gated RPC in this schema) — the my_role() check
-- inside the body is the actual admission control; the admin console's own
-- existing role-check pattern (redirecting a non-admin/collab session away
-- from /build) should additionally apply on the frontend, same as it does
-- for admin_org_detail() and admin_worklist().
-- ----------------------------------------------------------------------------
create or replace function public.list_consulting_questions()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'the consulting question repository is for administrators and the Collab';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', q.id,
      'org', jsonb_build_object('slug', o.slug, 'short_name', o.short_name, 'name', o.name),
      'prompt', q.prompt,
      'created_at', q.created_at
    ) order by q.created_at desc)
    from consulting_questions q
    join organisations o on o.id = q.org_id
  ), '[]'::jsonb);
end;
$$;

comment on function public.list_consulting_questions() is
  'Staff-facing consulting-question repository: every question, with org name and date asked, newest first. Administrator/Collab tier only (my_role()) — mirrors admin_org_detail() (0028).';

grant execute on function public.list_consulting_questions() to authenticated;


-- ─── 0031_my_context_add_slug.sql ──────────────────────────────────────

-- ============================================================================
-- my_context() — add `slug` to each org entry (migration 0031)
--
-- my_context() (0014) already returns each org the signed-in user belongs to
-- as { short_name, name, is_demo } — enough for the internal /build console,
-- which routes by short_name. The new public "Your Organization" tab
-- (src/app/organization/page.tsx) needs to send a signed-in org member
-- straight to their own dashboard at /[slug]/dashboard, and org_dashboard()
-- takes the URL slug, not the short_name (organisations.slug vs
-- organisations.short_name are two separate columns — see 0001 and 0010).
-- Rather than add a second round trip, this re-declares my_context() with one
-- additional key per org. Everything else about the function — its signature,
-- its grants, the rest of its shape — is unchanged.
-- ----------------------------------------------------------------------------
create or replace function public.my_context()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then return jsonb_build_object('signed_in', false); end if;

  return jsonb_build_object(
    'signed_in', true,
    'email',     (select email from app_users where id = v_uid),
    'role',      my_role(),
    'orgs',      coalesce((
      select jsonb_agg(jsonb_build_object(
               'slug', o.slug, 'short_name', o.short_name, 'name', o.name, 'is_demo', o.is_demo)
             order by o.name)
        from org_members m join organisations o on o.id = m.org_id
       where m.user_id = v_uid and m.status = 'active'), '[]'::jsonb),
    'networks',  coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', n.short_name, 'name', n.name, 'kind', n.kind)
             order by n.name)
        from network_members_users u join networks n on n.id = u.network_id
       where u.user_id = v_uid and u.status = 'active'), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.my_context() to anon, authenticated;


-- ─── 0032_collab_overview.sql ──────────────────────────────────────────

-- ============================================================================
-- collab_overview() — the figures behind the Collab console's four tiles
-- (migration 0032)
--
-- The Collab console moved from five stacked bands to the same tile layout
-- the Administrator console uses: Organisations · Surveys sent out · Collab
-- Intelligence · Development. collab_worklist() (0022) only returns the gate,
-- the waves and the coverage worklist, so two tiles had nothing to read:
--
--   organisations  every LIVE organisation taking part — name, country,
--                  activation status, whether it is fielding right now.
--                  A roster, not a reading: no score, no response count per
--                  organisation, so nothing here is a per-member figure that
--                  network/member consent (0013) would need to govern.
--   surveys        started sessions, completed sessions, and the same two
--                  counts per survey language (sessions.locale). Counts only.
--                  A session is one anonymous respondent's pass through the
--                  survey — "unique respondents" in the UI means exactly
--                  this, never a person-level identity (none is held).
--   development    the active instrument version and the three platform
--                  settings that change the meaning of every number: the
--                  org/region gate, the country gate, and the global-view
--                  publish switch. Read-only here; editing stays with the
--                  administrator and the researchers.
--
-- Live space only (o.is_demo = false), enforced inside the SECURITY DEFINER
-- body, never left to the caller — same pattern as platform_totals() (0030).
-- Gates are read from platform_settings via setting_int()/setting_bool(), so
-- they stay versioned config (CLAUDE.md non-negotiable #3).
--
-- Additive: no table changes, no existing function redefined.
-- ----------------------------------------------------------------------------
create or replace function public.collab_overview()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_result jsonb;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'not authorised';
  end if;

  with live_sessions as (
    select s.id, coalesce(s.locale, 'en') as locale, s.completed
      from sessions s
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
     where o.is_demo = false
  )
  select jsonb_build_object(
    'organisations', coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', o.short_name,
               'name',       o.name,
               'country',    o.country,
               'status',     o.status,
               'fielding',   exists (select 1 from campaigns c where c.org_id = o.id and c.active))
             order by o.name)
        from organisations o
       where o.is_demo = false), '[]'::jsonb),

    'surveys', jsonb_build_object(
      'started',   (select count(*) from live_sessions),
      'completed', (select count(*) from live_sessions where completed),
      'languages', coalesce((
        select jsonb_agg(jsonb_build_object('locale', l.locale, 'started', l.started, 'completed', l.completed)
                         order by l.started desc, l.locale)
          from (
            select locale, count(*) as started, count(*) filter (where completed) as completed
              from live_sessions
             group by locale
          ) l), '[]'::jsonb)
    ),

    'development', jsonb_build_object(
      'instrument', (
        select jsonb_build_object(
                 'version', iv.version,
                 'status',  iv.status,
                 'items',   (select count(*) from items i where i.instrument_version_id = iv.id))
          from instrument_versions iv
         where iv.status = 'active'
         limit 1),
      'gate',                  setting_int('critical_mass_gate', 400),
      'country_gate',          setting_int('country_critical_mass_gate', 2000),
      'global_view_published', setting_bool('publish_global_view', false)
    )
  ) into v_result;

  return v_result;
end;
$$;

comment on function public.collab_overview() is
  'Collab/admin console tiles: live organisation roster, session start/completion counts (total and per locale), and the read-only instrument + gate settings. Counts and config only — no scores, no per-organisation readings.';

revoke all on function public.collab_overview() from public, anon;
grant execute on function public.collab_overview() to authenticated;


-- ─── 0033_rooms_scoring_and_consulting_requests.sql ────────────────────

-- ============================================================================
-- The Jesus Index — signed-in two-dashboard view (migration 0033)
--
-- Backs the locked "two tabs" design (an org's own dashboard + Collab
-- Intelligence, identical in shape; see the Organisation console preview):
--
--   1. room_min_n            — a per-room minimum-n, as versioned config.
--   2. org_link_dashboard()  — a room's own J12 (matrix / tiers / index).
--   3. org_reach_countries() — which countries an org's links reached, for
--                              the heat map outline. Countries only, gated.
--   4. consulting_questions  — gains context / status / assignee / requester,
--                              so "What does this mean?" requests can be
--                              worked from the Collab console's new tile E.
--   5. submit_consulting_question() — takes the view snapshot (p_context).
--   6. list_consulting_questions()  — returns the new fields.
--   7. update_consulting_question() — Collab/admin move a request along.
--
-- Nothing here exposes an individual response. Every read is an aggregate
-- behind a minimum-n; the consulting context is a description of the
-- aggregate VIEW the asker was looking at, never data about a respondent.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. room_min_n. 0028 shipped rooms with counts only, because the per-room
-- privacy floor was an open research question. This sets a working value —
-- 10, the same floor an organisation's own score already holds to
-- (min_group_n) — as a platform_settings row, so researchers can raise it
-- without a deploy. PROPOSED, NOT RESEARCHER-SIGNED-OFF: see the PR notes.
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('room_min_n', '10'::jsonb,
   'Minimum completions before a distribution link ("room") shows any score. Working value = min_group_n; proposed Sept 2026, pending researcher sign-off. Below it a room shows its count only.')
on conflict (key) do nothing;


-- ----------------------------------------------------------------------------
-- 2. org_link_dashboard(p_org_slug, p_link_id) — one room's J12.
--
-- Same authorisation contract as org_dashboard_season(): an active member of
-- the org only. The link must belong to that org. Deliberately returns NO
-- benchmark, NO per-item table and NO insights: "compare to the Collab" is
-- house-level only (CLAUDE.md), and a room is small enough that per-item
-- rows would be the first thing to become identifying.
-- ----------------------------------------------------------------------------
create or replace function public.org_link_dashboard(p_org_slug text, p_link_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_link public.distribution_links%rowtype;
  v_min int;
  v_n bigint;
  result jsonb;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  select * into v_link from distribution_links where id = p_link_id and org_id = v_org.id;
  if not found then raise exception 'link not found'; end if;

  v_min := setting_int('room_min_n', setting_int('min_group_n', 10));

  select count(distinct s.id) into v_n
    from sessions s
    join responses rsp on rsp.session_id = s.id
   where s.distribution_link_id = v_link.id
     and rsp.normalized is not null
     and (rsp.branch is distinct from 'unengaged');

  if v_n < v_min then
    return jsonb_build_object(
      'link', jsonb_build_object('id', v_link.id, 'name', v_link.name, 'slug', v_link.slug),
      'n', v_n, 'suppressed', true, 'min_n', v_min, 'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized
    from responses rsp
    join sessions s on s.id = rsp.session_id
    where s.distribution_link_id = v_link.id
      and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
  )
  select jsonb_build_object(
    'link', jsonb_build_object('id', v_link.id, 'name', v_link.name, 'slug', v_link.slug),
    'n', v_n, 'suppressed', false, 'min_n', v_min, 'scale', 5,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric), 1) from jsonb_each_text(coalesce(result->'tiers', '{}'::jsonb))
      where key in ('exposure', 'response', 'formation', 'multiplication')));

  return result;
end;
$$;

comment on function public.org_link_dashboard(text, uuid) is
  'One distribution link''s ("room''s") J12: n, tiers, domains, matrix, index. Active org members only; suppressed below room_min_n. Never returns a benchmark — Collab comparison is house-level only.';

grant execute on function public.org_link_dashboard(text, uuid) to authenticated;


-- ----------------------------------------------------------------------------
-- 3. org_reach_countries(p_org_slug) — the countries an org's respondents
-- reported, for outlining on the heat map ("your links reached here").
-- Country names only — no counts, no cities, no scores — and only countries
-- where this org has at least min_group_n completions, so a single young
-- person in an unusual country is never singled out by an outline.
-- ----------------------------------------------------------------------------
create or replace function public.org_reach_countries(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_min int;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_min := setting_int('min_group_n', 10);

  return coalesce((
    select jsonb_agg(country order by country) from (
      select s.country
        from sessions s
        join campaigns c on c.id = s.campaign_id
       where c.org_id = v_org.id and s.completed and s.country is not null
       group by s.country
      having count(*) >= v_min
    ) x
  ), '[]'::jsonb);
end;
$$;

grant execute on function public.org_reach_countries(text) to authenticated;


-- ----------------------------------------------------------------------------
-- 4. consulting_questions gains what the Collab needs to work a request.
--    context      — the aggregate view the asker was on (see 5). Never
--                   respondent data.
--    status       — new → assigned → answered.
--    assigned_to  — free text: the facilitator taking it (an adult staff
--                   member, named by the Collab).
--    requested_by — the signed-in org member who asked, so a facilitator can
--                   reply. Adult staff, not a respondent. The email is read
--                   from app_users at list time, never copied into this row.
-- ----------------------------------------------------------------------------
alter table public.consulting_questions
  add column if not exists context      jsonb not null default '{}'::jsonb,
  add column if not exists status       text  not null default 'new',
  add column if not exists assigned_to  text,
  add column if not exists requested_by uuid references auth.users(id) on delete set null,
  add column if not exists updated_at   timestamptz not null default now();

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'consulting_questions_status_check') then
    alter table public.consulting_questions
      add constraint consulting_questions_status_check check (status in ('new', 'assigned', 'answered'));
  end if;
end $$;

create index if not exists idx_consulting_questions_status on public.consulting_questions(status, created_at desc);


-- ----------------------------------------------------------------------------
-- 5. submit_consulting_question(): one new optional trailing param,
-- p_context. Explicit drop of the 2-arg version first — a changed signature
-- without one leaves a silent second overload (the 0027 bug).
--
-- The context is whitelisted, not trusted: only these keys survive, each
-- coerced to short text, so a client cannot smuggle anything else (let alone
-- respondent rows) into the Collab's queue.
-- ----------------------------------------------------------------------------
drop function if exists public.submit_consulting_question(text, text);

create or replace function public.submit_consulting_question(
  p_org_slug text,
  p_prompt   text,
  p_context  jsonb default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_prompt text := trim(coalesce(p_prompt, ''));
  v_ctx jsonb := '{}'::jsonb;
  v_key text;
  v_id uuid;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  if length(v_prompt) = 0 then raise exception 'question is required'; end if;
  if length(v_prompt) > 4000 then raise exception 'question is too long'; end if;

  if p_context is not null and jsonb_typeof(p_context) = 'object' then
    foreach v_key in array array['tab', 'scope', 'room', 'view', 'tier', 'overlay', 'summary'] loop
      if p_context ? v_key and jsonb_typeof(p_context->v_key) in ('string', 'boolean', 'number') then
        v_ctx := v_ctx || jsonb_build_object(v_key, left(p_context->>v_key, 200));
      end if;
    end loop;
  end if;

  insert into consulting_questions (org_id, prompt, context, requested_by)
  values (v_org.id, v_prompt, v_ctx, v_uid)
  returning id into v_id;

  return jsonb_build_object('id', v_id);
end;
$$;

comment on function public.submit_consulting_question(text, text, jsonb) is
  '"What does this mean?" — an active org member sends a question plus a whitelisted description of the aggregate view they were on (tab, scope, room, view, tier, overlay, summary). Never carries respondent data.';

grant execute on function public.submit_consulting_question(text, text, jsonb) to authenticated;


-- ----------------------------------------------------------------------------
-- 6. list_consulting_questions() — the Collab console's tile E. Same
-- Collab/admin-only guard as 0030; now returns status, assignee, context and
-- the asker's email (so a facilitator can reply). New requests first.
-- ----------------------------------------------------------------------------
create or replace function public.list_consulting_questions()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'the consulting question repository is for administrators and the Collab';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', q.id,
      'org', jsonb_build_object('slug', o.slug, 'short_name', o.short_name, 'name', o.name),
      'prompt', q.prompt,
      'context', q.context,
      'status', q.status,
      'assigned_to', q.assigned_to,
      'requested_by', (select u.email from app_users u where u.id = q.requested_by),
      'created_at', q.created_at,
      'updated_at', q.updated_at
    ) order by (q.status = 'new') desc, q.created_at desc)
    from consulting_questions q
    join organisations o on o.id = q.org_id
    where o.is_demo = false
  ), '[]'::jsonb);
end;
$$;

grant execute on function public.list_consulting_questions() to authenticated;


-- ----------------------------------------------------------------------------
-- 7. update_consulting_question() — Collab/admin move a request along.
-- Assigning someone moves a new request to 'assigned' unless a status is
-- given explicitly.
-- ----------------------------------------------------------------------------
create or replace function public.update_consulting_question(
  p_id uuid,
  p_status text default null,
  p_assigned_to text default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_row public.consulting_questions%rowtype;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'only administrators and the Collab can update consulting requests';
  end if;
  if p_status is not null and p_status not in ('new', 'assigned', 'answered') then
    raise exception 'status must be new, assigned or answered';
  end if;

  update consulting_questions q
     set assigned_to = coalesce(nullif(trim(p_assigned_to), ''), q.assigned_to),
         status = coalesce(p_status,
                           case when nullif(trim(p_assigned_to), '') is not null and q.status = 'new'
                                then 'assigned' else q.status end),
         updated_at = now()
   where q.id = p_id
  returning * into v_row;

  if not found then raise exception 'request not found'; end if;
  return jsonb_build_object('id', v_row.id, 'status', v_row.status, 'assigned_to', v_row.assigned_to);
end;
$$;

grant execute on function public.update_consulting_question(uuid, text, text) to authenticated;


-- ─── 0034_onboarding.sql ───────────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — onboarding (migration 0034)
--
-- Until now there was no way for an organisation to come into existence or
-- for a person to be attached to one, except the email-domain claim on an
-- organisation that already existed. "Approve" on an access request only
-- flipped a flag, and "Join the JFINDX" applications landed in a table no
-- screen read. This migration adds the missing path, end to end:
--
--   1. organisations.status gains 'pending'   (set up, not yet collecting)
--   2. a trigger refuses new sessions for a pending organisation
--   3. org_invites                             (email → organisation)
--   4. claim_my_invites()                      (attach on verified sign-in)
--   5. admin_applications()                    (Join + access requests, one list)
--   6. admin_create_org()                      (org + survey + invite, one action)
--   7. admin_update_org() / admin_org_members() / admin_add_member() /
--      admin_remove_member() / admin_decline_application()
--   8. set_org_status() accepts 'pending'
--   9. self-serve: my_onboarding(), self_serve_create_org()
--
-- Everything here is about ADULT STAFF of organisations (names, work email
-- addresses, roles). Nothing touches respondents, sessions' content or
-- responses. Every admin_* function checks my_role() = 'admin' first; the
-- self-serve functions act only on the caller's own verified email.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. 'pending': an organisation that exists and can be set up (links,
-- branding, team) but cannot collect a single response until an
-- administrator activates it. This is how self-serve stays "deliberate
-- rather than automatic" — the ministry does the work, a person approves.
-- ----------------------------------------------------------------------------
alter table public.organisations drop constraint if exists organisations_status_check;
alter table public.organisations
  add constraint organisations_status_check check (status in ('pending', 'active', 'paused', 'closed'));


-- ----------------------------------------------------------------------------
-- 2. Belt and braces: whatever path creates a session, a pending
-- organisation cannot receive one. A trigger, so start_session() (0028)
-- does not have to be rewritten — and so a future overload cannot forget it.
-- ----------------------------------------------------------------------------
create or replace function public.refuse_sessions_for_pending_orgs()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (
    select 1 from campaigns c join organisations o on o.id = c.org_id
     where c.id = new.campaign_id and o.status = 'pending'
  ) then
    raise exception 'this organisation is still being set up and is not collecting responses yet';
  end if;
  return new;
end;
$$;

drop trigger if exists sessions_refuse_pending_orgs on public.sessions;
create trigger sessions_refuse_pending_orgs
  before insert on public.sessions
  for each row execute function public.refuse_sessions_for_pending_orgs();


-- ----------------------------------------------------------------------------
-- 3. Invitations. An email address is invited to an organisation; the first
-- time that address signs in (a magic link proves they own it), the
-- invitation turns into a membership. Works for people who have never
-- signed in before — which is exactly a new ministry.
-- ----------------------------------------------------------------------------
create table if not exists public.org_invites (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organisations(id) on delete cascade,
  email       citext not null,
  role        text not null default 'org_admin',
  invited_by  uuid references auth.users(id) on delete set null,
  created_at  timestamptz not null default now(),
  accepted_at timestamptz,
  unique (org_id, email)
);

alter table public.org_invites enable row level security;
-- No policies on purpose: read and written only through the functions below.

create index if not exists idx_org_invites_email on public.org_invites(email) where accepted_at is null;


-- Internal helper: invite an email to an org, and attach at once if the
-- account already exists. Not granted to anyone; called by the functions below.
create or replace function public._invite_member(p_org_id uuid, p_email text, p_role text, p_by uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_email text := lower(btrim(p_email)); v_uid uuid;
begin
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'that is not an email address'; end if;
  if p_role not in ('org_admin', 'facilitator') then raise exception 'role must be org_admin or facilitator'; end if;

  insert into org_invites (org_id, email, role, invited_by)
  values (p_org_id, v_email, p_role, p_by)
  on conflict (org_id, email) do update set role = excluded.role;

  select id into v_uid from auth.users where lower(email) = v_email;
  if v_uid is not null then
    insert into app_users (id, email) values (v_uid, v_email) on conflict (id) do nothing;
    insert into org_members (org_id, user_id, role) values (p_org_id, v_uid, p_role)
    on conflict (org_id, user_id) do update set role = excluded.role, status = 'active';
    update org_invites set accepted_at = coalesce(accepted_at, now()) where org_id = p_org_id and email = v_email;
    return jsonb_build_object('email', v_email, 'attached', true);
  end if;
  return jsonb_build_object('email', v_email, 'attached', false);
end;
$$;

revoke all on function public._invite_member(uuid, text, text, uuid) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 4. claim_my_invites() — called by the console on every signed-in load.
-- Attaches the caller to every organisation their (verified) email was
-- invited to. Uses the email on auth.users, never a client-supplied one.
-- ----------------------------------------------------------------------------
create or replace function public.claim_my_invites()
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_email text; v_n int := 0; r record;
begin
  if v_uid is null then return jsonb_build_object('attached', 0); end if;
  select lower(email) into v_email from auth.users where id = v_uid;
  if v_email is null then return jsonb_build_object('attached', 0); end if;

  insert into app_users (id, email) values (v_uid, v_email) on conflict (id) do nothing;

  for r in select i.id, i.org_id, i.role from org_invites i where i.email = v_email and i.accepted_at is null loop
    insert into org_members (org_id, user_id, role) values (r.org_id, v_uid, r.role)
    on conflict (org_id, user_id) do update set status = 'active';
    update org_invites set accepted_at = now() where id = r.id;
    v_n := v_n + 1;
  end loop;

  return jsonb_build_object('attached', v_n);
end;
$$;

grant execute on function public.claim_my_invites() to authenticated;


-- ----------------------------------------------------------------------------
-- 5. admin_applications() — everything waiting on an administrator, in one
-- list: "Join the JFINDX" applications that have not become an organisation,
-- and access requests still undecided. Also every pending (self-serve)
-- organisation awaiting activation.
-- ----------------------------------------------------------------------------
create or replace function public.admin_applications()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can see applications'; end if;

  return jsonb_build_object(
    'join', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', w.id, 'email', w.email, 'org_name', w.org_name, 'role', w.role,
        'country', w.primary_country, 'countries', w.countries, 'reach_band', w.reach_band,
        'languages', w.languages, 'decision_it_changes', w.decision_it_changes,
        'wants_setup_call', w.wants_setup_call, 'is_collab_member', w.is_collab_member,
        'status', w.status, 'created_at', w.created_at
      ) order by w.created_at desc)
      from waitlist_contacts w
      where w.status not in ('onboarded', 'declined', 'bounced')
    ), '[]'::jsonb),
    'access', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id, 'email', a.email, 'reason', a.reason, 'created_at', a.created_at
      ) order by a.created_at desc)
      from access_requests a where a.status = 'requested'
    ), '[]'::jsonb),
    'pending_orgs', coalesce((
      select jsonb_agg(jsonb_build_object(
        'short_name', o.short_name, 'name', o.name, 'website_domain', o.website_domain,
        'country', o.country, 'created_at', o.created_at,
        'members', (select jsonb_agg(u.email) from org_members m join app_users u on u.id = m.user_id where m.org_id = o.id)
      ) order by o.created_at desc)
      from organisations o where o.status = 'pending' and o.is_demo = false
    ), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.admin_applications() to authenticated;


-- ----------------------------------------------------------------------------
-- 6. admin_create_org() — one action turns an application into a working
-- organisation: the organisation row, an active survey on the current
-- instrument, and an invitation for the owner's email (attached at once if
-- they already have an account). Optionally closes the Join application or
-- access request it came from.
-- ----------------------------------------------------------------------------
create or replace function public.admin_create_org(
  p_name           text,
  p_short_name     text,
  p_owner_email    text,
  p_website_domain text default null,
  p_country        text default null,
  p_status         text default 'active',
  p_waitlist_id    uuid default null,
  p_access_id      uuid default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_short text := lower(btrim(p_short_name));
  v_org uuid;
  v_inst uuid;
  v_invite jsonb;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can create an organisation'; end if;
  if coalesce(btrim(p_name), '') = '' then raise exception 'a name is required'; end if;
  if v_short !~ '^[a-z][a-z0-9-]{1,31}$' then
    raise exception 'short name must be 2–32 characters: lowercase letters, digits and hyphens, starting with a letter';
  end if;
  if exists (select 1 from organisations where short_name = v_short or slug = v_short) then
    raise exception 'the short name % is already taken', v_short;
  end if;
  if p_status not in ('pending', 'active') then raise exception 'a new organisation starts pending or active'; end if;

  select id into v_inst from instrument_versions where status in ('active', 'published') order by created_at desc limit 1;
  if v_inst is null then raise exception 'no active instrument version to attach a survey to'; end if;

  insert into organisations (name, slug, short_name, website_domain, country, status)
  values (btrim(p_name), v_short, v_short, nullif(lower(btrim(p_website_domain)), ''), nullif(btrim(p_country), ''), p_status)
  returning id into v_org;

  insert into campaigns (org_id, instrument_version_id) values (v_org, v_inst);

  v_invite := _invite_member(v_org, p_owner_email, 'org_admin', auth.uid());

  if p_waitlist_id is not null then
    update waitlist_contacts set status = 'onboarded', updated_at = now() where id = p_waitlist_id;
  end if;
  if p_access_id is not null then
    update access_requests set status = 'approved', decided_at = now() where id = p_access_id and status = 'requested';
  end if;

  return jsonb_build_object('short_name', v_short, 'owner', v_invite);
end;
$$;

grant execute on function public.admin_create_org(text, text, text, text, text, text, uuid, uuid) to authenticated;


-- ----------------------------------------------------------------------------
-- 7. Managing an organisation that exists.
-- ----------------------------------------------------------------------------

-- Edit details. Whitelisted fields only; short_name is deliberately NOT
-- editable here (it is printed on QR codes and posters — see 0010).
create or replace function public.admin_update_org(p_short_name text, p_patch jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can edit an organisation'; end if;
  select id into v_id from organisations where short_name = lower(btrim(p_short_name));
  if v_id is null then raise exception 'no organisation with short name %', p_short_name; end if;
  if p_patch ? 'brand_color' and coalesce(p_patch->>'brand_color', '') !~ '^#[0-9a-fA-F]{6}$' then
    raise exception 'brand colour must look like #1f5f8b';
  end if;
  if p_patch ? 'membership_tier' and p_patch->>'membership_tier' not in ('collab_member', 'external') then
    raise exception 'membership tier must be collab_member or external';
  end if;

  update organisations o set
    name            = coalesce(nullif(btrim(p_patch->>'name'), ''), o.name),
    website_domain  = case when p_patch ? 'website_domain' then nullif(lower(btrim(p_patch->>'website_domain')), '') else o.website_domain end,
    country         = case when p_patch ? 'country' then nullif(btrim(p_patch->>'country'), '') else o.country end,
    region          = case when p_patch ? 'region' then nullif(btrim(p_patch->>'region'), '') else o.region end,
    brand_color     = coalesce(p_patch->>'brand_color', o.brand_color),
    logo_url        = case when p_patch ? 'logo_url' then nullif(btrim(p_patch->>'logo_url'), '') else o.logo_url end,
    welcome_message = case when p_patch ? 'welcome_message' then nullif(btrim(p_patch->>'welcome_message'), '') else o.welcome_message end,
    closing_message = case when p_patch ? 'closing_message' then nullif(btrim(p_patch->>'closing_message'), '') else o.closing_message end,
    membership_tier = coalesce(p_patch->>'membership_tier', o.membership_tier)
  where o.id = v_id;

  return jsonb_build_object('short_name', lower(btrim(p_short_name)));
end;
$$;

grant execute on function public.admin_update_org(text, jsonb) to authenticated;


create or replace function public.admin_org_members(p_short_name text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_id uuid;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can see an organisation''s team'; end if;
  select id into v_id from organisations where short_name = lower(btrim(p_short_name));
  if v_id is null then raise exception 'no organisation with short name %', p_short_name; end if;

  return jsonb_build_object(
    'members', coalesce((
      select jsonb_agg(jsonb_build_object('email', u.email, 'role', m.role, 'status', m.status, 'since', m.created_at) order by m.created_at)
      from org_members m join app_users u on u.id = m.user_id where m.org_id = v_id
    ), '[]'::jsonb),
    'invites', coalesce((
      select jsonb_agg(jsonb_build_object('email', i.email, 'role', i.role, 'created_at', i.created_at) order by i.created_at)
      from org_invites i where i.org_id = v_id and i.accepted_at is null
    ), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.admin_org_members(text) to authenticated;


create or replace function public.admin_add_member(p_short_name text, p_email text, p_role text default 'org_admin')
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can add someone to an organisation'; end if;
  select id into v_id from organisations where short_name = lower(btrim(p_short_name));
  if v_id is null then raise exception 'no organisation with short name %', p_short_name; end if;
  return _invite_member(v_id, p_email, p_role, auth.uid());
end;
$$;

grant execute on function public.admin_add_member(text, text, text) to authenticated;


create or replace function public.admin_remove_member(p_short_name text, p_email text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_email text := lower(btrim(p_email)); v_m int; v_i int;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can remove someone from an organisation'; end if;
  select id into v_id from organisations where short_name = lower(btrim(p_short_name));
  if v_id is null then raise exception 'no organisation with short name %', p_short_name; end if;

  delete from org_members m using app_users u
   where m.org_id = v_id and m.user_id = u.id and lower(u.email) = v_email;
  get diagnostics v_m = row_count;
  delete from org_invites where org_id = v_id and email = v_email and accepted_at is null;
  get diagnostics v_i = row_count;
  if v_m + v_i = 0 then raise exception '% is not on this organisation''s team', v_email; end if;
  return jsonb_build_object('removed', v_email);
end;
$$;

grant execute on function public.admin_remove_member(text, text) to authenticated;


create or replace function public.admin_decline_application(p_kind text, p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can decline an application'; end if;
  if p_kind = 'join' then
    update waitlist_contacts set status = 'declined', updated_at = now() where id = p_id;
  elsif p_kind = 'access' then
    update access_requests set status = 'declined', decided_at = now() where id = p_id and status = 'requested';
  else
    raise exception 'kind must be join or access';
  end if;
end;
$$;

grant execute on function public.admin_decline_application(text, uuid) to authenticated;


-- ----------------------------------------------------------------------------
-- 8. set_org_status() accepts 'pending' (and activating a pending org is
-- the approval step for self-serve).
-- ----------------------------------------------------------------------------
create or replace function public.set_org_status(p_short_name text, p_status text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can change an organisation''s status';
  end if;
  if p_status not in ('pending', 'active', 'paused', 'closed') then
    raise exception 'status must be pending, active, paused, or closed';
  end if;
  update organisations set status = p_status where short_name = p_short_name;
  if not found then
    raise exception 'no organisation with short_name %', p_short_name;
  end if;
end;
$$;

grant execute on function public.set_org_status(text, text) to authenticated;


-- ----------------------------------------------------------------------------
-- 9. Self-serve onboarding.
--
-- my_onboarding(): what a signed-in person with no organisation can do next —
-- their Join application (by their verified email), any organisation whose
-- website domain matches their email domain (claimable via the existing
-- join_org_by_domain()), and any pending organisation they created.
--
-- self_serve_create_org(): a ministry sets itself up. Rules:
--   - the caller's email domain must equal (or be a subdomain of) the
--     website domain they give — the same proof join_org_by_domain() uses;
--   - common free-mail domains cannot be a ministry's website domain;
--   - the organisation starts PENDING: it can prepare, not collect;
--   - one pending organisation per person at a time.
-- ----------------------------------------------------------------------------
create or replace function public._is_free_mail(p_domain text)
returns boolean language sql immutable as $$
  select lower(p_domain) = any (array[
    'gmail.com','googlemail.com','outlook.com','hotmail.com','live.com','msn.com','yahoo.com','yahoo.co.uk',
    'icloud.com','me.com','mac.com','aol.com','proton.me','protonmail.com','gmx.com','gmx.net','mail.com',
    'yandex.com','zoho.com','qq.com','163.com','web.de','hey.com','fastmail.com'
  ]);
$$;


create or replace function public.my_onboarding()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_email text; v_domain text;
begin
  if v_uid is null then return jsonb_build_object('signed_in', false); end if;
  select lower(email) into v_email from auth.users where id = v_uid;
  v_domain := split_part(v_email, '@', 2);

  return jsonb_build_object(
    'signed_in', true,
    'email', v_email,
    'free_mail', _is_free_mail(v_domain),
    'application', (
      select jsonb_build_object('org_name', w.org_name, 'status', w.status, 'created_at', w.created_at)
      from waitlist_contacts w where lower(w.email) = v_email limit 1
    ),
    'domain_matches', case when _is_free_mail(v_domain) then '[]'::jsonb else coalesce((
      select jsonb_agg(jsonb_build_object('slug', o.slug, 'name', o.name))
      from organisations o
      where o.is_demo = false and o.website_domain is not null
        and (lower(o.website_domain) = v_domain or v_domain like '%.' || lower(o.website_domain))
        and not exists (select 1 from org_members m where m.org_id = o.id and m.user_id = v_uid)
    ), '[]'::jsonb) end,
    'pending_orgs', coalesce((
      select jsonb_agg(jsonb_build_object('slug', o.slug, 'name', o.name))
      from organisations o join org_members m on m.org_id = o.id
      where m.user_id = v_uid and o.status = 'pending'
    ), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.my_onboarding() to authenticated;


create or replace function public.self_serve_create_org(
  p_name           text,
  p_short_name     text,
  p_website_domain text,
  p_country        text default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_email_domain text;
  v_site text := lower(btrim(regexp_replace(coalesce(p_website_domain, ''), '^(https?://)?(www\.)?|/.*$', '', 'g')));
  v_short text := lower(btrim(p_short_name));
  v_org uuid;
  v_inst uuid;
begin
  if v_uid is null then raise exception 'sign in first'; end if;
  select lower(email) into v_email from auth.users where id = v_uid;
  v_email_domain := split_part(v_email, '@', 2);

  if coalesce(btrim(p_name), '') = '' then raise exception 'your organisation''s name is required'; end if;
  if v_short !~ '^[a-z][a-z0-9-]{1,31}$' then
    raise exception 'short name must be 2–32 characters: lowercase letters, digits and hyphens, starting with a letter';
  end if;
  if v_site = '' or v_site !~ '^[a-z0-9.-]+\.[a-z]{2,}$' then raise exception 'enter your organisation''s website domain, like shoreline.org'; end if;
  if _is_free_mail(v_site) or _is_free_mail(v_email_domain) then
    raise exception 'self-serve setup needs an email address at your organisation''s own domain — a personal address can request access instead';
  end if;
  if v_email_domain <> v_site and v_email_domain not like '%.' || v_site then
    raise exception 'your email (%) must be at your organisation''s website domain (%)', v_email_domain, v_site;
  end if;
  if exists (select 1 from organisations where short_name = v_short or slug = v_short) then
    raise exception 'the short name % is already taken', v_short;
  end if;
  if exists (select 1 from organisations o where lower(o.website_domain) = v_site and o.is_demo = false) then
    raise exception 'an organisation with the domain % is already on the platform — claim access to it instead', v_site;
  end if;
  if exists (
    select 1 from organisations o join org_members m on m.org_id = o.id
     where m.user_id = v_uid and o.status = 'pending'
  ) then
    raise exception 'you already have an organisation waiting for approval';
  end if;

  select id into v_inst from instrument_versions where status in ('active', 'published') order by created_at desc limit 1;
  if v_inst is null then raise exception 'the platform has no active instrument yet'; end if;

  insert into organisations (name, slug, short_name, website_domain, country, status)
  values (btrim(p_name), v_short, v_short, v_site, nullif(btrim(p_country), ''), 'pending')
  returning id into v_org;

  insert into campaigns (org_id, instrument_version_id) values (v_org, v_inst);

  insert into app_users (id, email) values (v_uid, v_email) on conflict (id) do nothing;
  insert into org_members (org_id, user_id, role) values (v_org, v_uid, 'org_admin');

  update waitlist_contacts set status = 'onboarded', updated_at = now() where lower(email) = v_email;

  return jsonb_build_object('slug', v_short, 'status', 'pending');
end;
$$;

grant execute on function public.self_serve_create_org(text, text, text, text) to authenticated;


-- ─── 0035_instrument_change_requests.sql ───────────────────────────────

-- ============================================================================
-- The Jesus Index — instrument change proposals (migration 0035)
--
-- The instrument admin UI (/build/instrument) lets the Collab and
-- administrators browse the live item bank and PROPOSE changes to it. It
-- deliberately does not edit items in place:
--
--   - src/data/instrument.v4.json is the single source of truth (CLAUDE.md),
--     bundled into the survey so it runs offline;
--   - a scoring change must land in src/lib/scoring.ts AND the SQL
--     normaliser together, with a test;
--   - wording and scoring are researcher-owned.
--
-- So a proposal is recorded here, reviewed by researchers, and — if
-- accepted — implemented as an ordinary reviewed PR that bumps the version.
-- Responses stay bound to the version they were captured under.
-- ============================================================================

create table if not exists public.instrument_change_requests (
  id           uuid primary key default gen_random_uuid(),
  created_at   timestamptz not null default now(),
  version      text not null,                 -- the version the proposal was made against
  item_key     text,                          -- null for "add a new item"
  kind         text not null check (kind in ('wording', 'translation', 'tagging', 'scoring', 'options', 'new_item', 'remove_item', 'other')),
  locale       text,
  proposal     text not null check (length(proposal) between 1 and 4000),
  reason       text check (reason is null or length(reason) <= 4000),
  status       text not null default 'open' check (status in ('open', 'accepted', 'declined', 'implemented')),
  decision_note text,
  proposed_by  uuid references auth.users(id) on delete set null,
  decided_by   uuid references auth.users(id) on delete set null,
  decided_at   timestamptz
);

alter table public.instrument_change_requests enable row level security;
-- No policies: functions only.

create or replace function public.propose_instrument_change(
  p_version text, p_item_key text, p_kind text, p_proposal text, p_reason text default null, p_locale text default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'instrument proposals are for administrators and the Collab';
  end if;
  insert into instrument_change_requests (version, item_key, kind, locale, proposal, reason, proposed_by)
  values (btrim(p_version), nullif(btrim(p_item_key), ''), p_kind, nullif(btrim(p_locale), ''), btrim(p_proposal), nullif(btrim(p_reason), ''), auth.uid())
  returning id into v_id;
  return jsonb_build_object('id', v_id);
end;
$$;

grant execute on function public.propose_instrument_change(text, text, text, text, text, text) to authenticated;


create or replace function public.list_instrument_changes()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'instrument proposals are for administrators and the Collab';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', r.id, 'created_at', r.created_at, 'version', r.version, 'item_key', r.item_key,
      'kind', r.kind, 'locale', r.locale, 'proposal', r.proposal, 'reason', r.reason,
      'status', r.status, 'decision_note', r.decision_note,
      'proposed_by', (select u.email from app_users u where u.id = r.proposed_by),
      'decided_at', r.decided_at
    ) order by (r.status = 'open') desc, r.created_at desc)
    from instrument_change_requests r
  ), '[]'::jsonb);
end;
$$;

grant execute on function public.list_instrument_changes() to authenticated;


-- Deciding is an administrator's act — the record of a researcher decision,
-- not the change itself.
create or replace function public.decide_instrument_change(p_id uuid, p_status text, p_note text default null)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator records a decision on an instrument proposal';
  end if;
  if p_status not in ('open', 'accepted', 'declined', 'implemented') then
    raise exception 'status must be open, accepted, declined or implemented';
  end if;
  update instrument_change_requests
     set status = p_status, decision_note = nullif(btrim(p_note), ''), decided_by = auth.uid(), decided_at = now()
   where id = p_id;
  if not found then raise exception 'proposal not found'; end if;
end;
$$;

grant execute on function public.decide_instrument_change(uuid, text, text) to authenticated;


-- ─── 0036_public_campaign_fix_and_org_settings.sql ─────────────────────

-- ============================================================================
-- The Jesus Index — launch round (migration 0036)
--
-- 1. BUG: public links said "isn't collecting answers yet".
--    A survey writes to the campaign matching its audience: community →
--    slug 'default', public → slug 'open'. Organisations created by 0034's
--    admin_create_org() / self_serve_create_org() only ever got the 'default'
--    campaign, so every PUBLIC link (and /<org>/open) found no campaign and
--    refused — whatever its open/close dates said. Fixed three ways:
--      a. backfill an 'open' campaign for every organisation that lacks one;
--      b. whenever a 'default' campaign is created, create its 'open' twin;
--      c. saving a public distribution link makes sure the 'open' campaign
--         exists and is active.
--
-- 2. Organisations edit their OWN survey settings (until now only an
--    administrator could, through admin_update_org()):
--      org_update_settings()  name, logo, colour, welcome/closing messages
--      org_set_duration()     full (~7 min) or core (~3 min) item set
--      org_settings()         what the settings page reads
--    Active org_admin members only. Nothing here touches respondents.
-- ============================================================================


-- 1a. Backfill.
insert into public.campaigns (org_id, slug, audience, instrument_version_id, locale, active, item_set, scoring_version)
select c.org_id, 'open', 'public', c.instrument_version_id, c.locale, true, c.item_set, c.scoring_version
  from public.campaigns c
 where c.slug = 'default'
   and not exists (select 1 from public.campaigns o where o.org_id = c.org_id and o.slug = 'open');


-- 1b. Every new community campaign gets its public twin.
create or replace function public.ensure_open_twin()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.slug = 'default' and not exists (select 1 from campaigns where org_id = new.org_id and slug = 'open') then
    insert into campaigns (org_id, slug, audience, instrument_version_id, locale, active, item_set, scoring_version)
    values (new.org_id, 'open', 'public', new.instrument_version_id, new.locale, true, new.item_set, new.scoring_version);
  end if;
  return new;
end;
$$;

drop trigger if exists campaigns_open_twin on public.campaigns;
create trigger campaigns_open_twin
  after insert on public.campaigns
  for each row execute function public.ensure_open_twin();


-- 1c. A public link always has a live public campaign behind it.
create or replace function public.ensure_campaign_for_link()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_default campaigns%rowtype;
begin
  if new.audience = 'public' then
    if exists (select 1 from campaigns where org_id = new.org_id and slug = 'open') then
      update campaigns set active = true where org_id = new.org_id and slug = 'open' and active = false;
    else
      select * into v_default from campaigns where org_id = new.org_id and slug = 'default' order by created_at limit 1;
      if found then
        insert into campaigns (org_id, slug, audience, instrument_version_id, locale, active, item_set, scoring_version)
        values (new.org_id, 'open', 'public', v_default.instrument_version_id, v_default.locale, true, v_default.item_set, v_default.scoring_version);
      end if;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists distribution_links_ensure_campaign on public.distribution_links;
create trigger distribution_links_ensure_campaign
  after insert or update of audience on public.distribution_links
  for each row execute function public.ensure_campaign_for_link();


-- 2. Organisation self-serve settings.
create or replace function public._require_org_admin(p_org_slug text)
returns uuid language plpgsql stable security definer set search_path = public as $$
declare v_org uuid;
begin
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null or not exists (
    select 1 from org_members m
     where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active' and m.role = 'org_admin'
  ) then
    raise exception 'only an organisation admin can change survey settings';
  end if;
  return v_org;
end;
$$;

revoke all on function public._require_org_admin(text) from public, anon, authenticated;


create or replace function public.org_settings(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid; r organisations%rowtype;
begin
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null or not exists (select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active') then
    raise exception 'not authorised for this organisation';
  end if;
  select * into r from organisations where id = v_org;
  return jsonb_build_object(
    'name', r.name, 'short_name', r.short_name, 'logo_url', r.logo_url, 'brand_color', r.brand_color,
    'welcome_message', r.welcome_message, 'closing_message', r.closing_message, 'country', r.country,
    'status', r.status,
    'can_edit', exists (select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active' and m.role = 'org_admin'),
    'item_set', (select item_set from campaigns where org_id = v_org and slug = 'default' limit 1),
    'locales', (select coalesce(jsonb_agg(distinct locale), '[]'::jsonb) from campaigns where org_id = v_org)
  );
end;
$$;

grant execute on function public.org_settings(text) to authenticated;


create or replace function public.org_update_settings(p_org_slug text, p_patch jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_admin(p_org_slug);
begin
  if p_patch ? 'brand_color' and coalesce(p_patch->>'brand_color', '') !~ '^#[0-9a-fA-F]{6}$' then
    raise exception 'colour must look like #1f5f8b';
  end if;
  if p_patch ? 'logo_url' and coalesce(p_patch->>'logo_url', '') <> '' and p_patch->>'logo_url' !~ '^https://' then
    raise exception 'the logo must be an https:// image address';
  end if;
  if p_patch ? 'name' and length(btrim(coalesce(p_patch->>'name', ''))) not between 2 and 80 then
    raise exception 'the name must be 2–80 characters';
  end if;
  if (p_patch ? 'welcome_message' and length(coalesce(p_patch->>'welcome_message', '')) > 600)
     or (p_patch ? 'closing_message' and length(coalesce(p_patch->>'closing_message', '')) > 600) then
    raise exception 'messages must be 600 characters or fewer';
  end if;

  update organisations o set
    name            = coalesce(nullif(btrim(p_patch->>'name'), ''), o.name),
    brand_color     = coalesce(p_patch->>'brand_color', o.brand_color),
    logo_url        = case when p_patch ? 'logo_url' then nullif(btrim(p_patch->>'logo_url'), '') else o.logo_url end,
    welcome_message = case when p_patch ? 'welcome_message' then nullif(btrim(p_patch->>'welcome_message'), '') else o.welcome_message end,
    closing_message = case when p_patch ? 'closing_message' then nullif(btrim(p_patch->>'closing_message'), '') else o.closing_message end
  where o.id = v_org;
  return jsonb_build_object('ok', true);
end;
$$;

grant execute on function public.org_update_settings(text, jsonb) to authenticated;


-- Duration: which item set both of the organisation's campaigns field.
-- 'full' ≈ 7 minutes; 'core' ≈ 3 minutes (the twelve core items + context).
-- Responses stay bound to the instrument version they were answered under.
create or replace function public.org_set_duration(p_org_slug text, p_item_set text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_admin(p_org_slug);
begin
  if p_item_set not in ('full', 'core') then raise exception 'duration must be full or core'; end if;
  update campaigns set item_set = p_item_set where org_id = v_org and slug in ('default', 'open');
  return jsonb_build_object('item_set', p_item_set);
end;
$$;

grant execute on function public.org_set_duration(text, text) to authenticated;


-- ─── 0037_org_logo_uploads.sql ─────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — organisation logo uploads (migration 0037)
--
-- Survey settings (0036) let an organisation set its logo as a web address.
-- This adds direct upload: a public Supabase Storage bucket, `org-logos`,
-- where each organisation's logo lives under a folder named by its id —
--   org-logos/<organisation id>/logo-<timestamp>.png
-- — and only that organisation's ACTIVE ADMINS can add, replace or remove
-- files in its folder. Anyone can read (a logo is shown to every respondent),
-- which is why the bucket is public and holds nothing else.
--
-- Limits, enforced by Storage itself: 1 MB per file; PNG, JPEG or WebP only.
-- SVG is deliberately excluded (an SVG can carry script). The settings page
-- also shrinks images to at most 512 px before uploading, so a logo stays
-- light on a cheap phone.
--
-- A logo is an organisation's public branding — no respondent data is ever
-- stored here.
-- ============================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('org-logos', 'org-logos', true, 1048576, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;


-- True when the signed-in person is an active admin of the organisation
-- whose id is the first folder of this object path.
create or replace function public.can_manage_org_logo(p_name text)
returns boolean
language plpgsql stable security definer set search_path = public as $$
declare v_folder text := split_part(coalesce(p_name, ''), '/', 1);
begin
  if auth.uid() is null or v_folder !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return exists (
    select 1 from org_members m
     where m.org_id = v_folder::uuid and m.user_id = auth.uid()
       and m.status = 'active' and m.role = 'org_admin'
  );
end;
$$;

grant execute on function public.can_manage_org_logo(text) to authenticated;


-- Reading: logos are public (every respondent sees one), and Postgres needs
-- read access to a row before it can be replaced or removed — without this,
-- an admin's replace or remove silently affects nothing.
drop policy if exists "org-logos: anyone reads" on storage.objects;
create policy "org-logos: anyone reads" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'org-logos');

drop policy if exists "org-logos: admins add" on storage.objects;
create policy "org-logos: admins add" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'org-logos' and public.can_manage_org_logo(name));

drop policy if exists "org-logos: admins replace" on storage.objects;
create policy "org-logos: admins replace" on storage.objects
  for update to authenticated
  using (bucket_id = 'org-logos' and public.can_manage_org_logo(name))
  with check (bucket_id = 'org-logos' and public.can_manage_org_logo(name));

drop policy if exists "org-logos: admins remove" on storage.objects;
create policy "org-logos: admins remove" on storage.objects
  for delete to authenticated
  using (bucket_id = 'org-logos' and public.can_manage_org_logo(name));


-- The settings page needs the organisation's id to know its folder.
-- Same function as 0036, plus 'id'.
create or replace function public.org_settings(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid; r organisations%rowtype;
begin
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null or not exists (select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active') then
    raise exception 'not authorised for this organisation';
  end if;
  select * into r from organisations where id = v_org;
  return jsonb_build_object(
    'id', r.id,
    'name', r.name, 'short_name', r.short_name, 'logo_url', r.logo_url, 'brand_color', r.brand_color,
    'welcome_message', r.welcome_message, 'closing_message', r.closing_message, 'country', r.country,
    'status', r.status,
    'can_edit', exists (select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active' and m.role = 'org_admin'),
    'item_set', (select item_set from campaigns where org_id = v_org and slug = 'default' limit 1),
    'locales', (select coalesce(jsonb_agg(distinct locale), '[]'::jsonb) from campaigns where org_id = v_org)
  );
end;
$$;

grant execute on function public.org_settings(text) to authenticated;


-- ─── 0038_test_links_and_response_deletion.sql ─────────────────────────

-- ============================================================================
-- The Jesus Index — test links and admin response deletion (migration 0038)
--
-- 1. TEST LINKS. A distribution link can be marked as a test link. Everything
--    answered through it is kept apart — in test_sessions / test_responses,
--    never in sessions / responses — so it can NEVER reach a score, a count,
--    the map, a benchmark or Collab Intelligence: every one of those reads
--    sessions and responses, and test data simply isn't there. Test answers
--    are kept raw (never normalised or scored) and deleted automatically
--    after test_retention_days (7 by default).
--
--    Only the five functions that WRITE a session change, each gaining one
--    branch at the very top (start_session, save_response,
--    set_session_context, finish_session, delete_response). Their existing
--    bodies are otherwise identical.
--
-- 2. ADMIN RESPONSE DELETION. admin_response_deletion() lets a Collab
--    administrator delete real responses for one organisation — by link
--    and/or time window — after previewing the count and confirming it
--    exactly. Every deletion is written to campaign_action_log. Organisations
--    cannot delete responses themselves: if a ministry could remove answers
--    it didn't like, the Index would lose its credibility.
-- ============================================================================

insert into public.platform_settings (key, value, note) values
  ('test_retention_days', '7'::jsonb, 'Days a test link''s answers are kept before automatic deletion (migration 0038).')
on conflict (key) do nothing;

alter table public.distribution_links add column if not exists is_test boolean not null default false;

create table if not exists public.test_sessions (
  id         uuid primary key default gen_random_uuid(),
  link_id    uuid not null references public.distribution_links(id) on delete cascade,
  org_id     uuid not null references public.organisations(id) on delete cascade,
  locale     text,
  context    jsonb not null default '{}'::jsonb,
  completed  boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists idx_test_sessions_link on public.test_sessions(link_id);
create index if not exists idx_test_sessions_created on public.test_sessions(created_at);

create table if not exists public.test_responses (
  session_id uuid not null references public.test_sessions(id) on delete cascade,
  item_key   text not null,
  raw        jsonb,
  updated_at timestamptz not null default now(),
  primary key (session_id, item_key)
);

alter table public.test_sessions enable row level security;
alter table public.test_responses enable row level security;
-- No policies: written and read only through the functions in this file.


-- Automatic deletion. Called on every test session start (cheap: indexed),
-- and by an administrator at will.
create or replace function public.purge_expired_test_data()
returns int language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  delete from test_sessions
   where created_at < now() - make_interval(days => setting_int('test_retention_days', 7));
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;


-- Mark a link as a test link (or back), while it has no real responses.
-- Once real answers have come through a link, it can't become a test link:
-- that would silently change what those answers are.
create or replace function public.set_link_test(p_org_slug text, p_link_id uuid, p_is_test boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null or not exists (
    select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;
  if not exists (select 1 from distribution_links where id = p_link_id and org_id = v_org) then
    raise exception 'link not found';
  end if;
  if p_is_test and exists (select 1 from sessions where distribution_link_id = p_link_id) then
    raise exception 'this link already has real responses, so it can''t become a test link — make a new test link instead';
  end if;
  if not p_is_test and exists (select 1 from test_sessions where link_id = p_link_id) then
    raise exception 'this test link has test answers; delete them first or make a new link';
  end if;
  update distribution_links set is_test = p_is_test where id = p_link_id;
  return jsonb_build_object('id', p_link_id, 'is_test', p_is_test);
end;
$$;

grant execute on function public.set_link_test(text, uuid, boolean) to authenticated;


-- Which of an organisation's links are test links, and how many test
-- answers each holds right now (counts only).
create or replace function public.org_test_links(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid;
begin
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null or not exists (
    select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;
  return coalesce((
    select jsonb_object_agg(dl.id, jsonb_build_object(
      'started', (select count(*) from test_sessions t where t.link_id = dl.id),
      'completed', (select count(*) from test_sessions t where t.link_id = dl.id and t.completed),
      'retention_days', setting_int('test_retention_days', 7)))
    from distribution_links dl where dl.org_id = v_org and dl.is_test
  ), '{}'::jsonb);
end;
$$;

grant execute on function public.org_test_links(text) to authenticated;


-- Administrator: preview, then delete, real responses for one organisation.
--   Scope: a link (p_link_slug), a time window (p_from AND p_to), or both.
--   Never the whole organisation by accident: one of the two is required.
--   Call once with p_confirm = null to preview; call again with p_confirm set
--   to the previewed session count to delete. If the count has changed in
--   between (someone answered), nothing is deleted and the new count returns.
create or replace function public.admin_response_deletion(
  p_short_name text,
  p_link_slug  text default null,
  p_from       timestamptz default null,
  p_to         timestamptz default null,
  p_confirm    int default null,
  p_reason     text default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org organisations%rowtype;
  v_link uuid;
  v_sessions int; v_responses int; v_first timestamptz; v_last timestamptz;
  v_deleted int;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can delete responses'; end if;
  select * into v_org from organisations where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'no organisation with short name %', p_short_name; end if;

  if p_link_slug is not null then
    select id into v_link from distribution_links where org_id = v_org.id and slug = p_link_slug;
    if v_link is null then raise exception 'no link % on %', p_link_slug, v_org.short_name; end if;
  end if;
  if v_link is null and (p_from is null or p_to is null) then
    raise exception 'choose a link, or a start and end time — never the whole organisation at once';
  end if;
  if p_from is not null and p_to is not null and p_to <= p_from then
    raise exception 'the end time must be after the start time';
  end if;

  select count(*), min(s.created_at), max(s.created_at)
    into v_sessions, v_first, v_last
    from sessions s join campaigns c on c.id = s.campaign_id
   where c.org_id = v_org.id
     and (v_link is null or s.distribution_link_id = v_link)
     and (p_from is null or s.created_at >= p_from)
     and (p_to   is null or s.created_at <  p_to);

  select count(*) into v_responses
    from responses r join sessions s on s.id = r.session_id join campaigns c on c.id = s.campaign_id
   where c.org_id = v_org.id
     and (v_link is null or s.distribution_link_id = v_link)
     and (p_from is null or s.created_at >= p_from)
     and (p_to   is null or s.created_at <  p_to);

  if p_confirm is null or p_confirm <> v_sessions then
    return jsonb_build_object('preview', true, 'sessions', v_sessions, 'answers', v_responses,
                              'first', v_first, 'last', v_last,
                              'changed', p_confirm is not null and p_confirm <> v_sessions);
  end if;
  if coalesce(btrim(p_reason), '') = '' then raise exception 'say why these responses are being deleted — it goes in the action log'; end if;

  delete from sessions s using campaigns c
   where s.campaign_id = c.id and c.org_id = v_org.id
     and (v_link is null or s.distribution_link_id = v_link)
     and (p_from is null or s.created_at >= p_from)
     and (p_to   is null or s.created_at <  p_to);
  get diagnostics v_deleted = row_count;

  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org.id, 'admin', 'delete_responses', jsonb_build_object(
    'link', p_link_slug, 'from', p_from, 'to', p_to,
    'sessions', v_deleted, 'answers', v_responses, 'reason', btrim(p_reason)));

  return jsonb_build_object('preview', false, 'deleted_sessions', v_deleted, 'deleted_answers', v_responses);
end;
$$;

grant execute on function public.admin_response_deletion(text, text, timestamptz, timestamptz, int, text) to authenticated;


-- Administrator: delete an organisation's test answers now (logged).
create or replace function public.admin_purge_test_data(p_short_name text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_n int;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can delete test answers'; end if;
  select id into v_org from organisations where short_name = lower(btrim(p_short_name));
  if v_org is null then raise exception 'no organisation with short name %', p_short_name; end if;
  delete from test_sessions where org_id = v_org;
  get diagnostics v_n = row_count;
  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org, 'admin', 'purge_test_data', jsonb_build_object('test_sessions', v_n));
  return jsonb_build_object('deleted_test_sessions', v_n);
end;
$$;

grant execute on function public.admin_purge_test_data(text) to authenticated;



-- Administrator: an organisation's links with their real and test counts,
-- for the deletion tool's link picker.
create or replace function public.admin_org_links(p_short_name text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can list an organisation''s links here'; end if;
  select id into v_org from organisations where short_name = lower(btrim(p_short_name));
  if v_org is null then raise exception 'no organisation with short name %', p_short_name; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'slug', dl.slug, 'name', dl.name, 'is_test', dl.is_test,
      'real', (select count(*) from sessions s where s.distribution_link_id = dl.id),
      'test', (select count(*) from test_sessions t where t.link_id = dl.id)
    ) order by dl.created_at desc)
    from distribution_links dl where dl.org_id = v_org
  ), '[]'::jsonb);
end;
$$;

grant execute on function public.admin_org_links(text) to authenticated;

-- ── the five write functions, each with its test-link branch ─────────────
-- start_session: unchanged except for the test-link branch at the top of its body.
CREATE OR REPLACE FUNCTION public.start_session(p_campaign_id uuid, p_age_band text DEFAULT NULL::text, p_country text DEFAULT NULL::text, p_locale text DEFAULT 'en'::text, p_consent jsonb DEFAULT '{}'::jsonb, p_distribution_link_slug text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  new_id uuid;
  v_org_status text;
  v_org_id uuid;
  v_link_id uuid;
  v_now timestamptz := now();
begin
  -- Test links (migration 0038): a session started through a TEST link is
  -- written to test_sessions, never to sessions, so no score, count, map or
  -- Collab figure can ever see it. It still honours the link's open window.
  if p_distribution_link_slug is not null then
    declare v_tl public.distribution_links%rowtype; v_tid uuid;
    begin
      select dl.* into v_tl
        from public.distribution_links dl
        join public.campaigns c on c.org_id = dl.org_id
       where c.id = p_campaign_id and dl.slug = p_distribution_link_slug and dl.is_test;
      if found then
        if (v_tl.active_from is not null and now() < v_tl.active_from)
           or (v_tl.active_to is not null and now() > v_tl.active_to) then
          raise exception 'link is not open right now';
        end if;
        perform public.purge_expired_test_data();
        insert into public.test_sessions (link_id, org_id, locale, context)
        values (v_tl.id, v_tl.org_id, coalesce(p_locale, 'en'),
                jsonb_strip_nulls(jsonb_build_object('age_band', p_age_band, 'country', p_country)))
        returning id into v_tid;
        return v_tid;
      end if;
    end;
  end if;
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;

  select o.status, o.id into v_org_status, v_org_id
  from campaigns c join organisations o on o.id = c.org_id
  where c.id = p_campaign_id;

  if v_org_status = 'paused' then
    raise exception 'organisation access is paused';
  elsif v_org_status = 'closed' then
    raise exception 'organisation access is closed';
  end if;

  if p_distribution_link_slug is not null then
    select l.id into v_link_id
    from distribution_links l
    where l.org_id = v_org_id and l.slug = p_distribution_link_slug;

    if v_link_id is null then
      raise exception 'link not found';
    end if;

    if not exists (
      select 1 from distribution_links l
      where l.id = v_link_id
        and (l.active_from is null or l.active_from <= v_now)
        and (l.active_to   is null or l.active_to   >= v_now)
    ) then
      raise exception 'link is not open right now';
    end if;
  end if;

  insert into sessions (campaign_id, age_band, country, locale, consent, distribution_link_id)
  values (p_campaign_id, p_age_band, p_country,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb), v_link_id)
  returning id into new_id;
  return new_id;
end;
$function$;


-- save_response: unchanged except for the test-link branch at the top of its body.
CREATE OR REPLACE FUNCTION public.save_response(p_session_id uuid, p_item_key text, p_raw jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_item public.items%rowtype; v_iv uuid; v_norm numeric;
begin
  -- Test links (0038): answers to a test session go to test_responses, raw
  -- only — test answers are never normalised, scored or counted.
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    insert into public.test_responses (session_id, item_key, raw)
    values (p_session_id, p_item_key, p_raw)
    on conflict (session_id, item_key) do update set raw = excluded.raw, updated_at = now();
    return;
  end if;
  select c.instrument_version_id into v_iv
  from sessions s join campaigns c on c.id = s.campaign_id
  where s.id = p_session_id;
  if v_iv is null then raise exception 'session not found'; end if;

  select * into v_item from items where instrument_version_id = v_iv and key = p_item_key;
  if not found then raise exception 'unknown item %', p_item_key; end if;

  v_norm := public.ngjfi_normalize(v_item.type, v_item.scored, v_item.reverse_scored, v_item.scale, p_raw);

  insert into responses (session_id, item_id, item_key, raw_value, normalized, tier, question_domain, branch)
  values (p_session_id, v_item.id, p_item_key, p_raw, v_norm, v_item.tier, v_item.question_domain, v_item.branch)
  on conflict (session_id, item_id)
    do update set raw_value = excluded.raw_value, normalized = excluded.normalized, branch = excluded.branch;
end;
$function$;


-- set_session_context: unchanged except for the test-link branch at the top of its body.
CREATE OR REPLACE FUNCTION public.set_session_context(p_session_id uuid, p_field text, p_value text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Test links (0038)
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    update public.test_sessions set context = context || jsonb_build_object(p_field, p_value) where id = p_session_id;
    return;
  end if;
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;

  if p_field not in ('age_band', 'country', 'gender', 'city') then
    raise exception 'field % is not settable from the survey', p_field;
  end if;

  if p_value is not null and length(p_value) > 64 then
    raise exception 'value too long for %', p_field;
  end if;

  if    p_field = 'age_band' then update sessions set age_band = p_value where id = p_session_id;
  elsif p_field = 'country'  then update sessions set country  = p_value where id = p_session_id;
  elsif p_field = 'gender'   then update sessions set gender   = p_value where id = p_session_id;
  elsif p_field = 'city'     then update sessions set city     = p_value where id = p_session_id;
  end if;
end;
$function$;


-- finish_session: unchanged except for the test-link branch at the top of its body.
CREATE OR REPLACE FUNCTION public.finish_session(p_session_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Test links (0038)
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    update public.test_sessions set completed = true where id = p_session_id;
    return;
  end if;
  update sessions set completed = true where id = p_session_id;
end;
$function$;


-- delete_response: unchanged except for the test-link branch at the top of its body.
CREATE OR REPLACE FUNCTION public.delete_response(p_session_id uuid, p_item_key text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Test links (0038)
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    delete from public.test_responses where session_id = p_session_id and item_key = p_item_key;
    return;
  end if;
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;
  delete from responses where session_id = p_session_id and item_key = p_item_key;
end;
$function$;


-- ─── 0039_module_insights_and_instrument_adoption.sql ──────────────────

-- ============================================================================
-- The Jesus Index — insight modules (Belong–Trust) + safe instrument adoption
-- (migration 0039)
--
-- Instrument v5 = v4 unchanged + the Belong–Trust module: twelve unscored,
-- DRAFT single-select items (section "module", module "belong_trust";
-- question_domain belong / trust / context). This migration is the database
-- half of reporting them honestly, and of letting v5 go live at all.
--
-- 1. items.section. The instrument has carried a section tag on every item
--    since v3 (CLAUDE.md #3) but the items table never stored it, so SQL could
--    only find insight layers by hard-coded question_domain names. Stored now,
--    written by both seed scripts, backfilled here from each version's own
--    definition. A future module needs no migration: tag it section "module".
--
-- 2. insight_aggregates() reports every insight layer — Drivers, Journey and
--    any module — and now counts single-select answers (a JSON scalar) as
--    well as multi-select (a JSON array). Same privacy floor as before
--    (non-negotiable #6): n always, option counts only once the item's own n
--    clears min_group_n. Still never read by any score (non-negotiable #9):
--    tiers / domains / matrix / index are untouched — module answers have
--    normalized = null (scored = false), so they can't reach a score even
--    by accident.
--
-- 3. adopt_instrument_version(). Campaigns and waves bind to an instrument
--    version, save_response() only accepts keys from that version, and the
--    survey ships the newest JSON. So after v5 is seeded, every existing v4
--    campaign would reject the new keys. This repoints a campaign/wave ONLY
--    when the target version asks everything its current version asks (a
--    strict key superset, with identical scoring tags on every shared key), so
--    no campaign ever loses a question or has a question re-scored under it.
--    Responses keep their own item_id, so every past answer still binds to
--    the version it was captured under (non-negotiable #3). Not granted to
--    anon/authenticated — run by the seed scripts (Management API / service
--    role) only.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. items.section
-- ----------------------------------------------------------------------------
alter table public.items add column if not exists section text;

update public.items i
   set section = e->>'section'
  from public.instrument_versions iv,
       lateral jsonb_array_elements(iv.definition->'items') e
 where i.instrument_version_id = iv.id
   and e->>'key' = i.key
   and i.section is null;

-- ----------------------------------------------------------------------------
-- 2. insight_aggregates(): every insight layer, single- or multi-select.
-- ----------------------------------------------------------------------------
create or replace function public.insight_aggregates(
  p_org_id uuid, p_is_demo boolean, p_min_group_n int
)
returns jsonb
language sql stable security definer set search_path = public as $$
  with r as (
    select rsp.item_key, rsp.raw_value, s.id as sid
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    left join items i    on i.id = rsp.item_id
    where (rsp.question_domain in ('drivers', 'journey')
           or i.section in ('driver', 'journey', 'module'))
      and o.is_demo = p_is_demo
      and (p_org_id is null or o.id = p_org_id)
  ),
  item_n as (
    select item_key, count(distinct sid) as n from r group by item_key
  ),
  -- One row per (item, chosen option, respondent). An array is a
  -- multi-select; a string or number is a single-select; anything else
  -- (object, null, open text arrives as a string but open-text items are
  -- never tagged into these sections) degrades to zero option rows.
  opt_counts as (
    select r.item_key, opt.value as option_value, count(distinct r.sid) as n
    from r,
      jsonb_array_elements_text(
        case jsonb_typeof(r.raw_value)
          when 'array'  then r.raw_value
          when 'string' then jsonb_build_array(r.raw_value)
          when 'number' then jsonb_build_array(r.raw_value)
          else '[]'::jsonb
        end
      ) as opt(value)
    group by r.item_key, opt.value
  )
  select coalesce(jsonb_object_agg(
    item_n.item_key,
    jsonb_build_object(
      'n', item_n.n,
      'options', case when item_n.n >= p_min_group_n
        then coalesce(
          (select jsonb_object_agg(oc.option_value, oc.n) from opt_counts oc where oc.item_key = item_n.item_key),
          '{}'::jsonb
        )
        else null end
    )
  ), '{}'::jsonb)
  from item_n;
$$;

revoke all on function public.insight_aggregates(uuid, boolean, int) from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 3. adopt_instrument_version(): superset-only repointing.
-- ----------------------------------------------------------------------------
create or replace function public.adopt_instrument_version(p_version text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_target uuid;
  v_ok uuid[];
  v_campaigns int := 0;
  v_waves int := 0;
begin
  select id into v_target from instrument_versions where version = p_version;
  if v_target is null then raise exception 'instrument version % not found', p_version; end if;
  if not exists (select 1 from items where instrument_version_id = v_target) then
    raise exception 'instrument version % has no items — seed it first', p_version;
  end if;

  -- Versions the target is a safe successor to: every key they ask, the
  -- target asks too, with the same domain, tier, type, scored and reverse flags.
  select coalesce(array_agg(iv.id), '{}') into v_ok
  from instrument_versions iv
  where iv.id <> v_target
    and exists (select 1 from items where instrument_version_id = iv.id)
    and not exists (
      select 1 from items old
      where old.instrument_version_id = iv.id
        and not exists (
          select 1 from items nw
          where nw.instrument_version_id = v_target
            and nw.key = old.key
            and nw.question_domain = old.question_domain
            and nw.tier = old.tier
            and nw.type = old.type
            and nw.scored = old.scored
            and nw.reverse_scored = old.reverse_scored
        )
    );

  update campaigns set instrument_version_id = v_target where instrument_version_id = any(v_ok);
  get diagnostics v_campaigns = row_count;
  update waves set instrument_version_id = v_target where instrument_version_id = any(v_ok);
  get diagnostics v_waves = row_count;

  return jsonb_build_object(
    'adopted_into', p_version,
    'from_versions', (select coalesce(jsonb_agg(version), '[]') from instrument_versions where id = any(v_ok)),
    'campaigns', v_campaigns,
    'waves', v_waves,
    'left_behind', (select count(*) from campaigns where instrument_version_id <> v_target)
  );
end;
$$;

revoke all on function public.adopt_instrument_version(text) from public, anon, authenticated;


-- ─── 0040_single_instrument_no_core_only.sql ───────────────────────────

-- ============================================================================
-- The Jesus Index — one instrument, no shorter versions (migration 0040)
--
-- Until now a campaign or wave could field item_set 'core': the twelve J12
-- core items plus the four "about you" questions. That option is retired —
-- every survey asks the whole instrument, and branching alone decides who sees
-- what. (It was also broken: the J12 items are gated on the screener, which
-- the core set never included, so a core respondent was asked four questions.)
--
-- The J12 `core` flag stays on the twelve items as a label for reporting; it
-- just can no longer be used to shorten a survey.
--
--   1. Every existing campaign and wave moves to 'full'.
--   2. 'full' becomes the only allowed value, and the default.
--   3. A trigger holds that line for any caller still passing 'core'
--      (campaign_upsert() and the wave RPCs default p_item_set to 'core'), so
--      an old console tab can't fail — it simply gets the full instrument.
--   4. org_set_duration() — the organisation's "Short · about 3 minutes"
--      switch — now only accepts 'full'. Its tile is gone from Survey settings.
--
-- Responses are untouched: answers already given under a core campaign keep
-- their own item_id and instrument version (non-negotiable #3).
-- ============================================================================

update public.campaigns set item_set = 'full' where item_set is distinct from 'full';
update public.waves     set item_set = 'full' where item_set is distinct from 'full';

alter table public.campaigns drop constraint if exists campaigns_item_set_check;
alter table public.waves     drop constraint if exists waves_item_set_check;
alter table public.campaigns alter column item_set set default 'full';
alter table public.waves     alter column item_set set default 'full';
alter table public.campaigns add constraint campaigns_item_set_check check (item_set = 'full');
alter table public.waves     add constraint waves_item_set_check     check (item_set = 'full');

comment on column public.campaigns.item_set is
  'Always ''full'' since migration 0040 — one instrument, no shorter versions. Kept for history.';
comment on column public.waves.item_set is
  'Always ''full'' since migration 0040 — one instrument, no shorter versions. Kept for history.';

create or replace function public.force_full_item_set()
returns trigger language plpgsql as $$
begin
  new.item_set := 'full';
  return new;
end;
$$;

drop trigger if exists trg_campaigns_full_item_set on public.campaigns;
create trigger trg_campaigns_full_item_set
  before insert or update of item_set on public.campaigns
  for each row execute function public.force_full_item_set();

drop trigger if exists trg_waves_full_item_set on public.waves;
create trigger trg_waves_full_item_set
  before insert or update of item_set on public.waves
  for each row execute function public.force_full_item_set();

create or replace function public.org_set_duration(p_org_slug text, p_item_set text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_admin(p_org_slug);
begin
  if p_item_set is distinct from 'full' then
    raise exception 'there is one instrument and no shorter version — duration is always full';
  end if;
  update campaigns set item_set = 'full' where org_id = v_org and slug in ('default', 'open');
  return jsonb_build_object('item_set', 'full');
end;
$$;

grant execute on function public.org_set_duration(text, text) to authenticated;


-- ─── 0041_collab_insights_and_export.sql ───────────────────────────────

-- ============================================================================
-- The Jesus Index — Collab Intelligence "Insights" tab + Export (migration 0041)
--
-- Adds the data behind a third view on the Collab Intelligence frame
-- (beside "J12 matrix" and "Heat map"), and the year-keyed figures the new
-- Export section writes out:
--
--   timeline            per year: sessions started, sessions completed
--   countries_by_year   per year: distinct countries reached (+ distinct total)
--   languages_by_year   per year: distinct survey languages used, with counts
--   locality            per registered locality per year: year-on-year
--                       RETENTION — this year's completions ÷ last year's,
--                       capped at 1.00 — triangulated against where the
--                       respondents themselves said they are
--   index_by_year       per year: funnel / domains / J12 matrix, so an export
--                       filtered to a year is actually that year's figures
--
-- Definitions, chosen to agree with what already exists:
--   * YEAR is the calendar year the session started — the same basis as
--     blended_trend() (0019/0029). A completion counts toward the year its
--     session began. The org dashboard's season boundary (0030) is NOT used
--     here; the Collab-wide trend has always been calendar-year.
--   * LOCALITY is where the SURVEY was registered when it was created:
--     distribution_links.registered_country (the link a session came in
--     through), else campaigns.registered_country, else the organisation's
--     country. Both columns are new here and stamped at insert from the
--     organisation's country, so a later change to the organisation's
--     country does not move surveys that already exist. Existing rows are
--     backfilled the same way.
--   * TRIANGULATION: sessions.country is the respondent's own answer (free
--     text). Per locality-year we report the share of respondents who
--     answered it whose answer matches the registered locality
--     (case/space-insensitive). Reported only once min_group_n answered.
--   * STARTED is every session row (start_session() creates it on the first
--     screen); COMPLETED is sessions.completed. Both include respondents on
--     either branch — this is reach, not a score.
--
-- RETENTION for year Y = completions(Y) ÷ completions(Y-1), same locality,
-- capped at 1.00. A locality's first year, or a year after a gap, is a
-- baseline (no rate). A locality that had completions last year and none
-- this year reads 0.00 — the drop-off is the signal. If last year was
-- suppressed, this year's rate is withheld too (it would reveal last year's n).
--
-- New versioned config (non-negotiable #1/#3 — thresholds are data):
--   locality_rate_bands   the exceptional / healthy / average / low cut-offs
-- A placeholder proposed with the feature, for the researchers and the
-- Collab to move without a deploy.
--
-- Privacy, unchanged posture:
--   * Aggregates only. No row, no session id, no city, ever leaves.
--   * A locality×year cell below min_group_n returns neither n nor rate —
--     only `suppressed: true` — so a tiny country-year can't be read off.
--   * index_by_year only carries scores for a year whose completions clear
--     critical_mass_gate; below it the year returns n and nothing else.
--   * collab_insights() applies the SAME publish gate as
--     collab_intelligence(): nothing until publish_global_view is true and
--     the live space has cleared critical_mass_gate.
--
-- Data retention: purge_stale_respondent_data() (0019) deletes sessions older than
-- 24 months after folding their SCORES into retained_aggregates — but not
-- their counts, so a year-by-year timeline would quietly lose its early
-- years the first time the purge ran. This migration adds retained_activity
-- (org + year + locality + locale → started, completed, triangulation counts) and redefines the
-- purge to fold into it before deleting. Same shape and same reasoning as
-- retained_aggregates: already anonymous, is_demo captured at archive time.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. Config
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('locality_rate_bands', '{"exceptional": 0.9, "healthy": 0.7, "average": 0.5, "low": 0.3}'::jsonb,
   'Cut-offs for the Insights locality retention rate (0–1: this year''s completions ÷ last year''s, same registered locality, capped at 1). At or above exceptional → exceptional; healthy → healthy; average → average; low → low; below low → not yet. Read by the UI from collab_insights(), never restated in code. A placeholder, not a finding.')
on conflict (key) do nothing;


-- ----------------------------------------------------------------------------
-- 2. Where a survey was registered, stamped when it is created
-- ----------------------------------------------------------------------------
alter table public.campaigns          add column if not exists registered_country text;
alter table public.distribution_links add column if not exists registered_country text;

comment on column public.campaigns.registered_country is
  'The locality this survey was registered to when created. Stamped from the organisation''s country at insert if not given; not moved by later changes to the organisation. The Insights locality unit.';
comment on column public.distribution_links.registered_country is
  'The locality this survey link was registered to when created. Stamped from the organisation''s country at insert if not given. Takes precedence over the campaign''s for sessions that came in through this link.';

create or replace function public.stamp_registered_country()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if nullif(btrim(coalesce(new.registered_country, '')), '') is null then
    select nullif(btrim(o.country), '') into new.registered_country from organisations o where o.id = new.org_id;
  else
    new.registered_country := btrim(new.registered_country);
  end if;
  return new;
end;
$$;
revoke all on function public.stamp_registered_country() from public, anon, authenticated;

drop trigger if exists campaigns_stamp_registered_country on public.campaigns;
create trigger campaigns_stamp_registered_country
  before insert on public.campaigns
  for each row execute function public.stamp_registered_country();

drop trigger if exists distribution_links_stamp_registered_country on public.distribution_links;
create trigger distribution_links_stamp_registered_country
  before insert on public.distribution_links
  for each row execute function public.stamp_registered_country();

-- Backfill: existing surveys take their organisation's country as it is now,
-- which is the best record available of where they were registered.
update public.campaigns c set registered_country = nullif(btrim(o.country), '')
  from public.organisations o where o.id = c.org_id and c.registered_country is null;
update public.distribution_links l set registered_country = nullif(btrim(o.country), '')
  from public.organisations o where o.id = l.org_id and l.registered_country is null;

-- The one definition of a session's locality, shared by the rollup and the
-- purge so the two can never disagree.
create or replace function public.session_locality(p_link uuid, p_campaign uuid)
returns text language sql stable security definer set search_path = public as $$
  select coalesce(
    (select nullif(btrim(registered_country), '') from distribution_links where id = p_link),
    (select nullif(btrim(c.registered_country), '') from campaigns c where c.id = p_campaign),
    (select nullif(btrim(o.country), '') from campaigns c join organisations o on o.id = c.org_id where c.id = p_campaign));
$$;
revoke all on function public.session_locality(uuid, uuid) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 3. retained_activity — counts that survive the respondent-data purge
-- ----------------------------------------------------------------------------
create table if not exists public.retained_activity (
  org_id      uuid not null references public.organisations(id) on delete cascade,
  is_demo     boolean not null,
  year        int not null,
  country     text not null default '',   -- the registered locality; '' = not recorded (a PK column can't be null)
  locale      text not null default '',
  started     int not null default 0,
  completed   int not null default 0,
  answered    int not null default 0,     -- completed sessions that gave a country
  matched     int not null default 0,     -- …whose answer matched the registered locality
  updated_at  timestamptz not null default now(),
  primary key (org_id, year, country, locale)
);

alter table public.retained_activity enable row level security;
-- No policies: read only through the security-definer functions below.

comment on table public.retained_activity is
  'Per org/year/registered-locality/locale session counts for sessions deleted by purge_stale_respondent_data(). Lets the Insights timeline and retention keep years that have aged out of the raw tables. Already anonymous: counts only.';


-- ----------------------------------------------------------------------------
-- 4. purge_stale_respondent_data() — now also folds counts before deleting.
--    Body is 0019's, unchanged, plus the retained_activity insert.
-- ----------------------------------------------------------------------------
create or replace function public.purge_stale_respondent_data(p_cutoff_months int default 24)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_cutoff timestamptz := now() - (p_cutoff_months || ' months')::interval;
  v_archived_rows int;
  v_activity_rows int;
  v_deleted_sessions int;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can purge respondent data';
  end if;

  with stale as (
    select rsp.question_domain, rsp.tier, rsp.normalized,
           extract(year from s.created_at)::int as yr, c.org_id, o.is_demo
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where s.created_at < v_cutoff and rsp.normalized is not null
  ),
  agg as (
    select org_id, is_demo, yr, question_domain, tier, round(avg(normalized),1) m, count(*) n
    from stale group by org_id, is_demo, yr, question_domain, tier
  )
  insert into retained_aggregates (org_id, is_demo, year, question_domain, tier, mean, n)
  select org_id, is_demo, yr, question_domain, tier, m, n from agg
  on conflict (org_id, year, question_domain, tier) do update
    set mean = round(
          ((retained_aggregates.mean * retained_aggregates.n) + (excluded.mean * excluded.n))
          / nullif(retained_aggregates.n + excluded.n, 0), 1),
        n = retained_aggregates.n + excluded.n,
        updated_at = now();

  get diagnostics v_archived_rows = row_count;

  -- New in 0041: the counts behind the Insights timeline and retention, additive.
  insert into retained_activity (org_id, is_demo, year, country, locale, started, completed, answered, matched)
  select org_id, is_demo, yr, coalesce(loc, ''), locale,
         count(*), count(*) filter (where completed),
         count(*) filter (where completed and said is not null),
         count(*) filter (where completed and said is not null and lower(said) = lower(loc))
  from (
    select c.org_id, o.is_demo, extract(year from s.created_at)::int yr,
           session_locality(s.distribution_link_id, s.campaign_id) loc,
           coalesce(s.locale, '') locale, s.completed, nullif(btrim(s.country), '') said
      from sessions s
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
     where s.created_at < v_cutoff
  ) x
  group by 1, 2, 3, 4, 5
  on conflict (org_id, year, country, locale) do update
    set started    = retained_activity.started   + excluded.started,
        completed  = retained_activity.completed + excluded.completed,
        answered   = retained_activity.answered  + excluded.answered,
        matched    = retained_activity.matched   + excluded.matched,
        updated_at = now();

  get diagnostics v_activity_rows = row_count;

  -- responses cascade-delete with their session (0001: on delete cascade)
  delete from sessions where created_at < v_cutoff;
  get diagnostics v_deleted_sessions = row_count;

  return jsonb_build_object(
    'cutoff', v_cutoff,
    'sessions_deleted', v_deleted_sessions,
    'aggregate_buckets_touched', v_archived_rows,
    'activity_buckets_touched', v_activity_rows
  );
end;
$$;

grant execute on function public.purge_stale_respondent_data(int) to authenticated;


-- ----------------------------------------------------------------------------
-- 5a. collab_insights_for(p_is_demo) — the shared body. NOT granted to
--     anon/authenticated (same posture as blended_trend / insight_aggregates):
--     it has no gate of its own; the wrappers below decide that.
-- ----------------------------------------------------------------------------
create or replace function public.collab_insights_for(p_is_demo boolean)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_gate        int   := setting_int('critical_mass_gate', 400);
  v_min_group_n int   := setting_int('min_group_n', 10);
  v_bands       jsonb := coalesce((select value from platform_settings where key = 'locality_rate_bands'),
                                  '{"exceptional":0.9,"healthy":0.7,"average":0.5,"low":0.3}'::jsonb);
  j_counts jsonb;
  j_index  jsonb;
begin
  -- Built as two statements rather than one: each half is quick on its own,
  -- but a single statement joining both gave the planner room for a plan
  -- ~30× slower on the demo seed (17 s vs < 0.5 s).

  -- ── A. Counts: timeline, countries, languages, locality ──────────────────
  -- Pre-grouped to locality × year × locale before anything reads it, so
  -- every figure below scans a few hundred rows, not every session.
  with ses as materialized (
    select extract(year from s.created_at)::int yr, o.region,
           -- inlined session_locality(): a join, not a lookup per row
           coalesce(nullif(btrim(dl.registered_country), ''), nullif(btrim(c.registered_country), ''), nullif(btrim(o.country), '')) loc,
           nullif(s.locale, '') locale, s.completed, nullif(btrim(s.country), '') said
      from sessions s
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      left join distribution_links dl on dl.id = s.distribution_link_id
     where o.is_demo = p_is_demo
  ),
  act as materialized (
    select yr, loc country, min(region) region, locale,
           count(*)::bigint started, (count(*) filter (where completed))::bigint completed,
           (count(*) filter (where completed and said is not null))::bigint answered,
           (count(*) filter (where completed and said is not null and lower(said) = lower(loc)))::bigint matched
      from ses group by yr, loc, locale
    union all
    -- … plus whatever the purge has already folded away
    select ra.year, nullif(ra.country, ''), min(o.region), nullif(ra.locale, ''),
           sum(ra.started)::bigint, sum(ra.completed)::bigint, sum(ra.answered)::bigint, sum(ra.matched)::bigint
      from retained_activity ra
      join organisations o on o.id = ra.org_id
     where ra.is_demo = p_is_demo
     group by ra.year, 2, 4
  ),
  -- one row per locality per year from its first year to the latest year
  -- anywhere, so a locality that went quiet shows as a 0, not a gap
  ly as (
    select country, min(region) region, yr, sum(completed) n, sum(answered) answered, sum(matched) matched
      from act where country is not null group by country, yr
  ),
  grid as (
    select l.country, l.region, y.yr, coalesce(ly.n, 0) n, coalesce(ly.answered, 0) answered, coalesce(ly.matched, 0) matched,
           ly.yr is not null present
      from (select country, min(region) region, min(yr) first_yr from ly group by country) l
      cross join (select distinct yr from act) y
      left join ly on ly.country = l.country and ly.yr = y.yr
     where y.yr >= l.first_yr
  ),
  ret as (
    select g.*, p.n prev_n, p.present prev_present
      from grid g left join grid p on p.country = g.country and p.yr = g.yr - 1
  )
  select jsonb_build_object(
    'years',     coalesce((select jsonb_agg(yr order by yr) from (select distinct yr from act) y), '[]'::jsonb),
    'timeline',  coalesce((select jsonb_agg(jsonb_build_object('year', yr, 'started', st, 'completed', co) order by yr)
                             from (select yr, sum(started) st, sum(completed) co from act group by yr) t), '[]'::jsonb),
    'countries_by_year', coalesce((select jsonb_agg(jsonb_build_object('year', yr, 'countries', n) order by yr)
                             from (select yr, count(distinct country) n from act group by yr) t), '[]'::jsonb),
    'countries_total',   (select count(distinct country) from act),
    'languages_by_year', coalesce((select jsonb_agg(jsonb_build_object('year', yr, 'languages', langs, 'locales', locales) order by yr)
                             from (select yr, count(*) filter (where locale is not null) langs,
                                          coalesce(jsonb_agg(jsonb_build_object('code', locale, 'n', n) order by n desc, locale)
                                                     filter (where locale is not null), '[]'::jsonb) locales
                                     from (select yr, locale, sum(started) n from act group by yr, locale) l
                                    group by yr) t), '[]'::jsonb),
    'languages_total',   (select count(distinct locale) from act),
    'locality_rates', coalesce((
        select jsonb_agg(jsonb_build_object('locality', country, 'region', region, 'cells', cells) order by total desc, country)
          from (select country, min(region) region, sum(n) total,
                       jsonb_object_agg(yr::text,
                         case
                           -- 0 identifies no one: a locality that went quiet shows its drop-off
                           when n = 0 and prev_n >= v_min_group_n
                             then jsonb_build_object('n', 0, 'prev_n', prev_n, 'rate', 0)
                           when n = 0 and prev_n > 0 then jsonb_build_object('n', 0, 'prev_suppressed', true)
                           when n = 0 then jsonb_build_object('n', 0)
                           when n < v_min_group_n then jsonb_build_object('suppressed', true)
                           else jsonb_build_object('n', n)
                             || case
                                  when prev_n is null or prev_n = 0 then jsonb_build_object('baseline', true)
                                  when prev_n < v_min_group_n then jsonb_build_object('prev_suppressed', true)
                                  else jsonb_build_object('prev_n', prev_n, 'rate', round(least(1.0, n::numeric / prev_n), 2))
                                end
                             || case when answered >= v_min_group_n
                                  then jsonb_build_object('answered', answered, 'match', round(matched::numeric / answered, 2))
                                  else '{}'::jsonb end
                         end) cells
                  from ret group by country) x), '[]'::jsonb)
  ) into j_counts;

  -- ── B. Per-year scores, blended with archived score buckets exactly as
  --      blended_trend() does (weighted by response count, 0–100 until the
  --      final ngjfi_to_5). A year carries scores only once its n clears
  --      critical_mass_gate. ─────────────────────────────────────────────────
  with sc_live as (
    select extract(year from s.created_at)::int yr, rsp.question_domain dom, rsp.tier,
           avg(rsp.normalized) m, count(*) n
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
     where rsp.normalized is not null
       and o.is_demo = p_is_demo
       and (rsp.branch is distinct from 'unengaged')
     group by 1, 2, 3
  ),
  sc as (
    select yr, dom, tier, m, n from sc_live
    union all
    select year, question_domain, tier, mean, n from retained_aggregates where is_demo = p_is_demo
  ),
  -- n behind a year's scores: live sessions with a scored engaged answer,
  -- plus archived completions (the archive can't split by branch)
  yr_n as (
    select yr, sum(n) n from (
      select extract(year from s.created_at)::int yr, count(distinct s.id) n
        from responses rsp
        join sessions s      on s.id = rsp.session_id
        join campaigns c     on c.id = s.campaign_id
        join organisations o on o.id = c.org_id
       where rsp.normalized is not null and o.is_demo = p_is_demo
         and (rsp.branch is distinct from 'unengaged')
       group by 1
      union all
      select year, sum(completed) from retained_activity where is_demo = p_is_demo group by year
    ) u group by yr
  ),
  cell as (select yr, dom, tier, ngjfi_to_5(sum(m * n) / nullif(sum(n), 0)) v from sc group by yr, dom, tier),
  fun  as (select yr, tier,      ngjfi_to_5(sum(m * n) / nullif(sum(n), 0)) v from sc group by yr, tier),
  dmn  as (select yr, dom,       ngjfi_to_5(sum(m * n) / nullif(sum(n), 0)) v from sc group by yr, dom)
  select coalesce(jsonb_agg(
           case when yn.n >= v_gate then jsonb_build_object(
             'year', yn.yr, 'n', yn.n,
             'funnel',  (select jsonb_object_agg(tier, v) from fun where fun.yr = yn.yr),
             'domains', (select jsonb_object_agg(dom, v)  from dmn where dmn.yr = yn.yr),
             'matrix',  (select jsonb_object_agg(dom, tiers) from
                          (select dom, jsonb_object_agg(tier, v) tiers from cell where cell.yr = yn.yr group by dom) z))
           else jsonb_build_object('year', yn.yr, 'n', yn.n, 'suppressed', true) end
         order by yn.yr), '[]'::jsonb)
    into j_index
    from yr_n yn;

  return jsonb_build_object(
    'gate',        v_gate,
    'min_group_n', v_min_group_n,
    'locality',    jsonb_build_object('unit', 'registered_country', 'measure', 'retention', 'bands', v_bands)
  ) || j_counts || jsonb_build_object('index_by_year', j_index);
end;
$$;

revoke all on function public.collab_insights_for(boolean) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 5b. The two callable wrappers — the same live/demo pair as
--    collab_intelligence() / collab_intelligence_demo().
-- ----------------------------------------------------------------------------
create or replace function public.collab_insights()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_gate    int     := setting_int('critical_mass_gate', 400);
  v_publish boolean := setting_bool('publish_global_view', false);
  v_total   bigint;
begin
  -- collab_intelligence()'s publish check, plus sessions the purge has
  -- already folded into retained_activity. Without that second term the
  -- first purge would drop the live space back under the gate and switch
  -- this whole view off. (collab_intelligence() carries the same latent
  -- gap; left for its own change rather than widened here.)
  select count(distinct s.id) into v_total
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where o.is_demo = false;
  v_total := v_total + coalesce((select sum(started) from retained_activity where is_demo = false), 0);

  if not v_publish or v_total < v_gate then
    return jsonb_build_object(
      'space', 'live', 'published', false,
      'reason', case when not v_publish then 'awaiting_release' else 'below_critical_mass' end,
      'gate', v_gate, 'completions', v_total);
  end if;

  return jsonb_build_object('space', 'live', 'published', true) || collab_insights_for(false);
end;
$$;

create or replace function public.collab_insights_demo()
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('space', 'demo', 'published', true) || collab_insights_for(true);
$$;

grant execute on function public.collab_insights()      to anon, authenticated;
grant execute on function public.collab_insights_demo() to anon, authenticated;


-- ─── 0042_pilot_safeguards.sql ─────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — pilot safeguards (migration 0042)
--
-- The last set of guards before real respondents, most of them 13–17. Each one
-- closes a gap found in the pilot-readiness audit (Sep 2026):
--
--   1. Edge-consent attestation. Consent is gathered by the organisation, never
--      held centrally (non-negotiable #2) — but until now nothing recorded that
--      the organisation had SAID it gathered it. A live organisation now cannot
--      receive a single response until an org admin (or an administrator, on
--      their behalf, logged) attests that it has obtained the consent its
--      context requires. The attestation is a timestamp, a person and the
--      version of the statement they agreed to. Nothing about any respondent.
--      Demo organisations are exempt (the sandbox has no respondents).
--
--   2. discard_session(). The age question gains an "under 13" answer that ends
--      the survey (instrument config, not code). Nothing about that person may
--      stay behind, so the phone asks the server to delete the in-progress
--      session outright. Only an INCOMPLETE session can be discarded, and only
--      by whoever holds its id — the same trust model as delete_response().
--
--   3. Identifier redaction. Free text (who_is_jesus, city, country) is the one
--      route by which identifying text could reach a database designed to hold
--      none. Email addresses, phone numbers, web addresses and @handles are
--      replaced with [removed] before a row is written — in the live AND test
--      tables. Deliberately conservative: it cannot catch a typed name, which
--      is why the respondent is also asked not to write one. Option values
--      (snake_case codes, age bands like 13_17) never match these patterns.
--
--   4. Retention is a decision, not a default. purge_stale_respondent_data()
--      used to default to 24 months, which would have deleted the raw rows that
--      re-scoring (non-negotiable #3) and trend lines to 2033 depend on. It now
--      refuses to run until platform_settings.respondent_retention_months has
--      been set by a person, and never purges younger rows than that setting.
--
--   5. pilot_readiness(). One administrator call that answers "may we go?"
--      from the database's own state — the checks that don't live in code.
--
--   6. Rooms never name a small place. A link's "places" list now needs
--      min_group_n completed respondents per place before it names one.
--
--   7. resolve_distribution_link() reports is_test, so the survey can let a
--      test link run before the organisation has attested.
--
-- Nothing here stores or exposes anything about a respondent.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. Edge-consent attestation
-- ----------------------------------------------------------------------------
alter table public.organisations add column if not exists consent_attested_at timestamptz;
alter table public.organisations add column if not exists consent_attested_by uuid references auth.users(id) on delete set null;
alter table public.organisations add column if not exists consent_statement_version text;

comment on column public.organisations.consent_attested_at is
  'When an org admin (or an administrator on their behalf) attested that the organisation has obtained the consent its context requires — including parental consent for 13–17s where required. No respondent data. Migration 0042.';

insert into public.platform_settings (key, value, note) values
  ('consent_statement_version', '"2026-10-v1"'::jsonb,
   'The version of the edge-consent statement an organisation must attest to (src/lib/consent.ts holds the wording). Bump both together when the wording changes; organisations attested to an older version keep collecting, and the console asks them to re-confirm.')
on conflict (key) do nothing;

create or replace function public.attest_edge_consent(p_org_slug text, p_statement_version text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org uuid;
  v_authority text;
  v_current text := (select value #>> '{}' from platform_settings where key = 'consent_statement_version');
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'organisation not found'; end if;

  if exists (select 1 from org_members m
              where m.org_id = v_org and m.user_id = auth.uid()
                and m.status = 'active' and m.role = 'org_admin') then
    v_authority := 'own_organisation';
  elsif my_role() = 'admin' then
    v_authority := 'administrator';
  else
    raise exception 'only an organisation admin can confirm consent for this organisation';
  end if;

  if p_statement_version is distinct from v_current then
    raise exception 'the consent statement has changed — reload the page and read the current version';
  end if;

  update organisations
     set consent_attested_at = now(),
         consent_attested_by = auth.uid(),
         consent_statement_version = p_statement_version
   where id = v_org;

  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org, v_authority, 'attest_edge_consent',
          jsonb_build_object('statement_version', p_statement_version));

  return public.org_consent_status(p_org_slug);
end;
$$;
grant execute on function public.attest_edge_consent(text, text) to authenticated;

create or replace function public.org_consent_status(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r organisations%rowtype;
        v_current text := (select value #>> '{}' from platform_settings where key = 'consent_statement_version');
begin
  select * into r from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if r.id is null then raise exception 'organisation not found'; end if;
  if auth.uid() is null or not (
       exists (select 1 from org_members m where m.org_id = r.id and m.user_id = auth.uid() and m.status = 'active')
       or my_role() = 'admin') then
    raise exception 'not authorised for this organisation';
  end if;
  return jsonb_build_object(
    'attested', r.consent_attested_at is not null,
    'attested_at', r.consent_attested_at,
    'statement_version', r.consent_statement_version,
    'current_version', v_current,
    'current', r.consent_statement_version is not distinct from v_current,
    'required', not r.is_demo,
    'can_attest', exists (select 1 from org_members m where m.org_id = r.id and m.user_id = auth.uid()
                             and m.status = 'active' and m.role = 'org_admin') or my_role() = 'admin'
  );
end;
$$;
grant execute on function public.org_consent_status(text) to authenticated;

-- Belt and braces, the same pattern as 0034's pending-organisation trigger:
-- whatever path creates a live session, an organisation that has not attested
-- cannot receive one. Test links write to test_sessions and are unaffected, so
-- a ministry can still try its survey before it attests.
create or replace function public.refuse_sessions_without_consent()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (
    select 1 from campaigns c join organisations o on o.id = c.org_id
     where c.id = new.campaign_id and not o.is_demo and o.consent_attested_at is null
  ) then
    raise exception 'this organisation has not yet confirmed consent and is not collecting responses yet';
  end if;
  return new;
end;
$$;

drop trigger if exists sessions_refuse_without_consent on public.sessions;
create trigger sessions_refuse_without_consent
  before insert on public.sessions
  for each row execute function public.refuse_sessions_without_consent();


-- ----------------------------------------------------------------------------
-- 2. discard_session — an ineligible respondent leaves nothing behind
-- ----------------------------------------------------------------------------
create or replace function public.discard_session(p_session_id uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  -- Test links (0038) first, the same routing every survey RPC uses.
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    delete from public.test_sessions where id = p_session_id and not completed;
    return;
  end if;
  -- A completed session is part of an organisation's results; only an
  -- administrator may remove it (admin_response_deletion, 0038).
  if exists (select 1 from sessions where id = p_session_id and completed) then
    raise exception 'a completed response cannot be discarded';
  end if;
  -- responses cascade (0001). A missing id is a no-op: the phone may retry a
  -- discard whose reply was lost, and that must succeed quietly.
  delete from sessions where id = p_session_id and not completed;
end;
$$;
grant execute on function public.discard_session(uuid) to anon, authenticated;


-- ----------------------------------------------------------------------------
-- 3. Identifier redaction on free text
-- ----------------------------------------------------------------------------
create or replace function public.redact_identifiers(p text)
returns text
language sql immutable set search_path = public as $$
  select case when p is null then null else
    regexp_replace(
      regexp_replace(
        regexp_replace(
          regexp_replace(p,
            -- email addresses
            '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '[removed]', 'g'),
          -- web addresses
          '(https?://|www\.)[^\s]+', '[removed]', 'gi'),
        -- @handles (after the email pass, so user@domain is already gone)
        '(^|[^A-Za-z0-9])@[A-Za-z0-9_.]{2,}', '\1[removed]', 'g'),
      -- phone-like numbers: 7+ digits, optionally with spaces, dots, dashes, brackets, a leading +
      '\+?\(?[0-9][0-9 ().-]{5,}[0-9]', '[removed]', 'g')
  end;
$$;

create or replace function public.redact_free_text_response()
returns trigger language plpgsql set search_path = public as $$
begin
  if tg_table_name = 'test_responses' then
    if jsonb_typeof(new.raw) = 'string' then
      new.raw := to_jsonb(redact_identifiers(new.raw #>> '{}'));
    end if;
  else
    if jsonb_typeof(new.raw_value) = 'string' then
      new.raw_value := to_jsonb(redact_identifiers(new.raw_value #>> '{}'));
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists responses_redact_identifiers on public.responses;
create trigger responses_redact_identifiers
  before insert or update on public.responses
  for each row execute function public.redact_free_text_response();

drop trigger if exists test_responses_redact_identifiers on public.test_responses;
create trigger test_responses_redact_identifiers
  before insert or update on public.test_responses
  for each row execute function public.redact_free_text_response();

create or replace function public.redact_session_place()
returns trigger language plpgsql set search_path = public as $$
begin
  new.city    := redact_identifiers(new.city);
  new.country := redact_identifiers(new.country);
  return new;
end;
$$;

drop trigger if exists sessions_redact_place on public.sessions;
create trigger sessions_redact_place
  before insert or update of city, country on public.sessions
  for each row execute function public.redact_session_place();

-- Rows written before this migration get the same treatment, once.
update public.responses set raw_value = raw_value where jsonb_typeof(raw_value) = 'string';
update public.test_responses set raw = raw where jsonb_typeof(raw) = 'string';
update public.sessions set city = city, country = country where city is not null or country is not null;


-- ----------------------------------------------------------------------------
-- 4. Retention is a decision, not a default
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('respondent_retention_months', 'null'::jsonb,
   'How long raw respondent rows are kept before purge_stale_respondent_data() may fold them into aggregates and delete them. NULL = not yet decided: the purge refuses to run. A research-ethics decision (it limits re-scoring and trend lines), not a technical one. Migration 0042.')
on conflict (key) do nothing;

-- The 0041 body stays exactly as it was, under a private name; the public
-- entry point in front of it enforces the policy.
alter function public.purge_stale_respondent_data(int) rename to _purge_stale_respondent_data_unchecked;
revoke all on function public._purge_stale_respondent_data_unchecked(int) from public, anon, authenticated;

create or replace function public.purge_stale_respondent_data(p_cutoff_months int default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_policy_raw jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_policy int;
  v_months int;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can purge respondent data';
  end if;
  if v_policy_raw is null or jsonb_typeof(v_policy_raw) <> 'number' then
    raise exception 'no retention period has been decided (platform_settings.respondent_retention_months is not set) — nothing was purged';
  end if;
  v_policy := (v_policy_raw #>> '{}')::int;
  v_months := coalesce(p_cutoff_months, v_policy);
  if v_months < v_policy then
    raise exception 'the retention policy keeps % months; refusing to purge rows younger than that', v_policy;
  end if;
  return _purge_stale_respondent_data_unchecked(v_months);
end;
$$;
grant execute on function public.purge_stale_respondent_data(int) to authenticated;


-- ----------------------------------------------------------------------------
-- 5. pilot_readiness — "may we go?", from the database's own state
-- ----------------------------------------------------------------------------
create or replace function public.pilot_readiness()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_checks jsonb := '[]'::jsonb;
  v_retention jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_unattested jsonb;
  v_versions jsonb;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can run the readiness check';
  end if;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_unattested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is null;

  select coalesce(jsonb_agg(v.version order by v.created_at desc), '[]'::jsonb) into v_versions
    from instrument_versions v where v.status = 'active';

  v_checks := v_checks
    || jsonb_build_object('check', 'Global view is not published yet',
         'ok', not setting_bool('publish_global_view', false),
         'detail', 'publish_global_view stays false until the live space has crossed the gate.')
    || jsonb_build_object('check', 'Every active live organisation has attested edge consent',
         'ok', jsonb_array_length(v_unattested) = 0,
         'detail', case when jsonb_array_length(v_unattested) = 0 then 'All attested.'
                        else 'Not collecting until attested: ' || (select string_agg(x, ', ') from jsonb_array_elements_text(v_unattested) x) end)
    || jsonb_build_object('check', 'A retention period has been decided',
         'ok', v_retention is not null and jsonb_typeof(v_retention) = 'number',
         'detail', 'platform_settings.respondent_retention_months — a research-ethics decision.')
    || jsonb_build_object('check', 'Exactly one instrument version is active',
         'ok', jsonb_array_length(v_versions) = 1,
         'detail', 'Active: ' || coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(v_versions) x), 'none') || '. Run npm run db:seed after an instrument change.')
    || jsonb_build_object('check', 'Critical-mass gates are set',
         'ok', setting_int('critical_mass_gate', 0) > 0 and setting_int('country_critical_mass_gate', 0) >= setting_int('critical_mass_gate', 0),
         'detail', format('org/region %s · country %s · smallest group %s',
                          setting_int('critical_mass_gate', 0), setting_int('country_critical_mass_gate', 0), setting_int('min_group_n', 0)));

  return jsonb_build_object(
    'ready', not exists (select 1 from jsonb_array_elements(v_checks) c where (c->>'ok')::boolean = false),
    'checks', v_checks,
    'data_spaces', data_space_report(),
    'not_checkable_here', jsonb_build_array(
      'Custom SMTP connected in Supabase Auth, with the email rate limit raised (docs/AUTH_EMAILS.md)',
      'Supabase plan includes restorable backups',
      'main is branch-protected (PR + CI required)',
      'Researcher sign-off on the instrument version being fielded',
      'Privacy notice and terms reviewed by counsel'),
    'checked_at', now()
  );
end;
$$;
grant execute on function public.pilot_readiness() to authenticated;


-- ----------------------------------------------------------------------------
-- 6. Rooms never name a small place
--
-- org_distribution_links() (0028) listed every distinct "City, Country" a
-- room's respondents gave, with no floor. Same function, same shape; the
-- places list now only carries places with at least min_group_n completed
-- respondents.
-- ----------------------------------------------------------------------------
create or replace function public.org_distribution_links(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_now timestamptz := now();
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or (
    not exists (select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active')
    and my_role() not in ('admin', 'collab')
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id,
      'name', l.name,
      'slug', l.slug,
      'audience', l.audience,
      'active_from', l.active_from,
      'active_to', l.active_to,
      'status', case
        when l.active_from is not null and l.active_from > v_now then 'scheduled'
        when l.active_to   is not null and l.active_to   < v_now then 'ended'
        else 'active'
      end,
      'n', coalesce(cnt.n, 0),
      -- Distinct "City, Country" (or just Country) strings this link's
      -- responses came from — an aggregate set, never a per-respondent row,
      -- never joined to an answer or a score. Capped at 8 so a room with many
      -- distinct places reads as a summary, not a directory; places_total
      -- carries the real count so the UI can say "+N more".
      'places', coalesce(places.list, '[]'::jsonb),
      'places_total', coalesce(places.total, 0)
    ) order by l.created_at desc)
    from distribution_links l
    left join (
      select s.distribution_link_id, count(*) n
      from sessions s
      where s.distribution_link_id is not null and s.completed
      group by s.distribution_link_id
    ) cnt on cnt.distribution_link_id = l.id
    left join lateral (
      select
        jsonb_agg(numbered.place order by numbered.place) filter (where numbered.rn <= 8) as list,
        max(numbered.rn) as total
      from (
        select distinct_places.place, row_number() over (order by distinct_places.place) as rn
        from (
          -- 0042: a place is named only once at least min_group_n completed
          -- respondents in this room gave it. Before this, a room of three from
          -- a small town printed the town's name — the city-level
          -- re-identification risk non-negotiable #1 calls out. Smaller places
          -- are still counted in the room's n, just never named.
          select trim(both ', ' from coalesce(s.city, '') ||
                      case when s.city is not null and s.country is not null then ', ' else '' end ||
                      coalesce(s.country, '')) as place
          from sessions s
          where s.distribution_link_id = l.id and s.completed and (s.city is not null or s.country is not null)
          group by 1
          having count(*) >= setting_int('min_group_n', 10)
        ) distinct_places
      ) numbered
    ) places on true
    where l.org_id = v_org.id
  ), '[]'::jsonb);
end;
$$;

-- ----------------------------------------------------------------------------
-- 7. resolve_distribution_link() also says whether the link is a test link
-- ----------------------------------------------------------------------------
create or replace function public.resolve_distribution_link(p_org_slug text, p_link_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org_id uuid; v_link record; v_now timestamptz := now();
begin
  select id into v_org_id from organisations where slug = p_org_slug;
  if v_org_id is null then raise exception 'organisation not found'; end if;

  select * into v_link from distribution_links where org_id = v_org_id and slug = p_link_slug;
  if not found then raise exception 'link not found'; end if;

  return jsonb_build_object(
    'name', v_link.name,
    'audience', v_link.audience,
    'active_from', v_link.active_from,
    'active_to', v_link.active_to,
    'is_open', (v_link.active_from is null or v_link.active_from <= v_now)
           and (v_link.active_to   is null or v_link.active_to   >= v_now),
    -- 0042: a test link works before the organisation has attested consent
    -- (its answers go to test_sessions), so the survey needs to know.
    'is_test', coalesce(v_link.is_test, false)
  );
end;
$$;


-- ─── 0043_org_team_tiers.sql ───────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — organisation team tiers (migration 0043)
--
-- Four tiers of access, from the Collab down to a young person:
--
--   Administrator      app_users.role = 'admin' (the Collab backbone). Unchanged.
--   Org Administrator  org_members.role = 'org_admin' — EXACTLY ONE active per
--                      organisation. The person who claims the organisation
--                      (sign-in link + website-domain check, or an invitation
--                      from the Collab). Manages the team, survey settings,
--                      consent and branding.
--   Coordinator        org_members.role = 'coordinator' — up to N per
--                      organisation (platform_settings.org_coordinator_limit,
--                      default 5; config, not code). Added BY EMAIL by the Org
--                      Administrator. Uses the dashboard exactly as it is:
--                      results, rooms, links, QR codes, exports, consulting.
--                      Cannot change settings, consent, branding or the team.
--   Respondent         no account at all. Anonymous, as ever.
--
-- What changes:
--   1. 'facilitator' (and the never-used legacy values) become 'coordinator'.
--   2. Organisations that had several org_admins keep the EARLIEST as Org
--      Administrator; the others become Coordinators. Nobody loses access.
--   3. A unique index holds "one active Org Administrator per organisation".
--   4. A trigger holds the coordinator limit for every new or re-activated
--      coordinator (sandbox organisations are exempt — the public demo org
--      is claimable by any gmail address on purpose).
--   5. join_org_by_domain(): a matching email domain claims an UNCLAIMED
--      organisation only. Once an organisation has its Org Administrator,
--      further people come in by invitation — that is the whole point.
--   6. Org-facing team functions: org_team(), org_add_coordinator(),
--      org_remove_member(), org_transfer_admin(); Collab-facing
--      admin_set_org_admin(). Every team change is written to
--      campaign_action_log.
--
-- Read access is untouched: every dashboard function already admits any
-- active member, and every write that should be the Org Administrator's
-- alone already checks role = 'org_admin' (0036 settings, 0037 logo, 0042
-- consent). So a Coordinator sees the dashboard as is, with no reporting
-- function rewritten. Everything here is about ADULT STAFF; nothing touches
-- respondents or their answers.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. Roles: org_admin | coordinator.
-- ----------------------------------------------------------------------------
alter table public.org_members drop constraint if exists org_members_role_check;
update public.org_members set role = 'coordinator' where role <> 'org_admin';

alter table public.org_invites drop constraint if exists org_invites_role_check;
update public.org_invites set role = 'coordinator' where role <> 'org_admin';


-- ----------------------------------------------------------------------------
-- 2. One Org Administrator per organisation — the earliest keeps it.
-- ----------------------------------------------------------------------------
with ranked as (
  select id, row_number() over (partition by org_id order by created_at, id) as rn
    from public.org_members
   where role = 'org_admin' and status = 'active'
)
update public.org_members m set role = 'coordinator'
  from ranked r where r.id = m.id and r.rn > 1;

-- Pending org_admin invitations for an organisation that already has its
-- administrator would collide on acceptance; they become coordinator invites.
update public.org_invites i set role = 'coordinator'
 where i.role = 'org_admin' and i.accepted_at is null
   and exists (select 1 from public.org_members m
                where m.org_id = i.org_id and m.role = 'org_admin' and m.status = 'active');
-- …and only the earliest pending org_admin invite per unclaimed organisation stays one.
with ranked as (
  select id, row_number() over (partition by org_id order by created_at, id) as rn
    from public.org_invites where role = 'org_admin' and accepted_at is null
)
update public.org_invites i set role = 'coordinator' from ranked r where r.id = i.id and r.rn > 1;

alter table public.org_members
  add constraint org_members_role_check check (role in ('org_admin', 'coordinator'));
alter table public.org_members alter column role set default 'coordinator';
alter table public.org_invites
  add constraint org_invites_role_check check (role in ('org_admin', 'coordinator'));
alter table public.org_invites alter column role set default 'coordinator';

create unique index if not exists org_members_one_admin
  on public.org_members (org_id) where role = 'org_admin' and status = 'active';

comment on column public.org_members.role is
  'org_admin = the one Org Administrator (unique per org); coordinator = shares dashboard access (limit: platform_settings.org_coordinator_limit). Collab administrators live on app_users.role.';


-- ----------------------------------------------------------------------------
-- 3. The coordinator limit is config.
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('org_coordinator_limit', '5'::jsonb,
   'How many Coordinators (besides its one Org Administrator) an organisation may have, counting pending invitations. Sandbox organisations are exempt.')
on conflict (key) do nothing;

create or replace function public._coordinator_count(p_org uuid, p_except_email text default null)
returns int language sql stable security definer set search_path = public as $$
  select (
    select count(*) from org_members m join app_users u on u.id = m.user_id
     where m.org_id = p_org and m.role = 'coordinator' and m.status = 'active'
       and (p_except_email is null or lower(u.email) <> lower(p_except_email))
  )::int + (
    select count(*) from org_invites i
     where i.org_id = p_org and i.role = 'coordinator' and i.accepted_at is null
       and (p_except_email is null or lower(i.email) <> lower(p_except_email))
       -- an invite for someone who is already a member is not a second seat
       and not exists (select 1 from org_members m join app_users u on u.id = m.user_id
                        where m.org_id = p_org and lower(u.email) = lower(i.email))
  )::int;
$$;
revoke all on function public._coordinator_count(uuid, text) from public, anon, authenticated;

create or replace function public.enforce_coordinator_limit()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_limit int := setting_int('org_coordinator_limit', 5); v_n int;
begin
  if new.role <> 'coordinator' or new.status <> 'active' then return new; end if;
  if tg_op = 'UPDATE' and old.role = 'coordinator' and old.status = 'active' then return new; end if;
  -- A handover swaps two people's roles; the count is unchanged by the end.
  if current_setting('jfindx.team_swap', true) = 'on' then return new; end if;
  if exists (select 1 from organisations o where o.id = new.org_id and o.is_demo) then return new; end if;
  select count(*) into v_n from org_members
   where org_id = new.org_id and role = 'coordinator' and status = 'active' and id <> new.id;
  if v_n >= v_limit then
    raise exception 'this organisation already has % coordinators — the most it can have. Remove one first.', v_limit;
  end if;
  return new;
end;
$$;

drop trigger if exists org_members_coordinator_limit on public.org_members;
create trigger org_members_coordinator_limit
  before insert or update of role, status on public.org_members
  for each row execute function public.enforce_coordinator_limit();


-- ----------------------------------------------------------------------------
-- 4. Invitations, now tier-aware. Same signature as 0034, so admin_create_org
-- and admin_add_member keep working unchanged.
-- ----------------------------------------------------------------------------
create or replace function public._invite_member(p_org_id uuid, p_email text, p_role text, p_by uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_email text := lower(btrim(p_email));
  v_uid uuid;
  v_role text := case when p_role = 'facilitator' then 'coordinator' else p_role end;
  v_demo boolean;
  v_current_role text;
begin
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'that is not an email address'; end if;
  if v_role not in ('org_admin', 'coordinator') then raise exception 'role must be org_admin or coordinator'; end if;
  select is_demo into v_demo from organisations where id = p_org_id;

  select m.role into v_current_role
    from org_members m join app_users u on u.id = m.user_id
   where m.org_id = p_org_id and lower(u.email) = v_email and m.status = 'active';

  if v_role = 'org_admin' then
    if v_current_role = 'org_admin' then
      return jsonb_build_object('email', v_email, 'attached', true, 'role', 'org_admin');
    end if;
    if exists (select 1 from org_members where org_id = p_org_id and role = 'org_admin' and status = 'active')
       or exists (select 1 from org_invites where org_id = p_org_id and role = 'org_admin'
                   and accepted_at is null and email <> v_email) then
      raise exception 'this organisation already has its Org Administrator — hand the role over instead (admin_set_org_admin / org_transfer_admin)';
    end if;
  else
    if v_current_role = 'org_admin' then
      raise exception '% is this organisation''s Org Administrator — hand the role over before making them a coordinator', v_email;
    end if;
    if v_current_role = 'coordinator' then
      return jsonb_build_object('email', v_email, 'attached', true, 'role', 'coordinator');
    end if;
    if not v_demo and _coordinator_count(p_org_id, v_email) >= setting_int('org_coordinator_limit', 5) then
      raise exception 'this organisation already has % coordinators — the most it can have. Remove one first.',
        setting_int('org_coordinator_limit', 5);
    end if;
  end if;

  insert into org_invites (org_id, email, role, invited_by)
  values (p_org_id, v_email, v_role, p_by)
  on conflict (org_id, email) do update
    set role = excluded.role, invited_by = excluded.invited_by, accepted_at = null, created_at = now();

  select id into v_uid from auth.users where lower(email) = v_email;
  if v_uid is not null then
    insert into app_users (id, email) values (v_uid, v_email) on conflict (id) do nothing;
    insert into org_members (org_id, user_id, role) values (p_org_id, v_uid, v_role)
    on conflict (org_id, user_id) do update set role = excluded.role, status = 'active';
    update org_invites set accepted_at = coalesce(accepted_at, now()) where org_id = p_org_id and email = v_email;
    return jsonb_build_object('email', v_email, 'attached', true, 'role', v_role);
  end if;
  return jsonb_build_object('email', v_email, 'attached', false, 'role', v_role);
end;
$$;
revoke all on function public._invite_member(uuid, text, text, uuid) from public, anon, authenticated;


-- claim_my_invites(): one invitation that can no longer be honoured (the
-- organisation found its administrator another way, or is full) never
-- blocks the others — it simply stays pending for the Org Administrator.
create or replace function public.claim_my_invites()
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_email text; v_n int := 0; v_role text; r record;
begin
  if v_uid is null then return jsonb_build_object('attached', 0); end if;
  select lower(email) into v_email from auth.users where id = v_uid;
  if v_email is null then return jsonb_build_object('attached', 0); end if;

  insert into app_users (id, email) values (v_uid, v_email) on conflict (id) do nothing;

  for r in select i.id, i.org_id, i.role from org_invites i where i.email = v_email and i.accepted_at is null loop
    v_role := r.role;
    if v_role = 'org_admin' and exists (
      select 1 from org_members where org_id = r.org_id and role = 'org_admin' and status = 'active' and user_id <> v_uid
    ) then
      v_role := 'coordinator';
    end if;
    begin
      insert into org_members (org_id, user_id, role) values (r.org_id, v_uid, v_role)
      on conflict (org_id, user_id) do update
        set status = 'active',
            role = case when org_members.role = 'org_admin' then 'org_admin' else excluded.role end;
      update org_invites set accepted_at = now() where id = r.id;
      v_n := v_n + 1;
    exception when others then
      null; -- left pending; the Org Administrator sees it on their Team view
    end;
  end loop;

  return jsonb_build_object('attached', v_n);
end;
$$;
grant execute on function public.claim_my_invites() to authenticated;


-- ----------------------------------------------------------------------------
-- 5. join_org_by_domain(): claims an UNCLAIMED organisation only.
-- Same signature and success shape as 0002, so the dashboard keeps working.
-- ----------------------------------------------------------------------------
create or replace function public.join_org_by_domain(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_email_domain text;
  v_org public.organisations%rowtype;
  v_mine text;
begin
  if v_uid is null then raise exception 'authentication required'; end if;
  select email into v_email from auth.users where id = v_uid;
  if v_email is null then raise exception 'no email on account'; end if;
  v_email_domain := lower(split_part(v_email, '@', 2));

  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  insert into app_users (id, email) values (v_uid, v_email)
    on conflict (id) do update set email = excluded.email;

  -- An invitation always wins: accept it first.
  perform claim_my_invites();
  select role into v_mine from org_members where org_id = v_org.id and user_id = v_uid and status = 'active';
  if v_mine is not null then
    return jsonb_build_object('ok', true, 'org_id', v_org.id, 'role', v_mine);
  end if;

  if v_org.website_domain is null then raise exception 'organisation has no website domain set'; end if;
  if lower(v_org.website_domain) <> v_email_domain
     and v_email_domain not like ('%.' || lower(v_org.website_domain)) then
    return jsonb_build_object(
      'ok', false, 'reason', 'email_domain_mismatch',
      'email_domain', v_email_domain, 'expected', lower(v_org.website_domain));
  end if;

  if exists (select 1 from org_members where org_id = v_org.id and role = 'org_admin' and status = 'active')
     or exists (select 1 from org_invites where org_id = v_org.id and role = 'org_admin' and accepted_at is null) then
    -- The sandbox stays open to anyone at its domain, as a coordinator.
    if v_org.is_demo then
      insert into org_members (org_id, user_id, role) values (v_org.id, v_uid, 'coordinator')
      on conflict (org_id, user_id) do update set status = 'active';
      return jsonb_build_object('ok', true, 'org_id', v_org.id, 'role', 'coordinator');
    end if;
    return jsonb_build_object('ok', false, 'reason', 'already_claimed');
  end if;

  insert into org_members (org_id, user_id, role) values (v_org.id, v_uid, 'org_admin')
  on conflict (org_id, user_id) do update set role = 'org_admin', status = 'active';
  update organisations set verified = true where id = v_org.id;

  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (v_uid, v_org.id, 'own_organisation', 'team_claim_org_admin', jsonb_build_object('email', lower(v_email)));

  return jsonb_build_object('ok', true, 'org_id', v_org.id, 'role', 'org_admin');
end;
$$;
grant execute on function public.join_org_by_domain(text) to authenticated;


-- ----------------------------------------------------------------------------
-- 6. The organisation's own team.
-- ----------------------------------------------------------------------------
create or replace function public._team_org(p_org_slug text, p_need_admin boolean)
returns uuid language plpgsql stable security definer set search_path = public as $$
declare v_org uuid;
begin
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null then raise exception 'sign in first'; end if;
  if my_role() = 'admin' then return v_org; end if;
  if p_need_admin then
    if not exists (select 1 from org_members where org_id = v_org and user_id = auth.uid()
                    and status = 'active' and role = 'org_admin') then
      raise exception 'only the Org Administrator can change who has access';
    end if;
  elsif not exists (select 1 from org_members where org_id = v_org and user_id = auth.uid() and status = 'active') then
    raise exception 'not authorised for this organisation';
  end if;
  return v_org;
end;
$$;
revoke all on function public._team_org(text, boolean) from public, anon, authenticated;

create or replace function public._team_log(p_org uuid, p_action text, p_detail jsonb)
returns void language sql security definer set search_path = public as $$
  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), p_org,
          case when exists (select 1 from org_members where org_id = p_org and user_id = auth.uid() and status = 'active')
               then 'own_organisation' else 'administrator' end,
          p_action, p_detail);
$$;
revoke all on function public._team_log(uuid, text, jsonb) from public, anon, authenticated;


-- Who has access. Any member sees their colleagues (adult staff only).
create or replace function public.org_team(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _team_org(p_org_slug, false); v_demo boolean;
begin
  select is_demo into v_demo from organisations where id = v_org;
  return jsonb_build_object(
    'my_role', coalesce((select role from org_members where org_id = v_org and user_id = auth.uid() and status = 'active'),
                        case when my_role() = 'admin' then 'administrator' end),
    'can_manage', my_role() = 'admin' or exists (
      select 1 from org_members where org_id = v_org and user_id = auth.uid() and status = 'active' and role = 'org_admin'),
    'coordinator_limit', case when v_demo then null else setting_int('org_coordinator_limit', 5) end,
    'coordinators_used', _coordinator_count(v_org),
    'members', coalesce((
      select jsonb_agg(jsonb_build_object('email', u.email, 'role', m.role, 'since', m.created_at,
                                          'is_me', m.user_id = auth.uid())
                       order by (m.role = 'org_admin') desc, m.created_at)
        from org_members m join app_users u on u.id = m.user_id
       where m.org_id = v_org and m.status = 'active'), '[]'::jsonb),
    'invites', coalesce((
      select jsonb_agg(jsonb_build_object('email', i.email, 'role', i.role, 'created_at', i.created_at) order by i.created_at)
        from org_invites i
       where i.org_id = v_org and i.accepted_at is null
         and not exists (select 1 from org_members m join app_users u on u.id = m.user_id
                          where m.org_id = v_org and m.status = 'active' and lower(u.email) = lower(i.email))), '[]'::jsonb)
  );
end;
$$;
grant execute on function public.org_team(text) to authenticated;


create or replace function public.org_add_coordinator(p_org_slug text, p_email text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _team_org(p_org_slug, true); v_res jsonb;
begin
  v_res := _invite_member(v_org, p_email, 'coordinator', auth.uid());
  perform _team_log(v_org, 'team_add_coordinator', jsonb_build_object('email', v_res->>'email'));
  return v_res;
end;
$$;
grant execute on function public.org_add_coordinator(text, text) to authenticated;


-- The Org Administrator removes a coordinator or a pending invitation; a
-- coordinator may remove themselves (leave). Nobody removes the Org
-- Administrator — the role is handed over, never left empty by accident.
create or replace function public.org_remove_member(p_org_slug text, p_email text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_email text := lower(btrim(p_email));
  v_self boolean := v_email = (select lower(email) from auth.users where id = auth.uid());
  v_org uuid := _team_org(p_org_slug, not v_self);
  v_m int; v_i int;
begin
  if exists (select 1 from org_members m join app_users u on u.id = m.user_id
              where m.org_id = v_org and lower(u.email) = v_email and m.role = 'org_admin' and m.status = 'active') then
    raise exception 'the Org Administrator can''t be removed — hand the role over to a coordinator first';
  end if;
  delete from org_members m using app_users u
   where m.org_id = v_org and m.user_id = u.id and lower(u.email) = v_email;
  get diagnostics v_m = row_count;
  delete from org_invites where org_id = v_org and email = v_email;
  get diagnostics v_i = row_count;
  if v_m + v_i = 0 then raise exception '% doesn''t have access to this organisation', v_email; end if;
  perform _team_log(v_org, case when v_self then 'team_leave' else 'team_remove' end, jsonb_build_object('email', v_email));
  return jsonb_build_object('removed', v_email);
end;
$$;
grant execute on function public.org_remove_member(text, text) to authenticated;


-- Hand the Org Administrator role to someone else. Shared by the org-facing
-- and Collab-facing entry points. The outgoing administrator becomes a
-- coordinator (or, for a Collab reassignment where that would exceed the
-- limit, is told to make room first).
create or replace function public._set_org_admin(p_org uuid, p_email text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_email text := lower(btrim(p_email)); v_uid uuid; v_old uuid;
begin
  select id into v_uid from auth.users where lower(email) = v_email;
  select user_id into v_old from org_members where org_id = p_org and role = 'org_admin' and status = 'active';
  if v_old is not null and v_old = v_uid then
    return jsonb_build_object('org_admin', v_email, 'pending', false);
  end if;

  -- Handing over to an existing coordinator swaps two roles: the number of
  -- coordinators is the same at the end, so the limit is not re-checked mid-swap.
  if v_uid is not null and exists (select 1 from org_members where org_id = p_org and user_id = v_uid
                                     and role = 'coordinator' and status = 'active') then
    perform set_config('jfindx.team_swap', 'on', true);
  end if;

  -- Free the seat first (the unique index holds one active org_admin).
  if v_old is not null then
    update org_members set role = 'coordinator' where org_id = p_org and user_id = v_old;
  end if;
  update org_invites set role = 'coordinator' where org_id = p_org and role = 'org_admin' and accepted_at is null;

  if v_uid is not null then
    insert into app_users (id, email) values (v_uid, v_email) on conflict (id) do nothing;
    insert into org_members (org_id, user_id, role) values (p_org, v_uid, 'org_admin')
    on conflict (org_id, user_id) do update set role = 'org_admin', status = 'active';
    insert into org_invites (org_id, email, role, invited_by, accepted_at)
    values (p_org, v_email, 'org_admin', auth.uid(), now())
    on conflict (org_id, email) do update set role = 'org_admin', accepted_at = coalesce(org_invites.accepted_at, now());
    perform set_config('jfindx.team_swap', 'off', true);
    return jsonb_build_object('org_admin', v_email, 'pending', false);
  end if;

  insert into org_invites (org_id, email, role, invited_by)
  values (p_org, v_email, 'org_admin', auth.uid())
  on conflict (org_id, email) do update set role = 'org_admin', accepted_at = null, invited_by = excluded.invited_by;
  return jsonb_build_object('org_admin', v_email, 'pending', true);
end;
$$;
revoke all on function public._set_org_admin(uuid, text) from public, anon, authenticated;


-- From inside the organisation: only to an existing coordinator, so a
-- handover can never hand the organisation to a stranger by a typo.
create or replace function public.org_transfer_admin(p_org_slug text, p_email text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _team_org(p_org_slug, true); v_email text := lower(btrim(p_email)); v_res jsonb;
begin
  if not exists (select 1 from org_members m join app_users u on u.id = m.user_id
                  where m.org_id = v_org and lower(u.email) = v_email and m.role = 'coordinator' and m.status = 'active') then
    raise exception 'hand the role to someone already on your team as a coordinator — add them first, and they must have signed in once';
  end if;
  v_res := _set_org_admin(v_org, v_email);
  perform _team_log(v_org, 'team_transfer_admin', jsonb_build_object('to', v_email));
  return v_res;
end;
$$;
grant execute on function public.org_transfer_admin(text, text) to authenticated;


-- From the Collab: reassign to anyone (they may not have signed in yet).
create or replace function public.admin_set_org_admin(p_short_name text, p_email text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_res jsonb;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can reassign an organisation''s Org Administrator'; end if;
  if lower(btrim(p_email)) !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'that is not an email address'; end if;
  select id into v_org from organisations where short_name = lower(btrim(p_short_name));
  if v_org is null then raise exception 'no organisation with short name %', p_short_name; end if;
  v_res := _set_org_admin(v_org, p_email);
  perform _team_log(v_org, 'team_set_org_admin', jsonb_build_object('to', lower(btrim(p_email))));
  return v_res;
end;
$$;
grant execute on function public.admin_set_org_admin(text, text) to authenticated;


-- my_context() gains each organisation's tier, so the console can label it.
create or replace function public.my_context()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then return jsonb_build_object('signed_in', false); end if;

  return jsonb_build_object(
    'signed_in', true,
    'email',     (select email from app_users where id = v_uid),
    'role',      my_role(),
    'orgs',      coalesce((
      select jsonb_agg(jsonb_build_object(
               'slug', o.slug, 'short_name', o.short_name, 'name', o.name, 'is_demo', o.is_demo,
               'org_role', m.role)
             order by o.name)
        from org_members m join organisations o on o.id = m.org_id
       where m.user_id = v_uid and m.status = 'active'), '[]'::jsonb),
    'networks',  coalesce((
      select jsonb_agg(jsonb_build_object(
               'short_name', n.short_name, 'name', n.name, 'kind', n.kind)
             order by n.name)
        from network_members_users u join networks n on n.id = u.network_id
       where u.user_id = v_uid and u.status = 'active'), '[]'::jsonb)
  );
end;
$$;
grant execute on function public.my_context() to anon, authenticated;


-- ─── 0044_one_link_and_survey_versions.sql ─────────────────────────────

-- ============================================================================
-- The Jesus Index — one survey link, and survey versions (migration 0044)
--
-- A. ONE LINK PER ORGANISATION.
--    The "community" vs "public" split (0010, 0014, 0028, 0036) is retired:
--    with the way the survey is built it does not make sense to field two.
--      - New sessions all write to the organisation's 'default' campaign.
--      - The 'open' twin campaigns are no longer created (triggers dropped).
--        Existing ones are LEFT ACTIVE on purpose: a phone that cached the old
--        public link may still be holding queued answers, and they must land.
--        Their sessions stay what they were — nothing historical is rewritten.
--      - Distribution links no longer carry an audience (all 'community').
--      - org_links() returns the one link. /<org>/open redirects in the app.
--
-- B. SURVEY VERSIONS ("item sets").
--    An organisation can field the full survey or the J12 only — the J12
--    internal and external questions, with the screener that routes to them
--    and the demographics, but no Drivers, Journey or extras. (This replaces
--    the 'core' set that 0040 retired; that one dropped the screener, so its
--    respondents were asked four questions.)
--      - WHICH sets exist, and what each contains, is INSTRUMENT CONFIG
--        (definition->'item_sets'), never code. 'full' always exists.
--      - campaigns.item_set is the organisation's default; a distribution
--        link can override it (distribution_links.item_set, null = inherit).
--      - Every session records the version it was shown (sessions.item_set),
--        as the phone reports it — so a cached survey is never mislabelled.
--      - Scored items are asked identically in every set, so a J12-only
--        respondent counts in the same Index, cell for cell. Insight answers
--        are simply absent for them; every insight figure already reports
--        its own n.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- B1. Is this a set the instrument version defines?
-- ----------------------------------------------------------------------------
create or replace function public.item_set_valid(p_instrument_version_id uuid, p_item_set text)
returns boolean language sql stable security definer set search_path = public as $$
  select p_item_set = 'full'
      or exists (select 1 from instrument_versions v
                  where v.id = p_instrument_version_id
                    and coalesce(v.definition->'item_sets', '{}'::jsonb) ? p_item_set);
$$;
grant execute on function public.item_set_valid(uuid, text) to anon, authenticated;

-- 0040's "always full" lock becomes "always a set the instrument defines".
-- Old callers still passing 'core' (campaign_upsert's and the wave RPCs'
-- historical default) get 'full', exactly as they did under 0040.
alter table public.campaigns drop constraint if exists campaigns_item_set_check;
alter table public.waves     drop constraint if exists waves_item_set_check;
drop trigger if exists trg_campaigns_full_item_set on public.campaigns;
drop trigger if exists trg_waves_full_item_set on public.waves;
drop function if exists public.force_full_item_set();

create or replace function public.validate_item_set()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.item_set is null or new.item_set = 'core' then new.item_set := 'full'; end if;
  if not item_set_valid(new.instrument_version_id, new.item_set) then
    raise exception 'instrument version has no survey version called "%"', new.item_set;
  end if;
  return new;
end;
$$;

create trigger trg_campaigns_item_set
  before insert or update of item_set, instrument_version_id on public.campaigns
  for each row execute function public.validate_item_set();
create trigger trg_waves_item_set
  before insert or update of item_set, instrument_version_id on public.waves
  for each row execute function public.validate_item_set();

comment on column public.campaigns.item_set is
  'Which survey version this campaign fields by default — a key of the instrument''s item_sets, or ''full''. A distribution link may override it.';


-- B2. A link may field its own version.
alter table public.distribution_links add column if not exists item_set text;
comment on column public.distribution_links.item_set is
  'Survey version this link fields (an instrument item_sets key). Null = the organisation''s default campaign setting.';

create or replace function public.validate_link_item_set()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_iv uuid;
begin
  if new.item_set is null then return new; end if;
  if new.item_set = 'core' then new.item_set := 'full'; end if;
  select instrument_version_id into v_iv from campaigns
   where org_id = new.org_id and slug = 'default' order by created_at limit 1;
  if v_iv is not null and not item_set_valid(v_iv, new.item_set) then
    raise exception 'there is no survey version called "%"', new.item_set;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_links_item_set on public.distribution_links;
create trigger trg_links_item_set
  before insert or update of item_set on public.distribution_links
  for each row execute function public.validate_link_item_set();


-- B3. Every session records the version it was shown.
alter table public.sessions add column if not exists item_set text not null default 'full';
comment on column public.sessions.item_set is
  'The survey version this respondent was shown (0044). Bound like the instrument version: never changed after the fact.';


-- ----------------------------------------------------------------------------
-- B4. start_session(): + p_item_set. Body otherwise exactly 0038's.
-- Dropped first so there is never a second overload (the 0027 lesson).
-- ----------------------------------------------------------------------------
drop function if exists public.start_session(uuid, text, text, text, jsonb, text);

create function public.start_session(
  p_campaign_id uuid,
  p_age_band text default null,
  p_country text default null,
  p_locale text default 'en',
  p_consent jsonb default '{}'::jsonb,
  p_distribution_link_slug text default null,
  p_item_set text default null
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  new_id uuid;
  v_org_status text;
  v_org_id uuid;
  v_link_id uuid;
  v_now timestamptz := now();
  v_iv uuid;
  v_set text;
begin
  -- The version the phone says it is asking, if the instrument defines it;
  -- otherwise the link's, then the campaign's. Never an unknown name.
  select c.instrument_version_id, c.item_set into v_iv, v_set from campaigns c where c.id = p_campaign_id;
  if p_item_set is not null and p_item_set <> 'core' and item_set_valid(v_iv, p_item_set) then
    v_set := p_item_set;
  elsif p_distribution_link_slug is not null then
    v_set := coalesce((select dl.item_set from distribution_links dl join campaigns c on c.org_id = dl.org_id
                        where c.id = p_campaign_id and dl.slug = p_distribution_link_slug), v_set);
  end if;
  v_set := coalesce(v_set, 'full');

  -- Test links (migration 0038): a session started through a TEST link is
  -- written to test_sessions, never to sessions, so no score, count, map or
  -- Collab figure can ever see it. It still honours the link's open window.
  if p_distribution_link_slug is not null then
    declare v_tl public.distribution_links%rowtype; v_tid uuid;
    begin
      select dl.* into v_tl
        from public.distribution_links dl
        join public.campaigns c on c.org_id = dl.org_id
       where c.id = p_campaign_id and dl.slug = p_distribution_link_slug and dl.is_test;
      if found then
        if (v_tl.active_from is not null and now() < v_tl.active_from)
           or (v_tl.active_to is not null and now() > v_tl.active_to) then
          raise exception 'link is not open right now';
        end if;
        perform public.purge_expired_test_data();
        insert into public.test_sessions (link_id, org_id, locale, context)
        values (v_tl.id, v_tl.org_id, coalesce(p_locale, 'en'),
                jsonb_strip_nulls(jsonb_build_object('age_band', p_age_band, 'country', p_country, 'item_set', v_set)))
        returning id into v_tid;
        return v_tid;
      end if;
    end;
  end if;
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;

  select o.status, o.id into v_org_status, v_org_id
  from campaigns c join organisations o on o.id = c.org_id
  where c.id = p_campaign_id;

  if v_org_status = 'paused' then
    raise exception 'organisation access is paused';
  elsif v_org_status = 'closed' then
    raise exception 'organisation access is closed';
  end if;

  if p_distribution_link_slug is not null then
    select l.id into v_link_id
    from distribution_links l
    where l.org_id = v_org_id and l.slug = p_distribution_link_slug;

    if v_link_id is null then
      raise exception 'link not found';
    end if;

    if not exists (
      select 1 from distribution_links l
      where l.id = v_link_id
        and (l.active_from is null or l.active_from <= v_now)
        and (l.active_to   is null or l.active_to   >= v_now)
    ) then
      raise exception 'link is not open right now';
    end if;
  end if;

  insert into sessions (campaign_id, age_band, country, locale, consent, distribution_link_id, item_set)
  values (p_campaign_id, p_age_band, p_country,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb), v_link_id, v_set)
  returning id into new_id;
  return new_id;
end;
$$;
grant execute on function public.start_session(uuid, text, text, text, jsonb, text, text) to anon, authenticated;

do $$
declare v_count int;
begin
  select count(*) into v_count from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'start_session';
  if v_count <> 1 then
    raise exception 'expected exactly 1 start_session() after this migration, found %', v_count;
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- A1. No more 'open' twins.
-- ----------------------------------------------------------------------------
drop trigger if exists campaigns_open_twin on public.campaigns;
drop function if exists public.ensure_open_twin();
drop trigger if exists distribution_links_ensure_campaign on public.distribution_links;
drop function if exists public.ensure_campaign_for_link();

comment on column public.campaigns.audience is
  'Historical (0010–0043). Since 0044 there is one survey link per organisation and every new session writes to the ''default'' campaign. Existing ''open'' campaigns stay active only so answers queued on phones still land.';

-- A2. Links no longer carry an audience.
update public.distribution_links set audience = 'community' where audience is distinct from 'community';
alter table public.distribution_links drop constraint if exists distribution_links_audience_check;
alter table public.distribution_links
  add constraint distribution_links_audience_check check (audience = 'community');
comment on column public.distribution_links.audience is
  'Always ''community'' since 0044 (one survey link). Kept so old clients that still send it don''t fail.';

-- A3. The one link.
create or replace function public.org_links(p_short_name text)
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'community', jsonb_build_object(
      'url',   'https://jfindx.org/' || o.short_name,
      'label', 'Your survey link',
      'note',  'One link for everyone you invite — camps, services, groups, social media.'
    )
  )
  from public.organisations o
  where o.short_name = lower(btrim(p_short_name))
  limit 1;
$$;
grant execute on function public.org_links(text) to anon, authenticated;


-- ----------------------------------------------------------------------------
-- A4 + B5. upsert_distribution_link(): audience ignored, + p_item_set.
-- ----------------------------------------------------------------------------
drop function if exists public.upsert_distribution_link(text, text, text, uuid, text, timestamptz, timestamptz);

create function public.upsert_distribution_link(
  p_org_slug text,
  p_name text,
  p_slug text,
  p_id uuid default null,
  p_audience text default null,          -- ignored since 0044; accepted so old clients don't fail
  p_active_from timestamptz default null,
  p_active_to timestamptz default null,
  p_item_set text default null           -- null = the organisation's own setting
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_id uuid;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  if p_name is null or length(trim(p_name)) = 0 then raise exception 'name is required'; end if;
  if p_slug is null or p_slug !~ '^[a-z0-9][a-z0-9-]{0,63}$' then raise exception 'slug must be lowercase letters, numbers and hyphens'; end if;

  if p_id is not null then
    update distribution_links
       set name = trim(p_name), slug = p_slug,
           active_from = p_active_from, active_to = p_active_to,
           item_set = nullif(p_item_set, '')
     where id = p_id and org_id = v_org.id
    returning id into v_id;
    if v_id is null then raise exception 'link not found'; end if;
  else
    insert into distribution_links (org_id, name, slug, audience, active_from, active_to, created_by, item_set)
    values (v_org.id, trim(p_name), p_slug, 'community', p_active_from, p_active_to, v_uid, nullif(p_item_set, ''))
    returning id into v_id;
  end if;

  return jsonb_build_object('id', v_id);
exception
  when unique_violation then
    raise exception 'a link with that URL already exists for this organisation';
end;
$$;
grant execute on function public.upsert_distribution_link(text, text, text, uuid, text, timestamptz, timestamptz, text) to authenticated;


-- resolve_distribution_link(): + item_set (0042 body otherwise).
create or replace function public.resolve_distribution_link(p_org_slug text, p_link_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org_id uuid; v_link record; v_now timestamptz := now();
begin
  select id into v_org_id from organisations where slug = p_org_slug;
  if v_org_id is null then raise exception 'organisation not found'; end if;

  select * into v_link from distribution_links where org_id = v_org_id and slug = p_link_slug;
  if not found then raise exception 'link not found'; end if;

  return jsonb_build_object(
    'name', v_link.name,
    'audience', 'community',
    'item_set', v_link.item_set,
    'active_from', v_link.active_from,
    'active_to', v_link.active_to,
    'is_open', (v_link.active_from is null or v_link.active_from <= v_now)
           and (v_link.active_to   is null or v_link.active_to   >= v_now),
    'is_test', coalesce(v_link.is_test, false)
  );
end;
$$;
grant execute on function public.resolve_distribution_link(text, text) to anon, authenticated;


-- org_distribution_links(): + item_set (0042 body otherwise, incl. its place floor).
create or replace function public.org_distribution_links(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_now timestamptz := now();
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or (
    not exists (select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active')
    and my_role() not in ('admin', 'collab')
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id,
      'name', l.name,
      'slug', l.slug,
      'audience', 'community',
      'item_set', l.item_set,
      'active_from', l.active_from,
      'active_to', l.active_to,
      'status', case
        when l.active_from is not null and l.active_from > v_now then 'scheduled'
        when l.active_to   is not null and l.active_to   < v_now then 'ended'
        else 'active'
      end,
      'n', coalesce(cnt.n, 0),
      'places', coalesce(places.list, '[]'::jsonb),
      'places_total', coalesce(places.total, 0)
    ) order by l.created_at desc)
    from distribution_links l
    left join (
      select s.distribution_link_id, count(*) n
      from sessions s
      where s.distribution_link_id is not null and s.completed
      group by s.distribution_link_id
    ) cnt on cnt.distribution_link_id = l.id
    left join lateral (
      select
        jsonb_agg(numbered.place order by numbered.place) filter (where numbered.rn <= 8) as list,
        max(numbered.rn) as total
      from (
        select distinct_places.place, row_number() over (order by distinct_places.place) as rn
        from (
          select trim(both ', ' from coalesce(s.city, '') ||
                      case when s.city is not null and s.country is not null then ', ' else '' end ||
                      coalesce(s.country, '')) as place
          from sessions s
          where s.distribution_link_id = l.id and s.completed and (s.city is not null or s.country is not null)
          group by 1
          having count(*) >= setting_int('min_group_n', 10)
        ) distinct_places
      ) numbered
    ) places on true
    where l.org_id = v_org.id
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.org_distribution_links(text) to authenticated;


-- ----------------------------------------------------------------------------
-- campaign_upsert(): audience ignored (one link), item_set validated by the
-- trigger above. Same signature as 0014, so the console keeps working.
-- ----------------------------------------------------------------------------
create or replace function public.campaign_upsert(
  p_org_short_name  text,
  p_audience        text default 'community',
  p_item_set        text default 'full',
  p_locale          text default 'en',
  p_wave_short_name text default null,
  p_source_label    text default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org    public.organisations%rowtype;
  v_wave   public.waves%rowtype;
  v_auth   text;
  v_iv     uuid;
  v_camp   uuid;
begin
  select * into v_org from organisations o where o.short_name = lower(btrim(p_org_short_name));
  if not found then raise exception 'organisation not found'; end if;

  v_auth := field_authority(v_org.id);
  if v_auth is null then
    raise exception 'not authorised to field for "%"', v_org.short_name;
  end if;

  if p_wave_short_name is not null then
    select * into v_wave from waves w where w.short_name = lower(btrim(p_wave_short_name));
    if not found then raise exception 'wave not found'; end if;
    if v_wave.is_demo <> v_org.is_demo then
      raise exception 'a % wave cannot be adopted by a % organisation',
        case when v_wave.is_demo then 'sandbox' else 'live' end,
        case when v_org.is_demo  then 'sandbox' else 'live' end;
    end if;
    v_iv       := v_wave.instrument_version_id;
    p_item_set := v_wave.item_set;
  else
    select id into v_iv from instrument_versions where status = 'active' order by created_at desc limit 1;
    if v_iv is null then raise exception 'no active instrument version — run npm run db:seed first'; end if;
  end if;

  insert into campaigns as c
    (org_id, slug, instrument_version_id, locale, active, source_label, item_set, audience)
  values
    (v_org.id, 'default', v_iv, p_locale, true, p_source_label, coalesce(p_item_set, 'full'), 'community')
  on conflict (org_id, slug) do update
     set instrument_version_id = excluded.instrument_version_id,
         locale                = excluded.locale,
         item_set              = excluded.item_set,
         active                = true
  returning c.id into v_camp;

  if v_wave.id is not null then
    insert into wave_adoptions (wave_id, org_id, campaign_id, adopted_by)
    values (v_wave.id, v_org.id, v_camp, auth.uid())
    on conflict (wave_id, org_id) do update set campaign_id = excluded.campaign_id;
  end if;

  if v_auth <> 'own_organisation' then
    insert into campaign_action_log (actor, org_id, authority, action, detail)
    values (auth.uid(), v_org.id, v_auth, 'campaign_upsert',
            jsonb_build_object('item_set', p_item_set, 'wave', v_wave.short_name));
  end if;

  return jsonb_build_object(
    'campaign_id', v_camp,
    'authority',   v_auth,
    'item_set',    (select item_set from campaigns where id = v_camp),
    'links',       org_links(v_org.short_name)
  );
end;
$$;
grant execute on function public.campaign_upsert(text, text, text, text, text, text) to authenticated;


-- ----------------------------------------------------------------------------
-- org_set_duration(): the organisation's default survey version.
-- ----------------------------------------------------------------------------
create or replace function public.org_set_duration(p_org_slug text, p_item_set text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_admin(p_org_slug);
begin
  -- validate_item_set() refuses a name the instrument doesn't define.
  update campaigns set item_set = p_item_set where org_id = v_org and slug = 'default';
  return jsonb_build_object('item_set', (select item_set from campaigns where org_id = v_org and slug = 'default' limit 1));
end;
$$;
grant execute on function public.org_set_duration(text, text) to authenticated;


-- ─── 0045_instrument_lock.sql ──────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — locking an instrument version (migration 0045)
--
-- v5 is confirmed as the fielded instrument and LOCKED (instrument.v5.json
-- "lock", 2026-10-01). Until now nothing stopped a version being edited
-- after answers were captured under it: the seed scripts deleted and
-- re-inserted every item on each run. A lock makes "a change is a new
-- version" a rule the database holds, not a habit.
--
-- Frozen once locked (same projection as src/lib/instrumentLock.ts):
--   every item (keys, order, sections, tags, branch rules, scales, options,
--   ENGLISH wording), the scoring version, field_draft_items, and which items
--   each survey version (item_sets) contains.
-- Still editable: translations, notes, survey-version labels, welcome minutes.
--
--   1. instrument_versions.locked_at / lock_note.
--   2. instrument_lock_projection(definition) — the frozen part.
--   3. Triggers: a locked version's definition can only change outside the
--      projection; its items rows can't be added, removed or re-scored; a
--      lock can't be lifted or the version deleted.
--   4. lock_instrument_version(version, note) — service tooling or an
--      administrator; idempotent.
--   5. instrument_status() — public: which version is live and whether it
--      is locked, so anyone can confirm it.
-- ============================================================================

alter table public.instrument_versions
  add column if not exists locked_at timestamptz,
  add column if not exists lock_note text;

comment on column public.instrument_versions.locked_at is
  'When this version was locked (0045). A locked version never changes what it asks or how it scores; a change is a new version.';


-- Localized text ({en, es, …}) reduced to its English master, recursively.
create or replace function public._en_only(j jsonb)
returns jsonb language plpgsql immutable as $$
declare out jsonb; k text; v jsonb;
begin
  if j is null then return null; end if;
  if jsonb_typeof(j) = 'array' then
    select coalesce(jsonb_agg(public._en_only(e) order by ord), '[]'::jsonb) into out
      from jsonb_array_elements(j) with ordinality as t(e, ord);
    return out;
  elsif jsonb_typeof(j) = 'object' then
    if jsonb_typeof(j->'en') = 'string' then return jsonb_build_object('en', j->'en'); end if;
    out := '{}'::jsonb;
    for k, v in select * from jsonb_each(j) loop
      out := out || jsonb_build_object(k, public._en_only(v));
    end loop;
    return out;
  end if;
  return j;
end;
$$;

create or replace function public.instrument_lock_projection(p_def jsonb)
returns jsonb language sql immutable as $$
  select jsonb_build_object(
    'version',           p_def->'version',
    'scoringVersion',    p_def->'scoringVersion',
    'field_draft_items', coalesce((p_def->>'field_draft_items')::boolean, false),
    'item_sets', coalesce((
      select jsonb_object_agg(s.key, jsonb_build_object(
               'sections',     coalesce(s.value->'sections', 'null'::jsonb),
               'exclude_keys', coalesce(s.value->'exclude_keys', 'null'::jsonb)))
        from jsonb_each(coalesce(p_def->'item_sets', '{}'::jsonb)) s), '{}'::jsonb),
    'items', coalesce((
      select jsonb_agg(public._en_only(e) order by e->>'key')
        from jsonb_array_elements(coalesce(p_def->'items', '[]'::jsonb)) e), '[]'::jsonb)
  );
$$;


create or replace function public.guard_locked_instrument()
returns trigger language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if old.locked_at is not null then
      raise exception 'instrument % is locked and can''t be deleted', old.version;
    end if;
    return old;
  end if;
  if old.locked_at is not null then
    if new.locked_at is null then
      raise exception 'instrument % is locked; a lock can''t be lifted — make a new version instead', old.version;
    end if;
    if new.version is distinct from old.version or new.scoring_version is distinct from old.scoring_version then
      raise exception 'instrument % is locked; its version and scoring version can''t change', old.version;
    end if;
    if instrument_lock_projection(new.definition) is distinct from instrument_lock_projection(old.definition) then
      raise exception 'instrument % is locked: what it asks or how it scores can''t change (translations and notes can). Make a new version instead.', old.version;
    end if;
    new.locked_at := old.locked_at;
  end if;
  return new;
end;
$$;

drop trigger if exists instrument_versions_lock_guard on public.instrument_versions;
create trigger instrument_versions_lock_guard
  before update or delete on public.instrument_versions
  for each row execute function public.guard_locked_instrument();


create or replace function public.guard_locked_items()
returns trigger language plpgsql as $$
declare v_iv uuid := coalesce(new.instrument_version_id, old.instrument_version_id); v_ver text;
begin
  select version into v_ver from instrument_versions where id = v_iv and locked_at is not null;
  if v_ver is null then return coalesce(new, old); end if;
  if tg_op = 'INSERT' then
    -- An upsert of an UNCHANGED item fires this before Postgres sees the
    -- conflict; let it through (the conflict turns it into a no-op update).
    if exists (select 1 from items o
                where o.instrument_version_id = new.instrument_version_id and o.key = new.key
                  and (o.question_domain, o.tier, o.type, o.scored, o.reverse_scored, o.scale, o.ord, o.branch, o.section)
                      is not distinct from
                      (new.question_domain, new.tier, new.type, new.scored, new.reverse_scored, new.scale, new.ord, new.branch, new.section)) then
      return new;
    end if;
    raise exception 'instrument % is locked; it can''t gain or re-tag an item (%)', v_ver, new.key;
  end if;
  if tg_op = 'DELETE' then raise exception 'instrument % is locked; it can''t lose an item', v_ver; end if;
  if (new.key, new.question_domain, new.tier, new.type, new.scored, new.reverse_scored, new.scale, new.ord, new.branch, new.section, new.instrument_version_id)
     is distinct from
     (old.key, old.question_domain, old.tier, old.type, old.scored, old.reverse_scored, old.scale, old.ord, old.branch, old.section, old.instrument_version_id) then
    raise exception 'instrument % is locked; item % can''t be re-tagged or re-scored', v_ver, old.key;
  end if;
  return new;
end;
$$;

drop trigger if exists items_lock_guard on public.items;
create trigger items_lock_guard
  before insert or update or delete on public.items
  for each row execute function public.guard_locked_items();


-- Lock a version. Idempotent. Refuses a version with no items, or whose
-- items table disagrees with its own definition (keys or scoring tags) —
-- locking something inconsistent would freeze the inconsistency.
create or replace function public.lock_instrument_version(p_version text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v public.instrument_versions%rowtype; v_mismatch int;
begin
  -- Service tooling (Management API / service role: no auth.uid()) or an administrator.
  if auth.uid() is not null and my_role() <> 'admin' then
    raise exception 'only an administrator can lock an instrument version';
  end if;
  select * into v from instrument_versions where version = p_version;
  if not found then raise exception 'instrument version % not found', p_version; end if;
  if v.locked_at is not null then
    return jsonb_build_object('version', v.version, 'locked_at', v.locked_at, 'already', true);
  end if;
  if not exists (select 1 from items where instrument_version_id = v.id) then
    raise exception 'instrument % has no items — seed it before locking', p_version;
  end if;

  select count(*) into v_mismatch
  from (
    select e->>'key' k, e->>'question_domain' d, e->>'tier' t, e->>'type' ty,
           coalesce((e->>'scored')::boolean, true) s, coalesce((e->>'reverse_scored')::boolean, false) r
      from jsonb_array_elements(v.definition->'items') e
    except
    select key, question_domain, tier, type, scored, reverse_scored from items where instrument_version_id = v.id
  ) x;
  if v_mismatch > 0 or (select count(*) from items where instrument_version_id = v.id)
                       <> jsonb_array_length(v.definition->'items') then
    raise exception 'instrument % items table disagrees with its definition — re-seed before locking', p_version;
  end if;

  update instrument_versions set locked_at = now(), lock_note = p_note where id = v.id;
  return jsonb_build_object('version', v.version, 'locked_at', now(), 'already', false);
end;
$$;
revoke all on function public.lock_instrument_version(text, text) from public, anon;
grant execute on function public.lock_instrument_version(text, text) to authenticated;


-- Anyone can confirm what is live.
create or replace function public.instrument_status()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'version', v.version, 'status', v.status, 'scoring_version', v.scoring_version,
           'locked_at', v.locked_at,
           'items', (select count(*) from items i where i.instrument_version_id = v.id),
           'item_sets', coalesce((select jsonb_agg(k order by k) from jsonb_object_keys(coalesce(v.definition->'item_sets', '{}'::jsonb)) k), '[]'::jsonb),
           'campaigns', (select count(*) from campaigns c where c.instrument_version_id = v.id)
         ) order by v.created_at desc), '[]'::jsonb)
    from instrument_versions v;
$$;
grant execute on function public.instrument_status() to anon, authenticated;


-- ─── 0046_view_only_share_links.sql ────────────────────────────────────

-- ============================================================================
-- The Jesus Index — view-only share links (migration 0046)
--
-- An organisation asked for a way to put its results in front of 90+ field
-- leaders without giving each of them an account. This is a tokenised,
-- read-only link an Org Administrator or Coordinator creates from the
-- dashboard, scoped to the whole organisation (the "house") or to one
-- distribution link (a "room"):
--
--     https://jfindx.org/view/<token>
--
-- What a link shows: the organisation's OWN figures — J12 index, n, the
-- 3 × 4 matrix and the "more detail" panels — and, optionally, the heat map,
-- which (like the dashboard's) is linked to all data gathered per country.
-- What it never shows: a Collab benchmark or overlay on the organisation's
-- matrix; any individual response; anything below the platform's minimums.
--
-- THE SAME MINIMUMS, EVERYWHERE (decided Oct 2026 with the requesting org):
-- a shared link holds exactly the floors the signed-in dashboard holds, read
-- from the same platform_settings rows — no share-specific threshold exists.
--   - house score:    min_group_n                  (0019)
--   - room score:     room_min_n                   (0033)
--   - country colour: country_critical_mass_gate   (0020) — all data for
--                     that country, the dashboard's own map (see 6)
--   - country outline: min_group_n / room_min_n    (as org_reach_countries)
--   - insight layers: insight_aggregates()' own gate (0021/0039)
--   - trend years:    min_group_n per year (new here — see 2)
-- A survey (room) below its floor shows its count only; the house, which
-- pools every room, will usually have cleared its own floor by then.
--
-- To guarantee a shared view can never drift from the dashboard, the bodies
-- of org_dashboard_season() (0030) and org_link_dashboard() (0033) move,
-- verbatim, into two internal functions. The signed-in RPCs become an auth
-- check + a call; the share RPC is a token check + the SAME call. One path.
--
--   1. Settings (versioned config) and the reserved 'view' short name.
--   2. _gated_trend()          — the trend, with years below min_group_n dropped.
--   3. _org_dashboard_core()   — org_dashboard_season()'s body, no auth.
--   4. _link_dashboard_core()  — org_link_dashboard()'s body, no auth.
--   5. org_dashboard_season() / org_link_dashboard() re-pointed at the cores.
--   6. _scope_country_map()    — the map: every country's full data, as the dashboard.
--   7. share_links             — hashed tokens; no client access.
--   8. create_share_link() / org_share_links() / revoke_share_link().
--   9. shared_dashboard(token, passcode) — the only anon-callable read.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. Config. Every number a researcher or the Collab might want to change is
-- a platform_settings row, never a literal in a function body.
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('share_link_default_days', '90'::jsonb,
   'Default lifetime of a view-only share link, in days (0046).'),
  ('share_link_max_days', '365'::jsonb,
   'Longest a view-only share link may be set to last, in days (0046). Links always expire.'),
  ('share_link_limit', '25'::jsonb,
   'Most live (not expired, not revoked) view-only share links one organisation may hold at once (0046).'),
  ('share_link_passcode_max_failures', '10'::jsonb,
   'Wrong passcodes in a row before a passcode-protected share link locks (0046).'),
  ('share_link_lockout_minutes', '60'::jsonb,
   'How long a share link stays locked after too many wrong passcodes (0046).')
on conflict (key) do nothing;

-- /view/<token> is a top-level route, so 'view' can never be an organisation.
insert into public.reserved_short_names (name, reason) values ('view', 'share links (0046)')
on conflict (name) do nothing;

do $$ begin
  if exists (select 1 from public.organisations where slug = 'view' or short_name = 'view') then
    raise warning 'An organisation already uses "view" as its slug — its /view/* pages are shadowed by share links. Rename it.';
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- 2. _gated_trend(org, is_demo, min_n) — blended_trend() (0029) with every
-- year below min_group_n completions removed. Until now the dashboard's
-- "movement over time" showed a year's index however few people it held;
-- that is the one place the house view did not hold the floor. A year counts
-- the distinct live sessions it holds. Years that survive only as
-- retained_aggregates (after a retention purge) are dropped too, because
-- that table stores response counts, not people — flagged in the PR; no
-- purge has run yet (respondent_retention_months is still null).
-- ----------------------------------------------------------------------------
create or replace function public._gated_trend(p_org_id uuid, p_is_demo boolean, p_min int)
returns jsonb
language sql stable security definer set search_path = public as $$
  with yearly as (
    select extract(year from s.created_at)::int as yr, count(distinct s.id) as n
      from sessions s
      join campaigns c  on c.id = s.campaign_id
      join responses r  on r.session_id = s.id
     where c.org_id = p_org_id and r.normalized is not null
     group by 1
  )
  select coalesce(jsonb_agg(t order by (t->>'year')::int), '[]'::jsonb)
    from jsonb_array_elements(coalesce(blended_trend(p_org_id, p_is_demo), '[]'::jsonb)) t
    join yearly y on y.yr = (t->>'year')::int
   where y.n >= p_min;
$$;

revoke all on function public._gated_trend(uuid, boolean, int) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 3. _org_dashboard_core(org_id, season_start, season_end) — the body of
-- org_dashboard_season() (0030), moved here unchanged except: no auth check
-- (callers do that), and 'trend' comes from _gated_trend(). Internal only.
-- ----------------------------------------------------------------------------
create or replace function public._org_dashboard_core(
  p_org_id uuid,
  p_season_start date default null,
  p_season_end date default null
)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype; result jsonb; result2 jsonb;
  v_n bigint; v_explore_n bigint; v_min_group_n int;
begin
  select * into v_org from organisations where id = p_org_id;
  if not found then raise exception 'org not found'; end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select count(distinct sid) into v_n from r;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select count(distinct sid) into v_explore_n from re;

  if v_n < v_min_group_n and v_explore_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'season', jsonb_build_object('start', p_season_start, 'end', p_season_end),
      'n', v_n,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb,
      'exploration_n', v_explore_n, 'exploration_suppressed', true,
      'exploration_index', null, 'exploration_tiers', '{}'::jsonb,
      'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'season', jsonb_build_object('start', p_season_start, 'end', p_season_end),
    'n', v_n,
    'suppressed', v_n < v_min_group_n,
    'scale', 5,
    'tiers',   case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t) end,
    'domains', case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d) end,
    'matrix',  case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y) end,
    'items',   case when v_n < v_min_group_n then '[]'::jsonb else
               (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z) end,
    'trend',   _gated_trend(v_org.id, v_org.is_demo, v_min_group_n),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  if v_n >= v_min_group_n then
    result := result || jsonb_build_object('index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('index', null);
  end if;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select jsonb_build_object(
    'exploration_n', v_explore_n,
    'exploration_suppressed', v_explore_n < v_min_group_n,
    'exploration_tiers',   case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t) end,
    'exploration_domains', case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d) end,
    'exploration_matrix',  case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                  group by question_domain) y) end
  ) into result2;

  result := result || result2;

  if v_explore_n >= v_min_group_n then
    result := result || jsonb_build_object('exploration_index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('exploration_index', null);
  end if;

  return result;
end;
$$;

revoke all on function public._org_dashboard_core(uuid, date, date) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 4. _link_dashboard_core(link_id) — the body of org_link_dashboard() (0033),
-- moved here unchanged except for the auth check. Internal only.
-- ----------------------------------------------------------------------------
create or replace function public._link_dashboard_core(p_link_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_link public.distribution_links%rowtype;
  v_min int;
  v_n bigint;
  result jsonb;
begin
  select * into v_link from distribution_links where id = p_link_id;
  if not found then raise exception 'link not found'; end if;

  v_min := setting_int('room_min_n', setting_int('min_group_n', 10));

  select count(distinct s.id) into v_n
    from sessions s
    join responses rsp on rsp.session_id = s.id
   where s.distribution_link_id = v_link.id
     and rsp.normalized is not null
     and (rsp.branch is distinct from 'unengaged');

  if v_n < v_min then
    return jsonb_build_object(
      'link', jsonb_build_object('id', v_link.id, 'name', v_link.name, 'slug', v_link.slug),
      'n', v_n, 'suppressed', true, 'min_n', v_min, 'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.normalized
    from responses rsp
    join sessions s on s.id = rsp.session_id
    where s.distribution_link_id = v_link.id
      and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
  )
  select jsonb_build_object(
    'link', jsonb_build_object('id', v_link.id, 'name', v_link.name, 'slug', v_link.slug),
    'n', v_n, 'suppressed', false, 'min_n', v_min, 'scale', 5,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y)
  ) into result;

  result := result || jsonb_build_object('index',
    (select round(avg(value::numeric), 1) from jsonb_each_text(coalesce(result->'tiers', '{}'::jsonb))
      where key in ('exposure', 'response', 'formation', 'multiplication')));

  return result;
end;
$$;

revoke all on function public._link_dashboard_core(uuid) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 5. The signed-in RPCs keep their names, signatures and contracts; they now
-- authorise and delegate. The output is identical to before except that
-- trend years below min_group_n are no longer returned.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard_season(
  p_org_slug text,
  p_season_start date default null,
  p_season_end date default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;
  return _org_dashboard_core(v_org.id, p_season_start, p_season_end);
end;
$$;

grant execute on function public.org_dashboard_season(text, date, date) to authenticated;

create or replace function public.org_link_dashboard(p_org_slug text, p_link_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;
  if not exists (select 1 from distribution_links where id = p_link_id and org_id = v_org.id) then
    raise exception 'link not found';
  end if;
  return _link_dashboard_core(p_link_id);
end;
$$;

grant execute on function public.org_link_dashboard(text, uuid) to authenticated;


-- ----------------------------------------------------------------------------
-- 6. _scope_country_map(org, link) — the heat map on a shared view.
--
-- Decided Oct 2026: the map stays linked to ALL data gathered for each
-- country, exactly as on the signed-in dashboard — the map is the one
-- picture on a share link that is not the organisation's alone.
--   countries[] — straight from collab_intelligence(): the same countries,
--                 the same 2,000 country gate, the same publish switch. Until
--                 the Collab publishes its view (publish_global_view), no
--                 country is coloured here either, as on the dashboard.
--   reached[]   — names only, outlined: where THIS scope (the house, or one
--                 room) has at least its own floor of completions —
--                 min_group_n for the house, room_min_n for a room — the
--                 same rule as org_reach_countries().
-- ----------------------------------------------------------------------------
create or replace function public._scope_country_map(p_org_id uuid, p_link_id uuid default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_floor int; v_collab jsonb; v_published boolean;
begin
  v_floor := case when p_link_id is null then setting_int('min_group_n', 10)
                  else setting_int('room_min_n', setting_int('min_group_n', 10)) end;
  v_collab := collab_intelligence();
  v_published := coalesce((v_collab->>'published')::boolean, false);

  return jsonb_build_object(
    'published', v_published,
    'country_gate', coalesce((v_collab->>'country_gate')::int, setting_int('country_critical_mass_gate', 2000)),
    'floor', v_floor,
    'countries', case when v_published then coalesce(v_collab->'countries', '[]'::jsonb) else '[]'::jsonb end,
    'reached', coalesce((
      select jsonb_agg(country order by country) from (
        select s.country
          from sessions s
          join campaigns c on c.id = s.campaign_id
         where c.org_id = p_org_id
           and (p_link_id is null or s.distribution_link_id = p_link_id)
           and s.completed and s.country is not null and btrim(s.country) <> ''
         group by s.country
        having count(*) >= v_floor
      ) x), '[]'::jsonb)
  );
end;
$$;

revoke all on function public._scope_country_map(uuid, uuid) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 7. share_links. The token itself is never stored — only its sha256 — so a
-- read of this table cannot reconstruct a working link. The creator copies
-- the link once, at creation. No client policies: every read and write goes
-- through the RPCs below, like every other org-scoped table here.
--
-- distribution_link_id cascades on delete: if a room goes, its share links
-- go with it. (SET NULL would silently widen a room link to the whole house.)
-- ----------------------------------------------------------------------------
create table if not exists public.share_links (
  id                   uuid primary key default gen_random_uuid(),
  org_id               uuid not null references public.organisations(id) on delete cascade,
  distribution_link_id uuid references public.distribution_links(id) on delete cascade,
  label                text not null check (length(btrim(label)) between 1 and 80),
  token_hash           text not null unique,
  passcode_hash        text,
  show_map             boolean not null default true,
  show_detail          boolean not null default true,
  created_by           uuid references auth.users(id) on delete set null,
  created_at           timestamptz not null default now(),
  expires_at           timestamptz not null,
  revoked_at           timestamptz,
  revoked_by           uuid references auth.users(id) on delete set null,
  view_count           bigint not null default 0,
  last_viewed_at       timestamptz,
  failed_attempts      int not null default 0,
  locked_until         timestamptz
);

comment on table public.share_links is
  'View-only share links (0046). Token stored as sha256 only. Read through shared_dashboard(); managed through create_share_link / org_share_links / revoke_share_link. Records views as a count — never who viewed.';

alter table public.share_links enable row level security;
revoke all on public.share_links from anon, authenticated;
create index if not exists idx_share_links_org on public.share_links(org_id);

create or replace function public._share_hash(p_text text)
returns text language sql immutable set search_path = public as $$
  select encode(sha256(convert_to(p_text, 'UTF8')), 'hex');
$$;

revoke all on function public._share_hash(text) from public, anon, authenticated;

-- Only an Org Administrator or Coordinator of the organisation (0043).
create or replace function public._require_org_team(p_org_slug text)
returns public.organisations
language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if auth.uid() is null or not exists (
    select 1 from org_members m
     where m.org_id = v_org.id and m.user_id = auth.uid()
       and m.status = 'active' and m.role in ('org_admin', 'coordinator')
  ) then
    raise exception 'only an Org Administrator or Coordinator can manage view-only links';
  end if;
  return v_org;
end;
$$;

revoke all on function public._require_org_team(text) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 8a. create_share_link — returns the link's token ONCE. Never again.
-- ----------------------------------------------------------------------------
create or replace function public.create_share_link(
  p_org_slug    text,
  p_label       text,
  p_link_id     uuid    default null,
  p_days        int     default null,
  p_passcode    text    default null,
  p_show_map    boolean default true,
  p_show_detail boolean default true
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype;
  v_link public.distribution_links%rowtype;
  v_days int; v_max int; v_limit int; v_live int;
  v_label text := btrim(coalesce(p_label, ''));
  v_pass text := nullif(btrim(coalesce(p_passcode, '')), '');
  v_token text; v_id uuid := gen_random_uuid(); v_expires timestamptz;
begin
  v_org := _require_org_team(p_org_slug);

  if length(v_label) = 0 then raise exception 'give the link a name, so you can tell it apart later'; end if;
  if length(v_label) > 80 then raise exception 'keep the name under 80 characters'; end if;

  if p_link_id is not null then
    select * into v_link from distribution_links where id = p_link_id and org_id = v_org.id;
    if not found then raise exception 'link not found'; end if;
    if v_link.is_test then raise exception 'a test link has no results to share'; end if;
  end if;

  v_max  := setting_int('share_link_max_days', 365);
  v_days := coalesce(p_days, setting_int('share_link_default_days', 90));
  if v_days < 1 or v_days > v_max then
    raise exception 'a view-only link can last between 1 and % days', v_max;
  end if;

  v_limit := setting_int('share_link_limit', 25);
  select count(*) into v_live from share_links
   where org_id = v_org.id and revoked_at is null and expires_at > now();
  if v_live >= v_limit then
    raise exception 'you already have % live view-only links — revoke one first', v_limit;
  end if;

  if v_pass is not null and (length(v_pass) < 4 or length(v_pass) > 32) then
    raise exception 'a passcode is 4 to 32 characters';
  end if;

  -- Two v4 UUIDs: 244 random bits. Unguessable; stored only as a hash.
  v_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  v_expires := now() + make_interval(days => v_days);

  insert into share_links (id, org_id, distribution_link_id, label, token_hash, passcode_hash,
                           show_map, show_detail, created_by, expires_at)
  values (v_id, v_org.id, p_link_id, v_label, _share_hash(v_token),
          case when v_pass is null then null else _share_hash(v_id::text || ':' || v_pass) end,
          coalesce(p_show_map, true),
          -- a room never had per-item rows or insight layers (0033): too small.
          case when p_link_id is null then coalesce(p_show_detail, true) else false end,
          auth.uid(), v_expires);

  return jsonb_build_object('id', v_id, 'token', v_token, 'expires_at', v_expires);
end;
$$;

revoke all on function public.create_share_link(text, text, uuid, int, text, boolean, boolean) from public, anon;
grant execute on function public.create_share_link(text, text, uuid, int, text, boolean, boolean) to authenticated;


-- ----------------------------------------------------------------------------
-- 8b. org_share_links — the team's list. No tokens (there are none to give).
-- ----------------------------------------------------------------------------
create or replace function public.org_share_links(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype;
begin
  v_org := _require_org_team(p_org_slug);
  return coalesce((
    select jsonb_agg(row order by (row->>'live')::boolean desc, row->>'created_at' desc) from (
      select jsonb_build_object(
        'id', sl.id,
        'label', sl.label,
        'scope', case when sl.distribution_link_id is null then 'house' else 'room' end,
        'room_name', dl.name,
        'created_at', sl.created_at,
        'created_by', u.email,
        'expires_at', sl.expires_at,
        'revoked_at', sl.revoked_at,
        'live', sl.revoked_at is null and sl.expires_at > now(),
        'has_passcode', sl.passcode_hash is not null,
        'show_map', sl.show_map,
        'show_detail', sl.show_detail,
        'view_count', sl.view_count,
        'last_viewed_at', sl.last_viewed_at
      ) as row
        from share_links sl
        left join distribution_links dl on dl.id = sl.distribution_link_id
        left join auth.users u on u.id = sl.created_by
       where sl.org_id = v_org.id
         and (sl.revoked_at is null and sl.expires_at > now()
              or coalesce(sl.revoked_at, sl.expires_at) > now() - interval '90 days')
    ) x
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.org_share_links(text) from public, anon;
grant execute on function public.org_share_links(text) to authenticated;


-- ----------------------------------------------------------------------------
-- 8c. revoke_share_link — any Org Administrator or Coordinator may revoke any
-- of the organisation's links (revoking only ever narrows access). Idempotent.
-- ----------------------------------------------------------------------------
create or replace function public.revoke_share_link(p_org_slug text, p_id uuid)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_org public.organisations%rowtype;
begin
  v_org := _require_org_team(p_org_slug);
  update share_links set revoked_at = now(), revoked_by = auth.uid()
   where id = p_id and org_id = v_org.id and revoked_at is null;
  if not exists (select 1 from share_links where id = p_id and org_id = v_org.id) then
    raise exception 'link not found';
  end if;
  return jsonb_build_object('id', p_id, 'revoked', true);
end;
$$;

revoke all on function public.revoke_share_link(text, uuid) from public, anon;
grant execute on function public.revoke_share_link(text, uuid) to authenticated;


-- ----------------------------------------------------------------------------
-- 9. shared_dashboard(token, passcode) — the ONLY function anon can call here.
--
-- Returns a status, never an exception, so a wrong passcode's counter
-- survives (an exception would roll it back). Unknown, revoked and expired
-- tokens all answer the same 'unavailable', so the endpoint can't be used to
-- learn which links once existed. Only the org's name and branding are shown
-- before a passcode is accepted.
--
-- The payload is the same core the signed-in dashboard reads, minus anything
-- the creator switched off. The organisation's figures carry no Collab
-- overlay or benchmark; the map's country colours are the dashboard's own.
-- ----------------------------------------------------------------------------
create or replace function public.shared_dashboard(p_token text, p_passcode text default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_share public.share_links%rowtype;
  v_org public.organisations%rowtype;
  v_link public.distribution_links%rowtype;
  v_brand jsonb; v_dash jsonb; v_max int; v_until timestamptz;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
    return jsonb_build_object('status', 'unavailable');
  end if;

  select * into v_share from share_links where token_hash = _share_hash(p_token) for update;
  if not found or v_share.revoked_at is not null or v_share.expires_at <= now() then
    return jsonb_build_object('status', 'unavailable');
  end if;

  select * into v_org from organisations where id = v_share.org_id;
  if v_share.distribution_link_id is not null then
    select * into v_link from distribution_links where id = v_share.distribution_link_id;
    if not found or v_link.is_test then return jsonb_build_object('status', 'unavailable'); end if;
  end if;

  v_brand := jsonb_build_object('name', v_org.name, 'logo_url', v_org.logo_url, 'brand_color', v_org.brand_color);

  if v_share.passcode_hash is not null then
    if v_share.locked_until is not null and v_share.locked_until > now() then
      return jsonb_build_object('status', 'locked', 'org', v_brand, 'until', v_share.locked_until);
    end if;
    if nullif(btrim(coalesce(p_passcode, '')), '') is null then
      return jsonb_build_object('status', 'passcode_required', 'org', v_brand);
    end if;
    if _share_hash(v_share.id::text || ':' || btrim(p_passcode)) <> v_share.passcode_hash then
      v_max := setting_int('share_link_passcode_max_failures', 10);
      if v_share.failed_attempts + 1 >= v_max then
        update share_links
           set failed_attempts = 0,
               locked_until = now() + make_interval(mins => setting_int('share_link_lockout_minutes', 60))
         where id = v_share.id
         returning locked_until into v_until;
        return jsonb_build_object('status', 'locked', 'org', v_brand, 'until', v_until);
      end if;
      update share_links set failed_attempts = failed_attempts + 1 where id = v_share.id;
      return jsonb_build_object('status', 'passcode_wrong', 'org', v_brand);
    end if;
  end if;

  update share_links
     set view_count = view_count + 1, last_viewed_at = now(), failed_attempts = 0, locked_until = null
   where id = v_share.id;

  if v_share.distribution_link_id is null then
    v_dash := _org_dashboard_core(v_org.id, null, null) - 'season' - 'org';
    if not v_share.show_detail then
      v_dash := v_dash - 'items' - 'insights' - 'trend'
                       - 'exploration_n' - 'exploration_suppressed' - 'exploration_index'
                       - 'exploration_tiers' - 'exploration_domains' - 'exploration_matrix';
    end if;
  else
    v_dash := _link_dashboard_core(v_link.id) - 'link';
  end if;

  return jsonb_build_object(
    'status', 'ok',
    'org', v_brand,
    'min_group_n', setting_int('min_group_n', 10),
    'label', v_share.label,
    'scope', jsonb_build_object(
      'kind', case when v_share.distribution_link_id is null then 'house' else 'room' end,
      'room_name', v_link.name),
    'expires_at', v_share.expires_at,
    'show_map', v_share.show_map,
    'show_detail', v_share.show_detail and v_share.distribution_link_id is null,
    'dashboard', v_dash,
    'map', case when v_share.show_map then _scope_country_map(v_org.id, v_share.distribution_link_id) else null end
  );
end;
$$;

comment on function public.shared_dashboard(text, text) is
  'View-only share link read (0046). Token + optional passcode → the organisation''s own aggregates through the same core as the signed-in dashboard, behind the same minimums. Never a Collab figure, never an individual response.';

revoke all on function public.shared_dashboard(text, text) from public;
grant execute on function public.shared_dashboard(text, text) to anon, authenticated;


-- ─── 0047_non_followers_counted_scored_apart.sql ───────────────────────

-- ============================================================================
-- The Jesus Index — non-followers: counted in completions, scored apart
-- (migration 0047)
--
-- Decided Oct 2026 with the Collab:
--   * Everyone who completes the Index counts in an organisation's completion
--     total — followers and those not yet following alike — and the total is
--     shown SEGMENTED (following / not yet following), never as one score.
--   * Non-followers' answers never enter the J12 matrix, its index, the trend
--     or any benchmark. They are scored only in their own Unengaged matrix
--     (the Exploration Index, 0026): same 3 × 4 model, same maths, its own n.
--   * The Unengaged matrix unlocks in any space — the house, a season, a
--     room (a distribution link) — once that space has the SAME minimum of
--     non-followers it needs of followers: min_group_n for the house and a
--     season, room_min_n for a room. No separate threshold exists.
--
-- Until now the house kept the two apart, but several aggregates did not:
-- they averaged every scored answer, so non-followers' answers ran into the
-- J12 figure they were compared with. Each is fixed here with ONE added
-- condition — (rsp.branch is distinct from 'unengaged') — and nothing else
-- in its body changes:
--     blended_trend()        the "movement over time" line, org and Collab
--     org_benchmark()        country and global baselines
--     network_console()      network roll-ups
--     org_dashboard_admin()  the Collab console's per-org view
-- and, for the archive a retention purge would leave behind:
--     retained_aggregates    gains a branch column (part of its key)
--     _purge_stale_respondent_data_unchecked()  archives each branch apart
--     blended_trend()        reads only the 'index' branch from the archive
-- No purge has run (respondent_retention_months is still unset), so the
-- archive is empty and nothing already archived is relabelled.
--
--   1. retained_aggregates.branch
--   2. the four aggregates + the purge, each with the branch condition
--   3. _gated_trend() — the trend's per-year floor counts followers only
--   4. _org_dashboard_core() — adds `completions` and `exploration_min_n`
--   5. _link_dashboard_core() — a room's own Unengaged matrix + completions
--   6. org_dashboard_demo() — the signed-out preview reads the same core,
--      so the sample organisation can never diverge from the product
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. retained_aggregates.branch — 'index' (followers, the J12) or 'unengaged'.
-- ----------------------------------------------------------------------------
alter table public.retained_aggregates
  add column if not exists branch text not null default 'index';

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'retained_aggregates_branch_check') then
    alter table public.retained_aggregates
      add constraint retained_aggregates_branch_check check (branch in ('index', 'unengaged'));
  end if;
end $$;

alter table public.retained_aggregates drop constraint if exists retained_aggregates_pkey;
alter table public.retained_aggregates
  add constraint retained_aggregates_pkey primary key (org_id, year, question_domain, tier, branch);

comment on column public.retained_aggregates.branch is
  'Which matrix the archived answers belong to (0047): index = followers (the J12), unengaged = the Unengaged matrix. Never summed together.';


-- ----------------------------------------------------------------------------
-- 2. Non-followers out of every score that is not their own.
-- ----------------------------------------------------------------------------
create or replace function public.blended_trend(p_org_id uuid, p_is_demo boolean)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with live as (
    select extract(year from s.created_at)::int as yr, rsp.question_domain as dom, rsp.tier,
           avg(rsp.normalized) as m, count(*) as n
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and o.is_demo = p_is_demo
      and (p_org_id is null or o.id = p_org_id)
    group by 1, 2, 3
  ),
  archived as (
    select year as yr, question_domain as dom, tier, mean as m, n
    from retained_aggregates
    where is_demo = p_is_demo
      and branch = 'index'
      and (p_org_id is null or org_id = p_org_id)
  ),
  combined as (
    select yr, dom, tier, m, n from live
    union all
    select yr, dom, tier, m, n from archived
  ),
  yearly_tier as (
    select yr, tier, sum(m * n) / nullif(sum(n), 0) as tm
    from combined group by yr, tier
  )
  select coalesce(jsonb_agg(jsonb_build_object('year', yr, 'index', ngjfi_to_5(idx)) order by yr), '[]'::jsonb)
  from (select yr, avg(tm) as idx from yearly_tier group by yr) y;
$function$;

create or replace function public.org_benchmark(p_org_slug text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_org public.organisations%rowtype;
  v_gate int;
  v_country_gate int;
  v_publish_global boolean;
  v_country_n bigint;
  v_country_tiers jsonb;
  v_country_index numeric;
  v_global_n bigint;
  v_global_tiers jsonb;
  v_global_index numeric;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  v_gate           := setting_int('critical_mass_gate', 400);
  v_country_gate   := setting_int('country_critical_mass_gate', 2000);
  v_publish_global := setting_bool('publish_global_view', false);

  if v_org.country is not null then
    with country_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.country = v_org.country
        and o.id <> v_org.id
        and rsp.normalized is not null
        and (rsp.branch is distinct from 'unengaged')
    )
    select
      (select count(distinct sid) from country_r),
      (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from country_r group by tier) t)
    into v_country_n, v_country_tiers;
  end if;

  if v_country_n >= v_country_gate then
    select round(avg(value::numeric),1) into v_country_index
    from jsonb_each_text(coalesce(v_country_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_country_tiers := null;
  end if;

  if v_publish_global then
    with global_r as (
      select rsp.tier, rsp.normalized, s.id as sid
      from responses rsp
      join sessions s      on s.id = rsp.session_id
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
      where o.is_demo = false
        and o.id <> v_org.id
        and rsp.normalized is not null
        and (rsp.branch is distinct from 'unengaged')
    )
    select
      (select count(distinct sid) from global_r),
      (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from global_r group by tier) t)
    into v_global_n, v_global_tiers;
  end if;

  if v_global_n >= v_gate then
    select round(avg(value::numeric),1) into v_global_index
    from jsonb_each_text(coalesce(v_global_tiers, '{}'::jsonb))
    where key in ('exposure','response','formation','multiplication');
  else
    v_global_tiers := null;
  end if;

  return jsonb_build_object(
    'gate', v_gate,
    'scale', 5,
    'country', jsonb_build_object(
      'geography', v_org.country,
      'available', v_country_n >= v_country_gate,
      'gate', v_country_gate,
      'n', coalesce(v_country_n, 0),
      'index', v_country_index,
      'tiers', v_country_tiers
    ),
    'global', jsonb_build_object(
      'available', v_publish_global and v_global_n >= v_gate,
      'n', coalesce(v_global_n, 0),
      'index', v_global_index,
      'tiers', v_global_tiers
    )
  );
end;
$function$;

create or replace function public.network_console(p_short_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_net public.networks%rowtype; v_uid uuid := auth.uid(); result jsonb;
begin
  select * into v_net from networks where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'network not found'; end if;

  if my_role() <> 'admin' and not exists (
    select 1 from network_members_users m
     where m.network_id = v_net.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this network';
  end if;

  with mem as (
    select o.id, o.short_name, o.name, o.country, nm.shares_index
      from network_members nm join organisations o on o.id = nm.org_id
     where nm.network_id = v_net.id
  ),
  r as (
    select rsp.tier, rsp.question_domain, rsp.normalized, s.id sid, m.id oid, m.shares_index
      from mem m
      join campaigns c on c.org_id = m.id
      join sessions s on s.campaign_id = c.id
      join responses rsp on rsp.session_id = s.id
     where rsp.normalized is not null
       and (rsp.branch is distinct from 'unengaged')
  )
  select jsonb_build_object(
    'network', jsonb_build_object('short_name', v_net.short_name, 'name', v_net.name, 'kind', v_net.kind),
    'members', (select count(*) from mem),
    'scale', 5,
    'headline', jsonb_build_object(
      'organisations', (select count(distinct oid) from r),
      'responses',     (select count(distinct sid) from r)
    ),
    'funnel',  (select jsonb_object_agg(tier, m) from
                 (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from
                 (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'organisations', coalesce((
      select jsonb_agg(jsonb_build_object(
        'short_name', m.short_name, 'name', m.name, 'country', m.country,
        'shares_index', m.shares_index,
        'index', case when m.shares_index then (
          select ngjfi_to_5(avg(x.normalized)) from r x where x.oid = m.id
        ) else null end,
        'responses', (select count(distinct x.sid) from r x where x.oid = m.id)
      ) order by m.name) from mem m
    ), '[]'::jsonb)
  ) into result;

  return result;
end;
$function$;

create or replace function public.org_dashboard_admin(p_short_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_org public.organisations%rowtype; result jsonb;
begin
  if my_role() <> 'admin' then raise exception 'administrators only'; end if;
  select * into v_org from organisations where short_name = lower(btrim(p_short_name));
  if not found then raise exception 'organisation not found'; end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id sid, c.audience
      from responses rsp
      join sessions s on s.id = rsp.session_id
      join campaigns c on c.id = s.campaign_id
     where c.org_id = v_org.id and rsp.normalized is not null
       and (rsp.branch is distinct from 'unengaged')
  )
  select jsonb_build_object(
    'org', jsonb_build_object('short_name', v_org.short_name, 'name', v_org.name,
                              'country', v_org.country, 'verified', v_org.verified),
    'n', (select count(distinct sid) from r),
    'scale', 5,
    'tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
    'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
    'by_audience', (select jsonb_object_agg(audience, m) from
                     (select audience, ngjfi_to_5(avg(normalized)) m from r group by audience) a)
  ) into result;
  return result;
end;
$function$;

create or replace function public._purge_stale_respondent_data_unchecked(p_cutoff_months integer DEFAULT 24)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cutoff timestamptz := now() - (p_cutoff_months || ' months')::interval;
  v_archived_rows int;
  v_activity_rows int;
  v_deleted_sessions int;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can purge respondent data';
  end if;

  with stale as (
    select rsp.question_domain, rsp.tier, rsp.normalized,
           case when rsp.branch = 'unengaged' then 'unengaged' else 'index' end as branch,
           extract(year from s.created_at)::int as yr, c.org_id, o.is_demo
    from responses rsp
    join sessions s      on s.id = rsp.session_id
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
    where s.created_at < v_cutoff and rsp.normalized is not null
  ),
  agg as (
    select org_id, is_demo, yr, question_domain, tier, branch, round(avg(normalized),1) m, count(*) n
    from stale group by org_id, is_demo, yr, question_domain, tier, branch
  )
  insert into retained_aggregates (org_id, is_demo, year, question_domain, tier, branch, mean, n)
  select org_id, is_demo, yr, question_domain, tier, branch, m, n from agg
  on conflict (org_id, year, question_domain, tier, branch) do update
    set mean = round(
          ((retained_aggregates.mean * retained_aggregates.n) + (excluded.mean * excluded.n))
          / nullif(retained_aggregates.n + excluded.n, 0), 1),
        n = retained_aggregates.n + excluded.n,
        updated_at = now();

  get diagnostics v_archived_rows = row_count;

  -- New in 0041: the counts behind the Insights timeline and retention, additive.
  insert into retained_activity (org_id, is_demo, year, country, locale, started, completed, answered, matched)
  select org_id, is_demo, yr, coalesce(loc, ''), locale,
         count(*), count(*) filter (where completed),
         count(*) filter (where completed and said is not null),
         count(*) filter (where completed and said is not null and lower(said) = lower(loc))
  from (
    select c.org_id, o.is_demo, extract(year from s.created_at)::int yr,
           session_locality(s.distribution_link_id, s.campaign_id) loc,
           coalesce(s.locale, '') locale, s.completed, nullif(btrim(s.country), '') said
      from sessions s
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
     where s.created_at < v_cutoff
  ) x
  group by 1, 2, 3, 4, 5
  on conflict (org_id, year, country, locale) do update
    set started    = retained_activity.started   + excluded.started,
        completed  = retained_activity.completed + excluded.completed,
        answered   = retained_activity.answered  + excluded.answered,
        matched    = retained_activity.matched   + excluded.matched,
        updated_at = now();

  get diagnostics v_activity_rows = row_count;

  -- responses cascade-delete with their session (0001: on delete cascade)
  delete from sessions where created_at < v_cutoff;
  get diagnostics v_deleted_sessions = row_count;

  return jsonb_build_object(
    'cutoff', v_cutoff,
    'sessions_deleted', v_deleted_sessions,
    'aggregate_buckets_touched', v_archived_rows,
    'activity_buckets_touched', v_activity_rows
  );
end;
$function$;


-- ----------------------------------------------------------------------------
-- 3. _gated_trend() (0046): a trend year is the followers' J12, so its floor
-- counts followers.
-- ----------------------------------------------------------------------------
create or replace function public._gated_trend(p_org_id uuid, p_is_demo boolean, p_min int)
returns jsonb
language sql stable security definer set search_path = public as $$
  with yearly as (
    select extract(year from s.created_at)::int as yr, count(distinct s.id) as n
      from sessions s
      join campaigns c  on c.id = s.campaign_id
      join responses r  on r.session_id = s.id
     where c.org_id = p_org_id and r.normalized is not null
       and (r.branch is distinct from 'unengaged')
     group by 1
  )
  select coalesce(jsonb_agg(t order by (t->>'year')::int), '[]'::jsonb)
    from jsonb_array_elements(coalesce(blended_trend(p_org_id, p_is_demo), '[]'::jsonb)) t
    join yearly y on y.yr = (t->>'year')::int
   where y.n >= p_min;
$$;

revoke all on function public._gated_trend(uuid, boolean, int) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 4. _org_dashboard_core() (0046) — unchanged except:
--      completions        {total, following, not_following}: everyone counted,
--                         segmented. `n` stays the J12's own n (followers).
--      exploration_min_n  the floor the Unengaged matrix unlocks at — the
--                         same min_group_n the J12 holds.
-- ----------------------------------------------------------------------------
create or replace function public._org_dashboard_core(
  p_org_id uuid,
  p_season_start date default null,
  p_season_end date default null
)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype; result jsonb; result2 jsonb;
  v_n bigint; v_explore_n bigint; v_total bigint; v_min_group_n int; v_completions jsonb;
begin
  select * into v_org from organisations where id = p_org_id;
  if not found then raise exception 'org not found'; end if;

  v_min_group_n := setting_int('min_group_n', 10);

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select count(distinct sid) into v_n from r;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select count(distinct sid) into v_explore_n from re;

  -- Everyone who completed scored questions, on either branch. Followers'
  -- answers make the J12; non-followers' make the Unengaged matrix. Both
  -- count as completions — one total, segmented, never one score.
  select count(distinct s.id) into v_total
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
   where c.org_id = v_org.id and rsp.normalized is not null
     and (p_season_start is null or s.created_at::date >= p_season_start)
     and (p_season_end   is null or s.created_at::date <= p_season_end);
  v_completions := jsonb_build_object('total', v_total, 'following', v_n, 'not_following', v_explore_n);

  if v_n < v_min_group_n and v_explore_n < v_min_group_n then
    return jsonb_build_object(
      'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
      'season', jsonb_build_object('start', p_season_start, 'end', p_season_end),
      'n', v_n,
      'completions', v_completions,
      'suppressed', true,
      'min_group_n', v_min_group_n,
      'scale', 5,
      'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
      'items', '[]'::jsonb, 'trend', null, 'insights', '{}'::jsonb,
      'exploration_n', v_explore_n, 'exploration_min_n', v_min_group_n, 'exploration_suppressed', true,
      'exploration_index', null, 'exploration_tiers', '{}'::jsonb,
      'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
    );
  end if;

  with r as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.created_at, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and (rsp.branch is distinct from 'unengaged')
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select jsonb_build_object(
    'org', jsonb_build_object('slug', v_org.slug, 'name', v_org.name, 'verified', v_org.verified),
    'season', jsonb_build_object('start', p_season_start, 'end', p_season_end),
    'n', v_n,
    'completions', v_completions,
    'suppressed', v_n < v_min_group_n,
    'scale', 5,
    'tiers',   case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t) end,
    'domains', case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d) end,
    'matrix',  case when v_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                  group by question_domain) y) end,
    'items',   case when v_n < v_min_group_n then '[]'::jsonb else
               (select jsonb_agg(jsonb_build_object('key', item_key, 'domain', question_domain, 'tier', tier, 'mean', m, 'n', n)
                          order by question_domain, tier) from
                 (select item_key, question_domain, tier, ngjfi_to_5(avg(normalized)) m, count(distinct sid) n
                    from r group by item_key, question_domain, tier) z) end,
    'trend',   _gated_trend(v_org.id, v_org.is_demo, v_min_group_n),
    'insights', insight_aggregates(v_org.id, v_org.is_demo, v_min_group_n)
  ) into result;

  if v_n >= v_min_group_n then
    result := result || jsonb_build_object('index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('index', null);
  end if;

  with re as (
    select rsp.tier, rsp.question_domain, rsp.item_key, rsp.normalized, s.id as sid
    from responses rsp
    join sessions s  on s.id = rsp.session_id
    join campaigns c on c.id = s.campaign_id
    where c.org_id = v_org.id and rsp.normalized is not null
      and rsp.branch = 'unengaged'
      and (p_season_start is null or s.created_at::date >= p_season_start)
      and (p_season_end   is null or s.created_at::date <= p_season_end)
  )
  select jsonb_build_object(
    'exploration_n', v_explore_n,
    'exploration_min_n', v_min_group_n,
    'exploration_suppressed', v_explore_n < v_min_group_n,
    'exploration_tiers',   case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t) end,
    'exploration_domains', case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d) end,
    'exploration_matrix',  case when v_explore_n < v_min_group_n then '{}'::jsonb else
               (select jsonb_object_agg(question_domain, tiers) from
                 (select question_domain, jsonb_object_agg(tier, m) tiers from
                    (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                  group by question_domain) y) end
  ) into result2;

  result := result || result2;

  if v_explore_n >= v_min_group_n then
    result := result || jsonb_build_object('exploration_index',
      (select round(avg(value::numeric),1) from jsonb_each_text(coalesce(result->'exploration_tiers','{}'::jsonb))
         where key in ('exposure','response','formation','multiplication')));
  else
    result := result || jsonb_build_object('exploration_index', null);
  end if;

  return result;
end;
$$;

revoke all on function public._org_dashboard_core(uuid, date, date) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 5. _link_dashboard_core() (0046) — a room now carries its own Unengaged
-- matrix, unlocked at room_min_n non-followers (the same room_min_n its J12
-- holds), and its segmented completions. Its J12 is unchanged. Still no
-- per-item rows and no insight layers for a room.
-- ----------------------------------------------------------------------------
create or replace function public._link_dashboard_core(p_link_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_link public.distribution_links%rowtype;
  v_min int;
  v_n bigint; v_explore_n bigint;
  result jsonb; ex jsonb;
begin
  select * into v_link from distribution_links where id = p_link_id;
  if not found then raise exception 'link not found'; end if;

  v_min := setting_int('room_min_n', setting_int('min_group_n', 10));

  select count(distinct s.id) filter (where rsp.branch is distinct from 'unengaged'),
         count(distinct s.id) filter (where rsp.branch = 'unengaged')
    into v_n, v_explore_n
    from sessions s
    join responses rsp on rsp.session_id = s.id
   where s.distribution_link_id = v_link.id
     and rsp.normalized is not null;

  result := jsonb_build_object(
    'link', jsonb_build_object('id', v_link.id, 'name', v_link.name, 'slug', v_link.slug),
    'n', v_n, 'suppressed', v_n < v_min, 'min_n', v_min, 'scale', 5,
    'completions', jsonb_build_object('total',
        (select count(distinct s.id) from sessions s join responses rsp on rsp.session_id = s.id
          where s.distribution_link_id = v_link.id and rsp.normalized is not null),
        'following', v_n, 'not_following', v_explore_n),
    'index', null, 'tiers', '{}'::jsonb, 'domains', '{}'::jsonb, 'matrix', '{}'::jsonb,
    'exploration_n', v_explore_n, 'exploration_min_n', v_min,
    'exploration_suppressed', v_explore_n < v_min,
    'exploration_index', null, 'exploration_tiers', '{}'::jsonb,
    'exploration_domains', '{}'::jsonb, 'exploration_matrix', '{}'::jsonb
  );

  -- The room's J12 — followers only, behind room_min_n (unchanged from 0033).
  if v_n >= v_min then
    with r as (
      select rsp.tier, rsp.question_domain, rsp.normalized
      from responses rsp
      join sessions s on s.id = rsp.session_id
      where s.distribution_link_id = v_link.id
        and rsp.normalized is not null
        and (rsp.branch is distinct from 'unengaged')
    )
    select jsonb_build_object(
      'tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from r group by tier) t),
      'domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from r group by question_domain) d),
      'matrix',  (select jsonb_object_agg(question_domain, tiers) from
                   (select question_domain, jsonb_object_agg(tier, m) tiers from
                      (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from r group by question_domain, tier) x
                    group by question_domain) y)
    ) into ex;
    result := result || ex;
    result := result || jsonb_build_object('index',
      (select round(avg(value::numeric), 1) from jsonb_each_text(coalesce(result->'tiers', '{}'::jsonb))
        where key in ('exposure', 'response', 'formation', 'multiplication')));
  end if;

  -- The room's Unengaged matrix — non-followers only, behind the SAME floor.
  if v_explore_n >= v_min then
    with re as (
      select rsp.tier, rsp.question_domain, rsp.normalized
      from responses rsp
      join sessions s on s.id = rsp.session_id
      where s.distribution_link_id = v_link.id
        and rsp.normalized is not null
        and rsp.branch = 'unengaged'
    )
    select jsonb_build_object(
      'exploration_tiers',   (select jsonb_object_agg(tier, m) from (select tier, ngjfi_to_5(avg(normalized)) m from re group by tier) t),
      'exploration_domains', (select jsonb_object_agg(question_domain, m) from (select question_domain, ngjfi_to_5(avg(normalized)) m from re group by question_domain) d),
      'exploration_matrix',  (select jsonb_object_agg(question_domain, tiers) from
                   (select question_domain, jsonb_object_agg(tier, m) tiers from
                      (select question_domain, tier, ngjfi_to_5(avg(normalized)) m from re group by question_domain, tier) x
                    group by question_domain) y)
    ) into ex;
    result := result || ex;
    result := result || jsonb_build_object('exploration_index',
      (select round(avg(value::numeric), 1) from jsonb_each_text(coalesce(result->'exploration_tiers', '{}'::jsonb))
        where key in ('exposure', 'response', 'formation', 'multiplication')));
  end if;

  return result;
end;
$$;

revoke all on function public._link_dashboard_core(uuid) from public, anon, authenticated;


-- ----------------------------------------------------------------------------
-- 6. org_dashboard_demo() — the open preview of a demo organisation reads
-- the same core as a real dashboard (CLAUDE.md: the demo must never diverge
-- from the product). Before this it was a separate copy with no branch
-- condition, so its J12 included non-followers.
-- ----------------------------------------------------------------------------
create or replace function public.org_dashboard_demo(p_org_slug text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_org public.organisations%rowtype;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if not coalesce(v_org.is_demo, false) then
    raise exception 'demo preview is only available for demo organisations';
  end if;
  return _org_dashboard_core(v_org.id, null, null) || jsonb_build_object('demo', true);
end;
$$;

grant execute on function public.org_dashboard_demo(text) to anon, authenticated;


-- ─── 0048_collection_lock.sql ──────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — collection lock (migration 0048)
--
-- Until pilot readiness is signed off, the survey must run end to end — every
-- screen, every branch, the completion page — while NOTHING reaches the live
-- tables or the pooled results. "Everything works, but nothing is collected."
--
-- How:
--   1. platform_settings.collection_locked (true). Data, not code, like every
--      other gate. Unlocking is a reviewed migration that sets it to false —
--      never a toggle in the Supabase dashboard — so the moment real data
--      starts flowing is visible in the repo history.
--   2. collection_locked() FAILS CLOSED: if the setting is missing or
--      unreadable, collection stays locked.
--   3. The anonymous write RPCs check it AFTER their test-link branch, so test
--      links (0038) keep writing to test_sessions exactly as before:
--        start_session        → returns a fresh uuid, inserts nothing
--        save_response        → returns, writes nothing
--        set_session_context  → returns, writes nothing
--        finish_session       → returns, writes nothing
--        delete_response      → returns, writes nothing
--      Each returns success, so a phone's outbox drains cleanly instead of
--      retrying forever. A session started BEFORE a lock stops receiving
--      answers the moment the lock lands.
--   4. discard_session (0042) is deliberately NOT locked: deleting an
--      under-13's in-progress session must always work.
--   5. Belt and braces (the 0034/0042 trigger pattern): while locked, no live
--      session or response can be inserted for a non-demo organisation by any
--      path at all. Demo organisations are exempt so demo re-seeding works.
--
-- Bodies below are the current ones (start_session from 0044; the rest from
-- 0038) with only the lock guard added. Nothing about any respondent is
-- stored, read or exposed.
-- ============================================================================

insert into public.platform_settings (key, value, note) values
  ('collection_locked', 'true'::jsonb,
   'While true, the survey runs but no live session or answer is stored or pooled (migration 0048). Test links still record to test tables. Set to false ONLY by a migration, after pilot readiness is signed off (docs/PILOT_LAUNCH_CHECKLIST.md).')
on conflict (key) do nothing;

create or replace function public.collection_locked()
returns boolean language sql stable set search_path = public as $$
  -- Fails closed: a missing row means locked.
  select public.setting_bool('collection_locked', true);
$$;
grant execute on function public.collection_locked() to anon, authenticated;


-- ----------------------------------------------------------------------------
-- Write RPCs with the lock guard
-- ----------------------------------------------------------------------------
create or replace function public.start_session(
  p_campaign_id uuid,
  p_age_band text default null,
  p_country text default null,
  p_locale text default 'en',
  p_consent jsonb default '{}'::jsonb,
  p_distribution_link_slug text default null,
  p_item_set text default null
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  new_id uuid;
  v_org_status text;
  v_org_id uuid;
  v_link_id uuid;
  v_now timestamptz := now();
  v_iv uuid;
  v_set text;
begin
  -- The version the phone says it is asking, if the instrument defines it;
  -- otherwise the link's, then the campaign's. Never an unknown name.
  select c.instrument_version_id, c.item_set into v_iv, v_set from campaigns c where c.id = p_campaign_id;
  if p_item_set is not null and p_item_set <> 'core' and item_set_valid(v_iv, p_item_set) then
    v_set := p_item_set;
  elsif p_distribution_link_slug is not null then
    v_set := coalesce((select dl.item_set from distribution_links dl join campaigns c on c.org_id = dl.org_id
                        where c.id = p_campaign_id and dl.slug = p_distribution_link_slug), v_set);
  end if;
  v_set := coalesce(v_set, 'full');

  -- Test links (migration 0038): a session started through a TEST link is
  -- written to test_sessions, never to sessions, so no score, count, map or
  -- Collab figure can ever see it. It still honours the link's open window.
  if p_distribution_link_slug is not null then
    declare v_tl public.distribution_links%rowtype; v_tid uuid;
    begin
      select dl.* into v_tl
        from public.distribution_links dl
        join public.campaigns c on c.org_id = dl.org_id
       where c.id = p_campaign_id and dl.slug = p_distribution_link_slug and dl.is_test;
      if found then
        if (v_tl.active_from is not null and now() < v_tl.active_from)
           or (v_tl.active_to is not null and now() > v_tl.active_to) then
          raise exception 'link is not open right now';
        end if;
        perform public.purge_expired_test_data();
        insert into public.test_sessions (link_id, org_id, locale, context)
        values (v_tl.id, v_tl.org_id, coalesce(p_locale, 'en'),
                jsonb_strip_nulls(jsonb_build_object('age_band', p_age_band, 'country', p_country, 'item_set', v_set)))
        returning id into v_tid;
        return v_tid;
      end if;
    end;
  end if;
  -- Collection lock (0048): while locked, a live session is never written.
  -- The phone gets an id it can carry through the survey; nothing is stored.
  if public.collection_locked() then
    return gen_random_uuid();
  end if;
  if not exists (select 1 from campaigns c where c.id = p_campaign_id and c.active) then
    raise exception 'campaign not found or inactive';
  end if;

  select o.status, o.id into v_org_status, v_org_id
  from campaigns c join organisations o on o.id = c.org_id
  where c.id = p_campaign_id;

  if v_org_status = 'paused' then
    raise exception 'organisation access is paused';
  elsif v_org_status = 'closed' then
    raise exception 'organisation access is closed';
  end if;

  if p_distribution_link_slug is not null then
    select l.id into v_link_id
    from distribution_links l
    where l.org_id = v_org_id and l.slug = p_distribution_link_slug;

    if v_link_id is null then
      raise exception 'link not found';
    end if;

    if not exists (
      select 1 from distribution_links l
      where l.id = v_link_id
        and (l.active_from is null or l.active_from <= v_now)
        and (l.active_to   is null or l.active_to   >= v_now)
    ) then
      raise exception 'link is not open right now';
    end if;
  end if;

  insert into sessions (campaign_id, age_band, country, locale, consent, distribution_link_id, item_set)
  values (p_campaign_id, p_age_band, p_country,
          coalesce(p_locale,'en'), coalesce(p_consent,'{}'::jsonb), v_link_id, v_set)
  returning id into new_id;
  return new_id;
end;
$$;

CREATE OR REPLACE FUNCTION public.save_response(p_session_id uuid, p_item_key text, p_raw jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_item public.items%rowtype; v_iv uuid; v_norm numeric;
begin
  -- Test links (0038): answers to a test session go to test_responses, raw
  -- only — test answers are never normalised, scored or counted.
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    insert into public.test_responses (session_id, item_key, raw)
    values (p_session_id, p_item_key, p_raw)
    on conflict (session_id, item_key) do update set raw = excluded.raw, updated_at = now();
    return;
  end if;
  -- Collection lock (0048): nothing reaches the live tables while locked.
  if public.collection_locked() then return; end if;
  select c.instrument_version_id into v_iv
  from sessions s join campaigns c on c.id = s.campaign_id
  where s.id = p_session_id;
  if v_iv is null then raise exception 'session not found'; end if;

  select * into v_item from items where instrument_version_id = v_iv and key = p_item_key;
  if not found then raise exception 'unknown item %', p_item_key; end if;

  v_norm := public.ngjfi_normalize(v_item.type, v_item.scored, v_item.reverse_scored, v_item.scale, p_raw);

  insert into responses (session_id, item_id, item_key, raw_value, normalized, tier, question_domain, branch)
  values (p_session_id, v_item.id, p_item_key, p_raw, v_norm, v_item.tier, v_item.question_domain, v_item.branch)
  on conflict (session_id, item_id)
    do update set raw_value = excluded.raw_value, normalized = excluded.normalized, branch = excluded.branch;
end;
$function$;

CREATE OR REPLACE FUNCTION public.set_session_context(p_session_id uuid, p_field text, p_value text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Test links (0038)
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    update public.test_sessions set context = context || jsonb_build_object(p_field, p_value) where id = p_session_id;
    return;
  end if;
  -- Collection lock (0048): nothing reaches the live tables while locked.
  if public.collection_locked() then return; end if;
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;

  if p_field not in ('age_band', 'country', 'gender', 'city') then
    raise exception 'field % is not settable from the survey', p_field;
  end if;

  if p_value is not null and length(p_value) > 64 then
    raise exception 'value too long for %', p_field;
  end if;

  if    p_field = 'age_band' then update sessions set age_band = p_value where id = p_session_id;
  elsif p_field = 'country'  then update sessions set country  = p_value where id = p_session_id;
  elsif p_field = 'gender'   then update sessions set gender   = p_value where id = p_session_id;
  elsif p_field = 'city'     then update sessions set city     = p_value where id = p_session_id;
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.finish_session(p_session_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Test links (0038)
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    update public.test_sessions set completed = true where id = p_session_id;
    return;
  end if;
  -- Collection lock (0048): nothing reaches the live tables while locked.
  if public.collection_locked() then return; end if;
  update sessions set completed = true where id = p_session_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.delete_response(p_session_id uuid, p_item_key text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Test links (0038)
  if exists (select 1 from public.test_sessions where id = p_session_id) then
    delete from public.test_responses where session_id = p_session_id and item_key = p_item_key;
    return;
  end if;
  -- Collection lock (0048): nothing reaches the live tables while locked.
  if public.collection_locked() then return; end if;
  if not exists (select 1 from sessions s where s.id = p_session_id) then
    raise exception 'session not found';
  end if;
  delete from responses where session_id = p_session_id and item_key = p_item_key;
end;
$function$;

-- ----------------------------------------------------------------------------
-- Belt and braces: no live row for a real organisation while locked
-- ----------------------------------------------------------------------------
create or replace function public.refuse_live_writes_while_locked()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_campaign uuid;
begin
  if not public.collection_locked() then return new; end if;
  if tg_table_name = 'sessions' then
    v_campaign := new.campaign_id;
  else
    select s.campaign_id into v_campaign from sessions s where s.id = new.session_id;
  end if;
  if exists (select 1 from campaigns c join organisations o on o.id = c.org_id
              where c.id = v_campaign and not coalesce(o.is_demo, false)) then
    raise exception 'collection is locked until pilot readiness is signed off';
  end if;
  return new;
end;
$$;

drop trigger if exists sessions_refuse_while_locked on public.sessions;
create trigger sessions_refuse_while_locked
  before insert on public.sessions
  for each row execute function public.refuse_live_writes_while_locked();

drop trigger if exists responses_refuse_while_locked on public.responses;
create trigger responses_refuse_while_locked
  before insert on public.responses
  for each row execute function public.refuse_live_writes_while_locked();


-- ─── 0049_readiness_advisory_consent.sql ───────────────────────────────

-- ============================================================================
-- The Jesus Index — readiness: consent is per organisation, not a launch gate
-- (migration 0049)
--
-- Decision (Ulrich, 5 Oct 2026): organisations confirm consent when they are
-- ready. Until they do, the 0042 trigger already keeps THEIR real links from
-- recording — which is the safeguard that matters. So the platform readiness
-- check reports unattested organisations instead of failing on them.
--
-- What changes in pilot_readiness():
--   * Every check carries 'blocking' (true|false). `ready` is computed over
--     blocking checks only.
--   * "Every active live organisation has attested edge consent" becomes
--     NON-blocking, and its detail lists who is collecting and who is waiting.
--   * New NON-blocking check: the collection lock (0048), so the panel says
--     plainly that nothing is stored until the unlock migration lands.
--
-- Untouched: attest_edge_consent, org_consent_status, the 0042 session
-- trigger, the 0048 lock. Nothing about any respondent is read or exposed.
-- ============================================================================

create or replace function public.pilot_readiness()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_checks jsonb := '[]'::jsonb;
  v_retention jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_unattested jsonb;
  v_attested jsonb;
  v_versions jsonb;
  v_locked boolean := public.collection_locked();
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can run the readiness check';
  end if;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_unattested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is null;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_attested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is not null;

  select coalesce(jsonb_agg(v.version order by v.created_at desc), '[]'::jsonb) into v_versions
    from instrument_versions v where v.status = 'active';

  v_checks := v_checks
    || jsonb_build_object('check', 'Global view is not published yet',
         'blocking', true,
         'ok', not setting_bool('publish_global_view', false),
         'detail', 'publish_global_view stays false until the live space has crossed the gate.')
    || jsonb_build_object('check', 'Organisations collect once they confirm consent',
         'blocking', false,
         'ok', jsonb_array_length(v_unattested) = 0,
         'detail',
           case when jsonb_array_length(v_attested) = 0 then 'Collecting: none yet. '
                else 'Collecting: ' || (select string_agg(x, ', ') from jsonb_array_elements_text(v_attested) x) || '. ' end
           || case when jsonb_array_length(v_unattested) = 0 then 'Every active organisation has confirmed.'
                   else 'Waiting to confirm (their real links stay closed): '
                        || (select string_agg(x, ', ') from jsonb_array_elements_text(v_unattested) x) || '.' end)
    || jsonb_build_object('check', 'A retention period has been decided',
         'blocking', true,
         'ok', v_retention is not null and jsonb_typeof(v_retention) = 'number',
         'detail', 'platform_settings.respondent_retention_months — a research-ethics decision.')
    || jsonb_build_object('check', 'Exactly one instrument version is active',
         'blocking', true,
         'ok', jsonb_array_length(v_versions) = 1,
         'detail', 'Active: ' || coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(v_versions) x), 'none') || '. Run npm run db:seed after an instrument change.')
    || jsonb_build_object('check', 'Critical-mass gates are set',
         'blocking', true,
         'ok', setting_int('critical_mass_gate', 0) > 0 and setting_int('country_critical_mass_gate', 0) >= setting_int('critical_mass_gate', 0),
         'detail', format('org/region %s · country %s · smallest group %s',
                          setting_int('critical_mass_gate', 0), setting_int('country_critical_mass_gate', 0), setting_int('min_group_n', 0)))
    || jsonb_build_object('check', 'Collection lock',
         'blocking', false,
         'ok', not v_locked,
         'detail', case when v_locked
                        then 'Locked: the survey runs end to end but nothing is stored. Unlock by migration when you go live (0048).'
                        else 'Unlocked: live answers are being stored.' end);

  return jsonb_build_object(
    'ready', not exists (select 1 from jsonb_array_elements(v_checks) c
                          where coalesce((c->>'blocking')::boolean, true) and not (c->>'ok')::boolean),
    'collection_locked', v_locked,
    'checks', v_checks,
    'data_spaces', data_space_report(),
    'not_checkable_here', jsonb_build_array(
      'Custom SMTP connected in Supabase Auth, with the email rate limit raised (docs/AUTH_EMAILS.md)',
      'Supabase plan includes restorable backups',
      'main is branch-protected (PR + CI required)',
      'Researcher sign-off on the instrument version being fielded',
      'Privacy notice and terms reviewed by counsel'),
    'checked_at', now()
  );
end;
$$;
grant execute on function public.pilot_readiness() to authenticated;


-- ─── 0050_two_stage_retention.sql ──────────────────────────────────────

-- ============================================================================
-- The Jesus Index — two-stage retention (migration 0050)
--
-- Researcher guidance (Dr. Matthew Niermann, 7 Oct 2026): rows that still
-- carry pseudo-markers — exact timestamps, free text, fine location — should
-- be kept only as long as quality checks need them (~60 days). Rows stripped
-- of them can be kept on a 5-year cycle for validation, re-scoring and the
-- first research findings. Then only grouped totals remain (0019/0041 purge).
--
-- Stage 1 — DE-IDENTIFY at N days (respondent_deidentify_after_days = 60):
--   * sessions.created_at → truncated to the grain (deidentify_time_grain,
--     'month' default, 'quarter' allowed); every response of that session
--     gets the same value, so no per-answer time survives.
--   * sessions.city → deleted. (Country is kept: it is coarse, it is what the
--     2,000 country gate reports on, and region is derived from the org.)
--   * free text — every response to an item whose type is 'open_text'
--     (driven by the item's type, never a key list):
--       'delete'           → raw_value nulled
--       'code_then_delete' → copied to free_text_holding (item key + month,
--                            NO session id, NO org) for researcher coding,
--                            then nulled; holding rows are purged after
--                            free_text_holding_days.
--   * sessions.distribution_link_id → nulled when deidentify_fold_room_links
--     is true (default): the room becomes the organisation's campaign. Room
--     dashboards then show the last N days; older answers still count in the
--     organisation's dashboard. Set false to keep room history (a decision
--     for researchers + counsel; it keeps a finer grouping on the raw rows).
--   * sessions.consent → nulled (nothing writes it today; belt and braces).
--   * sessions.deidentified_at = now().
--   Demo organisations are exempt (synthetic sandbox data).
--
-- Stage 2 — PURGE at respondent_retention_months (now set: 60). The 0042
--   public purge refuses to run while anything older than its cutoff is
--   still identifiable: it de-identifies first, then folds and deletes.
--
-- Scheduling: pg_cron, daily 02:00 UTC, when the extension is available
-- (Supabase: Database → Extensions → pg_cron). pilot_readiness() turns red
-- if anything is more than a day past the window — a stalled job shows up.
--
-- Trade-offs recorded: season filters compare session dates; after stage 1 a
-- session is dated to the first of its month, so a season that starts
-- mid-month will no longer include that month's older sessions. And the
-- 60-month purge measures from that truncated date, so a row can be purged
-- up to one grain (a month or a quarter) before its exact fifth anniversary.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Settings (data, not code)
-- ----------------------------------------------------------------------------
insert into public.platform_settings (key, value, note) values
  ('respondent_deidentify_after_days', '60'::jsonb,
   'Days a session keeps its pseudo-markers (exact time, city, free text, room link) before deidentify_stale_sessions() removes them. Researcher guidance 7 Oct 2026. Migration 0050.'),
  ('deidentify_time_grain', '"month"'::jsonb,
   'What a de-identified timestamp is truncated to: "month" or "quarter". Migration 0050.'),
  ('deidentify_free_text', '"delete"'::jsonb,
   'At de-identification, free-text answers are "delete"d, or "code_then_delete" (copied to free_text_holding without any session or org link, then deleted from the response). Migration 0050.'),
  ('deidentify_fold_room_links', 'true'::jsonb,
   'At de-identification, fold a session''s room link into its campaign (true) or keep it (false). Migration 0050.'),
  ('free_text_holding_days', '90'::jsonb,
   'Days free text copied for coding stays in free_text_holding before it is purged. Migration 0050.')
on conflict (key) do nothing;

-- The 5-year cycle. Only fills the 0042 placeholder; never overrides a decision.
update public.platform_settings
   set value = '60'::jsonb,
       note  = 'Months a de-identified session is kept before purge_stale_respondent_data() folds it into aggregates and deletes it. 60 = the 5-year cycle (researcher guidance 7 Oct 2026). Migration 0050.'
 where key = 'respondent_retention_months'
   and (value is null or jsonb_typeof(value) <> 'number');

-- ----------------------------------------------------------------------------
-- 2. Schema
-- ----------------------------------------------------------------------------
alter table public.sessions add column if not exists deidentified_at timestamptz;
comment on column public.sessions.deidentified_at is
  'When deidentify_stale_sessions() removed this session''s pseudo-markers (exact time, city, free text, room link). Null = still within the first window. Migration 0050.';
create index if not exists sessions_pending_deidentify_idx
  on public.sessions (created_at) where deidentified_at is null;

create table if not exists public.free_text_holding (
  id             uuid primary key default gen_random_uuid(),
  item_key       text not null,
  text           text not null,
  captured_month date not null,
  created_at     timestamptz not null default now()
);
comment on table public.free_text_holding is
  'Free-text answers copied at de-identification for researcher coding, only when deidentify_free_text = code_then_delete. Deliberately carries no session, org or link id. Purged after free_text_holding_days. Migration 0050.';
alter table public.free_text_holding enable row level security;
-- No policies: read only by administrators through SQL / a future coding tool.

-- ----------------------------------------------------------------------------
-- 3. Who may run it: an administrator, the service role, or the database
--    itself (pg_cron runs as postgres). security definer changes
--    current_user, so the check uses session_user and the JWT role.
-- ----------------------------------------------------------------------------
create or replace function public._retention_caller_ok()
returns boolean language sql stable set search_path = public as $$
  select my_role() = 'admin'
      or coalesce(nullif(current_setting('request.jwt.claim.role', true), ''),
                  nullif(current_setting('request.jwt.claims', true), '')::jsonb->>'role', '') = 'service_role'
      or session_user in ('postgres', 'supabase_admin');
$$;
revoke all on function public._retention_caller_ok() from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. Stage 1 — de-identify
-- ----------------------------------------------------------------------------
create or replace function public.deidentify_stale_sessions()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_days  int     := setting_int('respondent_deidentify_after_days', 60);
  v_grain text    := coalesce((select value #>> '{}' from platform_settings where key = 'deidentify_time_grain'), 'month');
  v_text  text    := coalesce((select value #>> '{}' from platform_settings where key = 'deidentify_free_text'), 'delete');
  v_fold  boolean := setting_bool('deidentify_fold_room_links', true);
  v_hold  int     := setting_int('free_text_holding_days', 90);
  v_cut   timestamptz := now() - make_interval(days => v_days);
  v_sessions int := 0; v_texts int := 0; v_held int := 0; v_held_purged int := 0;
begin
  if not _retention_caller_ok() then
    raise exception 'only an administrator or the scheduled job can de-identify respondent data';
  end if;
  if v_grain not in ('month', 'quarter') then
    raise exception 'deidentify_time_grain must be "month" or "quarter", not "%"', v_grain;
  end if;
  if v_text not in ('delete', 'code_then_delete') then
    raise exception 'deidentify_free_text must be "delete" or "code_then_delete", not "%"', v_text;
  end if;

  drop table if exists _deid;
  drop table if exists _ft;
  create temporary table _deid on commit drop as
    select s.id, s.created_at
      from sessions s
      join campaigns c     on c.id = s.campaign_id
      join organisations o on o.id = c.org_id
     where s.deidentified_at is null
       and s.created_at < v_cut
       and not o.is_demo;

  select count(*) into v_sessions from _deid;

  if v_sessions > 0 then
    -- free text: by the item's type, never a key list
    create temporary table _ft on commit drop as
      select r.id, r.item_key, r.raw_value #>> '{}' as txt, d.created_at,
             -- place answers (country, city: section 'demographic') are never held for coding
             coalesce((select i.section from items i where i.id = r.item_id),
                      (select i.section from items i where i.key = r.item_key limit 1)) as section
        from responses r
        join _deid d on d.id = r.session_id
       where r.raw_value is not null
         and jsonb_typeof(r.raw_value) = 'string'
         and (exists (select 1 from items i where i.id = r.item_id and i.type = 'open_text')
              or (r.item_id is null and exists (select 1 from items i where i.key = r.item_key and i.type = 'open_text')));

    if v_text = 'code_then_delete' then
      insert into free_text_holding (item_key, text, captured_month)
      select item_key, txt, date_trunc(v_grain, created_at)::date from _ft
       where nullif(btrim(txt), '') is not null and section is distinct from 'demographic';
      get diagnostics v_held = row_count;
    end if;

    update responses r set raw_value = null from _ft f where r.id = f.id;
    get diagnostics v_texts = row_count;

    -- one coarse time for the session and every answer in it
    update responses r
       set created_at = date_trunc(v_grain, d.created_at)
      from _deid d where r.session_id = d.id;

    update sessions s
       set created_at           = date_trunc(v_grain, d.created_at),
           city                 = null,
           consent              = null,
           distribution_link_id = case when v_fold then null else s.distribution_link_id end,
           deidentified_at      = now()
      from _deid d where s.id = d.id;

    -- counts only, per organisation — never row contents
    insert into campaign_action_log (actor, org_id, authority, action, detail)
    select auth.uid(), c.org_id, 'retention', 'deidentify_sessions',
           jsonb_build_object('sessions', count(*), 'window_days', v_days, 'grain', v_grain,
                              'free_text', v_text, 'room_links_folded', v_fold)
      from _deid d join sessions s on s.id = d.id join campaigns c on c.id = s.campaign_id
     group by c.org_id;
  end if;

  delete from free_text_holding where created_at < now() - make_interval(days => v_hold);
  get diagnostics v_held_purged = row_count;

  return jsonb_build_object(
    'cutoff', v_cut, 'sessions_deidentified', v_sessions,
    'free_text_answers_removed', v_texts, 'free_text_held_for_coding', v_held,
    'holding_rows_purged', v_held_purged,
    'grain', v_grain, 'room_links_folded', v_fold);
end;
$$;
revoke all on function public.deidentify_stale_sessions() from public, anon;
grant execute on function public.deidentify_stale_sessions() to authenticated, service_role;

-- How many live sessions are more than a day past the window (for readiness).
create or replace function public.deidentify_overdue_count()
returns bigint language sql stable security definer set search_path = public as $$
  select count(*)
    from sessions s
    join campaigns c     on c.id = s.campaign_id
    join organisations o on o.id = c.org_id
   where s.deidentified_at is null
     and not o.is_demo
     and s.created_at < now() - make_interval(days => setting_int('respondent_deidentify_after_days', 60) + 1);
$$;
revoke all on function public.deidentify_overdue_count() from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. Stage 2 — the 0042 public purge de-identifies first, and refuses to
--    delete anything that is still identifiable.
-- ----------------------------------------------------------------------------
create or replace function public.purge_stale_respondent_data(p_cutoff_months int default null)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_policy_raw jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_policy int;
  v_months int;
  v_deid jsonb;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can purge respondent data';
  end if;
  if v_policy_raw is null or jsonb_typeof(v_policy_raw) <> 'number' then
    raise exception 'no retention period has been decided (platform_settings.respondent_retention_months is not set) — nothing was purged';
  end if;
  v_policy := (v_policy_raw #>> '{}')::int;
  v_months := coalesce(p_cutoff_months, v_policy);
  if v_months < v_policy then
    raise exception 'the retention policy keeps % months; refusing to purge rows younger than that', v_policy;
  end if;

  v_deid := deidentify_stale_sessions();

  if exists (select 1 from sessions s
               join campaigns c on c.id = s.campaign_id
               join organisations o on o.id = c.org_id
              where not o.is_demo and s.deidentified_at is null
                and s.created_at < now() - (v_months || ' months')::interval) then
    raise exception 'refusing to purge: some sessions past the cutoff are not de-identified';
  end if;

  return _purge_stale_respondent_data_unchecked(v_months) || jsonb_build_object('deidentified_first', v_deid);
end;
$$;
grant execute on function public.purge_stale_respondent_data(int) to authenticated;

-- ----------------------------------------------------------------------------
-- 6. Readiness: 0049's body plus one blocking check — nothing overdue.
-- ----------------------------------------------------------------------------
create or replace function public.pilot_readiness()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_checks jsonb := '[]'::jsonb;
  v_retention jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_unattested jsonb;
  v_attested jsonb;
  v_versions jsonb;
  v_locked boolean := public.collection_locked();
  v_overdue bigint := public.deidentify_overdue_count();
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can run the readiness check';
  end if;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_unattested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is null;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_attested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is not null;

  select coalesce(jsonb_agg(v.version order by v.created_at desc), '[]'::jsonb) into v_versions
    from instrument_versions v where v.status = 'active';

  v_checks := v_checks
    || jsonb_build_object('check', 'Global view is not published yet',
         'blocking', true,
         'ok', not setting_bool('publish_global_view', false),
         'detail', 'publish_global_view stays false until the live space has crossed the gate.')
    || jsonb_build_object('check', 'Organisations collect once they confirm consent',
         'blocking', false,
         'ok', jsonb_array_length(v_unattested) = 0,
         'detail',
           case when jsonb_array_length(v_attested) = 0 then 'Collecting: none yet. '
                else 'Collecting: ' || (select string_agg(x, ', ') from jsonb_array_elements_text(v_attested) x) || '. ' end
           || case when jsonb_array_length(v_unattested) = 0 then 'Every active organisation has confirmed.'
                   else 'Waiting to confirm (their real links stay closed): '
                        || (select string_agg(x, ', ') from jsonb_array_elements_text(v_unattested) x) || '.' end)
    || jsonb_build_object('check', 'A retention period has been decided',
         'blocking', true,
         'ok', v_retention is not null and jsonb_typeof(v_retention) = 'number',
         'detail', format('De-identified after %s days; kept up to %s months, then folded into totals.',
                          setting_int('respondent_deidentify_after_days', 60),
                          coalesce(v_retention #>> '{}', '—')))
    || jsonb_build_object('check', 'Nothing is past the de-identification window',
         'blocking', true,
         'ok', v_overdue = 0,
         'detail', case when v_overdue = 0 then 'The daily de-identification job is up to date.'
                        else v_overdue || ' live sessions are overdue — run deidentify_stale_sessions() and check the schedule.' end)
    || jsonb_build_object('check', 'Exactly one instrument version is active',
         'blocking', true,
         'ok', jsonb_array_length(v_versions) = 1,
         'detail', 'Active: ' || coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(v_versions) x), 'none') || '. Run npm run db:seed after an instrument change.')
    || jsonb_build_object('check', 'Critical-mass gates are set',
         'blocking', true,
         'ok', setting_int('critical_mass_gate', 0) > 0 and setting_int('country_critical_mass_gate', 0) >= setting_int('critical_mass_gate', 0),
         'detail', format('org/region %s · country %s · smallest group %s',
                          setting_int('critical_mass_gate', 0), setting_int('country_critical_mass_gate', 0), setting_int('min_group_n', 0)))
    || jsonb_build_object('check', 'Collection lock',
         'blocking', false,
         'ok', not v_locked,
         'detail', case when v_locked
                        then 'Locked: the survey runs end to end but nothing is stored. Unlock by migration when you go live (0048).'
                        else 'Unlocked: live answers are being stored.' end);

  return jsonb_build_object(
    'ready', not exists (select 1 from jsonb_array_elements(v_checks) c
                          where coalesce((c->>'blocking')::boolean, true) and not (c->>'ok')::boolean),
    'collection_locked', v_locked,
    'checks', v_checks,
    'data_spaces', data_space_report(),
    'not_checkable_here', jsonb_build_array(
      'Custom SMTP connected in Supabase Auth, with the email rate limit raised (docs/AUTH_EMAILS.md)',
      'Supabase plan includes restorable backups',
      'main is branch-protected (PR + CI required)',
      'Researcher sign-off on the instrument version being fielded',
      'Privacy notice and terms reviewed by counsel'),
    'checked_at', now()
  );
end;
$$;
grant execute on function public.pilot_readiness() to authenticated;

-- ----------------------------------------------------------------------------
-- 7. Schedule it, where pg_cron is available. Re-running is harmless.
-- ----------------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    execute 'create extension if not exists pg_cron';
    execute $cron$select cron.schedule('jfindx-deidentify-daily', '0 2 * * *', 'select public.deidentify_stale_sessions()')$cron$;
  else
    raise notice 'pg_cron is not available: schedule public.deidentify_stale_sessions() daily another way (docs/PILOT_LAUNCH_CHECKLIST.md).';
  end if;
end $$;


-- ─── 0051_readiness_signoffs.sql ───────────────────────────────────────

-- ============================================================================
-- The Jesus Index — readiness hand sign-offs (migration 0051)
--
-- The five things no database can see (SMTP, backups, branch protection,
-- researcher sign-off, counsel review) were a bullet list in people's heads.
-- Now each is CONFIRMED by an administrator, with who / when / a note, and
-- kept with its history (a revoke never deletes the row). pilot_readiness()
-- returns them as 'hand_checks' plus 'all_signed_off'. 'ready' still means
-- "the database checks pass" — the panel shows both.
--
-- Staff names and dates only. Nothing about any respondent.
-- ============================================================================

create table if not exists public.pilot_signoff_items (
  item          text primary key,
  label         text not null,
  requires_note boolean not null default false,
  ord           int not null
);
alter table public.pilot_signoff_items enable row level security;

insert into public.pilot_signoff_items (item, label, requires_note, ord) values
  ('smtp',       'Custom SMTP connected in Supabase Auth, with the email rate limit raised (docs/AUTH_EMAILS.md)', false, 1),
  ('backups',    'Supabase plan includes restorable backups (and one restore has been rehearsed)', true, 2),
  ('branch',     'main is branch-protected (PR + CI required, no bypass)', false, 3),
  ('researcher', 'Researcher sign-off on the instrument version being fielded', true, 4),
  ('counsel',    'Privacy notice, terms and consent resource reviewed by counsel', true, 5)
on conflict (item) do update set label = excluded.label, requires_note = excluded.requires_note, ord = excluded.ord;

create table if not exists public.pilot_signoffs (
  id            uuid primary key default gen_random_uuid(),
  item          text not null references public.pilot_signoff_items(item),
  confirmed_by  uuid references public.app_users(id) on delete set null,
  confirmed_at  timestamptz not null default now(),
  note          text,
  revoked_by    uuid references public.app_users(id) on delete set null,
  revoked_at    timestamptz,
  revoke_reason text
);
create unique index if not exists pilot_signoffs_one_current
  on public.pilot_signoffs (item) where revoked_at is null;
alter table public.pilot_signoffs enable row level security;
-- No policies: read and written only through the functions below.

create or replace function public.confirm_pilot_item(p_item text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_req boolean;
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can sign off pilot readiness'; end if;
  select requires_note into v_req from pilot_signoff_items where item = p_item;
  if not found then raise exception 'unknown sign-off item "%"', p_item; end if;
  if v_req and nullif(btrim(coalesce(p_note, '')), '') is null then
    raise exception 'this sign-off needs a note (for example a link to the signed document)';
  end if;
  update pilot_signoffs set revoked_at = now(), revoked_by = auth.uid(), revoke_reason = 'superseded'
   where item = p_item and revoked_at is null;
  insert into pilot_signoffs (item, confirmed_by, note) values (p_item, auth.uid(), nullif(btrim(p_note), ''));
  return pilot_readiness();
end $$;

create or replace function public.revoke_pilot_item(p_item text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can change pilot sign-offs'; end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then raise exception 'say why the sign-off is withdrawn'; end if;
  update pilot_signoffs set revoked_at = now(), revoked_by = auth.uid(), revoke_reason = p_reason
   where item = p_item and revoked_at is null;
  return pilot_readiness();
end $$;

revoke all on function public.confirm_pilot_item(text, text) from public, anon;
revoke all on function public.revoke_pilot_item(text, text) from public, anon;
grant execute on function public.confirm_pilot_item(text, text) to authenticated;
grant execute on function public.revoke_pilot_item(text, text) to authenticated;

-- ----------------------------------------------------------------------------
-- pilot_readiness(): 0050's body, plus hand_checks / all_signed_off.
-- ----------------------------------------------------------------------------
create or replace function public.pilot_readiness()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_checks jsonb := '[]'::jsonb;
  v_retention jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_unattested jsonb;
  v_attested jsonb;
  v_versions jsonb;
  v_locked boolean := public.collection_locked();
  v_overdue bigint := public.deidentify_overdue_count();
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can run the readiness check';
  end if;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_unattested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is null;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_attested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is not null;

  select coalesce(jsonb_agg(v.version order by v.created_at desc), '[]'::jsonb) into v_versions
    from instrument_versions v where v.status = 'active';

  v_checks := v_checks
    || jsonb_build_object('check', 'Global view is not published yet',
         'blocking', true,
         'ok', not setting_bool('publish_global_view', false),
         'detail', 'publish_global_view stays false until the live space has crossed the gate.')
    || jsonb_build_object('check', 'Organisations collect once they confirm consent',
         'blocking', false,
         'ok', jsonb_array_length(v_unattested) = 0,
         'detail',
           case when jsonb_array_length(v_attested) = 0 then 'Collecting: none yet. '
                else 'Collecting: ' || (select string_agg(x, ', ') from jsonb_array_elements_text(v_attested) x) || '. ' end
           || case when jsonb_array_length(v_unattested) = 0 then 'Every active organisation has confirmed.'
                   else 'Waiting to confirm (their real links stay closed): '
                        || (select string_agg(x, ', ') from jsonb_array_elements_text(v_unattested) x) || '.' end)
    || jsonb_build_object('check', 'A retention period has been decided',
         'blocking', true,
         'ok', v_retention is not null and jsonb_typeof(v_retention) = 'number',
         'detail', format('De-identified after %s days; kept up to %s months, then folded into totals.',
                          setting_int('respondent_deidentify_after_days', 60),
                          coalesce(v_retention #>> '{}', '—')))
    || jsonb_build_object('check', 'Nothing is past the de-identification window',
         'blocking', true,
         'ok', v_overdue = 0,
         'detail', case when v_overdue = 0 then 'The daily de-identification job is up to date.'
                        else v_overdue || ' live sessions are overdue — run deidentify_stale_sessions() and check the schedule.' end)
    || jsonb_build_object('check', 'Exactly one instrument version is active',
         'blocking', true,
         'ok', jsonb_array_length(v_versions) = 1,
         'detail', 'Active: ' || coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(v_versions) x), 'none') || '. Run npm run db:seed after an instrument change.')
    || jsonb_build_object('check', 'Critical-mass gates are set',
         'blocking', true,
         'ok', setting_int('critical_mass_gate', 0) > 0 and setting_int('country_critical_mass_gate', 0) >= setting_int('critical_mass_gate', 0),
         'detail', format('org/region %s · country %s · smallest group %s',
                          setting_int('critical_mass_gate', 0), setting_int('country_critical_mass_gate', 0), setting_int('min_group_n', 0)))
    || jsonb_build_object('check', 'Collection lock',
         'blocking', false,
         'ok', not v_locked,
         'detail', case when v_locked
                        then 'Locked: the survey runs end to end but nothing is stored. Unlock by migration when you go live (0048).'
                        else 'Unlocked: live answers are being stored.' end);

  return jsonb_build_object(
    'ready', not exists (select 1 from jsonb_array_elements(v_checks) c
                          where coalesce((c->>'blocking')::boolean, true) and not (c->>'ok')::boolean),
    'collection_locked', v_locked,
    'checks', v_checks,
    'data_spaces', data_space_report(),
    -- kept for older clients: the same items as plain strings
    'not_checkable_here', (select jsonb_agg(label order by ord) from pilot_signoff_items),
    'hand_checks', (select jsonb_agg(jsonb_build_object(
                      'item', i.item, 'label', i.label, 'requires_note', i.requires_note,
                      'confirmed', s.confirmed_at is not null,
                      'confirmed_at', s.confirmed_at,
                      'confirmed_by', coalesce(u.full_name, u.email),
                      'note', s.note) order by i.ord)
                    from pilot_signoff_items i
                    left join pilot_signoffs s on s.item = i.item and s.revoked_at is null
                    left join app_users u on u.id = s.confirmed_by),
    'all_signed_off', not exists (select 1 from pilot_signoff_items i
                                   where not exists (select 1 from pilot_signoffs s
                                                      where s.item = i.item and s.revoked_at is null)),
    'checked_at', now()
  );
end;
$$;
grant execute on function public.pilot_readiness() to authenticated;


-- ─── 0052_breakdown_and_completion.sql ─────────────────────────────────

-- ============================================================================
-- The Jesus Index — "who answered" breakdown and survey completion (0052)
--
-- A. DEMOGRAPHIC BREAKDOWN — org_breakdown() / link_breakdown()
--    How an organisation's results differ by who answered, one dimension at
--    a time, without any breakdown becoming a way to find a person:
--      * dimensions are a WHITELIST: age_band, gender, faith_status
--        (the orientation screener), country, language, survey_version.
--        Group values come from the data; labels come from the instrument on
--        the client, so a new age band (31_45 …) appears with no code change.
--      * one dimension at a time. No cross-tabs for organisations.
--      * every group carries n. Scores only where the group clears the floor:
--        min_group_n (rooms: room_min_n); country groups need the place gate
--        (critical_mass_gate) before a country is named.
--      * COMPLEMENTARY SUPPRESSION: if exactly one group is hidden, the next
--        smallest is hidden too — otherwise total minus the visible groups
--        would reveal it. Hidden groups are never NAMED: they fold into one
--        '_hidden' row with no n (naming a hidden country or faith status
--        would itself disclose that someone from it answered).
--      * the follower / non-follower split of a visible group is shown only
--        when both parts clear the floor (or one is zero).
--      * followers' groups get the J12 Index; non-followers' the Exploration
--        Index. Never averaged together (CLAUDE.md #9, 0047).
--    Base = completions, as everywhere since 0047: sessions with at least one
--    scored answer.
--
-- B. SURVEY COMPLETION — org_completion() / link_completion()
--      * started   = live sessions (test links live in test_sessions; demo
--                    orgs only ever see their own; under-13 sessions are
--                    discarded by 0042 and never counted)
--      * completed = sessions.completed (finish_session)
--      * rate      = completed ÷ (completed + unfinished sessions started more
--                    than 48 hours ago) — a phone holding answers offline is
--                    not a drop-out. Shown only when that base clears the floor.
--      * stop points: for unfinished sessions, the last STAGE reached,
--        derived from each item's section + order in the instrument
--        definition (never a key list): age · screener · index ·
--        extras_offer · extras · about_you.
--      * extras opt-in rate: sessions that answered any module/driver/journey
--        item ÷ sessions that reached the extras offer.
--    collab_completion() adds the attention-check pass rate — a data-quality
--    line for researchers only, never shown to organisations.
--
-- Aggregates only. No session id, no row, ever leaves these functions.
-- (Volatile, not stable: they stage rows in on-commit-drop temp tables.)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- A1. The core (no auth). p_link null = the whole organisation.
-- ----------------------------------------------------------------------------
create or replace function public._breakdown_core(
  p_org uuid, p_link uuid, p_dimension text,
  p_start date default null, p_end date default null, p_min int default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_min   int := coalesce(p_min, setting_int('min_group_n', 10));
  v_place int := setting_int('critical_mass_gate', 400);
  v_floor int;
  v_total bigint;
  v_groups jsonb;
begin
  if p_dimension not in ('age_band', 'gender', 'faith_status', 'country', 'language', 'survey_version') then
    raise exception 'unknown breakdown dimension "%"', p_dimension;
  end if;
  v_floor := case when p_dimension = 'country' then greatest(v_place, v_min) else v_min end;

  create temporary table if not exists _bd (
    sid uuid, grp text, branch text, tier text, normalized numeric
  ) on commit drop;
  truncate _bd;

  insert into _bd (sid, grp, branch, tier, normalized)
  select s.id,
         coalesce(nullif(btrim(case p_dimension
           when 'age_band'       then s.age_band
           when 'gender'         then s.gender
           when 'country'        then initcap(lower(btrim(s.country)))
           when 'language'       then s.locale
           when 'survey_version' then s.item_set
           when 'faith_status'   then (select o.raw_value #>> '{}' from responses o
                                        where o.session_id = s.id and o.item_key = 'orientation' limit 1)
         end), ''), '_not_given'),
         r.branch, r.tier, r.normalized
    from sessions s
    join campaigns c on c.id = s.campaign_id
    join responses r on r.session_id = s.id
   where c.org_id = p_org
     and (p_link is null or s.distribution_link_id = p_link)
     and r.normalized is not null
     and (p_start is null or s.created_at::date >= p_start)
     and (p_end   is null or s.created_at::date <= p_end);

  select count(distinct sid) into v_total from _bd;

  with g as (
    select grp,
           count(distinct sid) n,
           count(distinct sid) filter (where branch is distinct from 'unengaged') n_follow,
           count(distinct sid) filter (where branch = 'unengaged') n_explore
      from _bd group by grp
  ),
  ranked as (
    select g.*, (n < v_floor) as below,
           row_number() over (order by n asc, grp) as rk
      from g
  ),
  hidden as (
    -- complementary suppression: one hidden group → hide the next smallest too
    select r.*, r.below or (
             (select count(*) from ranked where below) = 1
             and r.rk = (select min(rk) from ranked where not below)
           ) as suppressed
      from ranked r
  ),
  tiers as (
    select grp, branch_kind, jsonb_object_agg(tier, m) t
      from (select grp,
                   case when branch = 'unengaged' then 'explore' else 'follow' end branch_kind,
                   tier, ngjfi_to_5(avg(normalized)) m
              from _bd group by 1, 2, 3) x
     group by grp, branch_kind
  )
  -- Visible groups are named; hidden ones are NEVER named — they fold into one
  -- '_hidden' row with no n and no score (naming a hidden country or faith
  -- status would itself disclose that someone from it answered).
  select coalesce(jsonb_agg(jsonb_build_object(
           'value',      h.grp,
           'n',          h.n,
           'suppressed', false,
           'share',      case when v_total = 0 then null else round(h.n::numeric / v_total, 3) end,
           -- the follower / non-follower split only when BOTH parts clear the floor
           'following_n',     case when least(h.n_follow, h.n_explore) = 0 or least(h.n_follow, h.n_explore) >= v_floor then h.n_follow end,
           'not_following_n', case when least(h.n_follow, h.n_explore) = 0 or least(h.n_follow, h.n_explore) >= v_floor then h.n_explore end,
           'tiers',  case when h.n_follow >= v_floor then tf.t end,
           'index',  case when h.n_follow >= v_floor then
                       (select round(avg(value::numeric), 1) from jsonb_each_text(tf.t)
                         where key in ('exposure', 'response', 'formation', 'multiplication')) end,
           'exploration_tiers', case when h.n_explore >= v_floor then te.t end,
           'exploration_index', case when h.n_explore >= v_floor then
                       (select round(avg(value::numeric), 1) from jsonb_each_text(te.t)
                         where key in ('exposure', 'response', 'formation', 'multiplication')) end
         ) order by h.n desc, h.grp), '[]'::jsonb)
         || case when exists (select 1 from hidden where suppressed)
                 then jsonb_build_array(jsonb_build_object(
                        'value', '_hidden', 'n', null, 'suppressed', true, 'share', null,
                        'following_n', null, 'not_following_n', null,
                        'tiers', null, 'index', null, 'exploration_tiers', null, 'exploration_index', null))
                 else '[]'::jsonb end
    into v_groups
    from hidden h
    left join tiers tf on tf.grp = h.grp and tf.branch_kind = 'follow'
    left join tiers te on te.grp = h.grp and te.branch_kind = 'explore'
   where not h.suppressed;

  return jsonb_build_object(
    'dimension', p_dimension,
    'total', v_total,
    'min_n', v_floor,
    'scale', 5,
    'groups', v_groups);
end;
$$;
revoke all on function public._breakdown_core(uuid, uuid, text, date, date, int) from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- A2. Entry points — the same membership check as org_dashboard_season /
--     org_link_dashboard (0046).
-- ----------------------------------------------------------------------------
create or replace function public._require_org_member(p_org_slug text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_org uuid;
begin
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null or not (
       exists (select 1 from org_members m where m.org_id = v_org and m.user_id = auth.uid() and m.status = 'active')
       or my_role() = 'admin') then
    raise exception 'not authorised for this organisation';
  end if;
  return v_org;
end $$;
revoke all on function public._require_org_member(text) from public, anon, authenticated;

create or replace function public.org_breakdown(
  p_org_slug text, p_dimension text, p_season_start date default null, p_season_end date default null
) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  return _breakdown_core(_require_org_member(p_org_slug), null, p_dimension, p_season_start, p_season_end, null);
end $$;
grant execute on function public.org_breakdown(text, text, date, date) to authenticated;

create or replace function public.link_breakdown(p_org_slug text, p_link_id uuid, p_dimension text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_member(p_org_slug);
begin
  if not exists (select 1 from distribution_links where id = p_link_id and org_id = v_org) then
    raise exception 'link not found';
  end if;
  return _breakdown_core(v_org, p_link_id, p_dimension, null, null,
                         setting_int('room_min_n', setting_int('min_group_n', 10)));
end $$;
grant execute on function public.link_breakdown(text, uuid, text) to authenticated;

-- ----------------------------------------------------------------------------
-- B1. Completion core (no auth).
-- ----------------------------------------------------------------------------
create or replace function public._completion_core(
  p_org uuid, p_link uuid, p_start date default null, p_end date default null,
  p_min int default null, p_quality boolean default false
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_min int := coalesce(p_min, setting_int('min_group_n', 10));
  v_pending interval := make_interval(hours => setting_int('completion_pending_hours', 48));
  v_started bigint; v_completed bigint; v_base bigint; v_pending_n bigint;
  v_stops jsonb; v_reached bigint; v_opted bigint; v_att jsonb := null;
begin
  create temporary table if not exists _cs (sid uuid, completed boolean, created_at timestamptz, inst uuid) on commit drop;
  truncate _cs;
  insert into _cs
  select s.id, s.completed, s.created_at, c.instrument_version_id
    from sessions s join campaigns c on c.id = s.campaign_id
   where c.org_id = p_org
     and (p_link is null or s.distribution_link_id = p_link)
     and (p_start is null or s.created_at::date >= p_start)
     and (p_end   is null or s.created_at::date <= p_end);

  select count(*), count(*) filter (where completed),
         count(*) filter (where not completed and created_at >= now() - v_pending)
    into v_started, v_completed, v_pending_n from _cs;
  v_base := v_started - v_pending_n;

  -- each answered item's stage, from the instrument definition (section + order)
  create temporary table if not exists _st (sid uuid, stage text, ord int) on commit drop;
  truncate _st;
  -- key → stage, computed once per instrument version in play
  create temporary table if not exists _stagemap (inst uuid, item_key text, stage text, ord int) on commit drop;
  truncate _stagemap;
  insert into _stagemap
  select v.id, it->>'key',
         case
           when it->>'section' in ('module', 'driver', 'journey') then 'extras'
           when it->>'section' = 'index' then 'index'
           when it->>'section' = 'screener' and (it->>'order')::int > b.max_index then 'extras_offer'
           when it->>'section' = 'screener' then 'screener'
           when it->>'section' = 'demographic' and (it->>'order')::int < b.min_screener then 'age'
           else 'about_you'
         end,
         (it->>'order')::int
    from instrument_versions v
    cross join lateral jsonb_array_elements(coalesce(v.definition->'items', '[]'::jsonb)) it
    cross join lateral (
      select coalesce(max((x->>'order')::int) filter (where x->>'section' = 'index'), 0) max_index,
             coalesce(min((x->>'order')::int) filter (where x->>'section' = 'screener'), 0) min_screener
        from jsonb_array_elements(coalesce(v.definition->'items', '[]'::jsonb)) x
    ) b
   where v.id in (select distinct inst from _cs);

  insert into _st
  select cs.sid, m.stage, m.ord
    from _cs cs
    join responses r on r.session_id = cs.sid
    join _stagemap m on m.inst = cs.inst and m.item_key = r.item_key;

  select coalesce(jsonb_object_agg(stage, n), '{}'::jsonb) into v_stops
    from (select coalesce(last.stage, 'not_started') stage, count(*) n
            from _cs cs
            left join lateral (select stage from _st where _st.sid = cs.sid order by ord desc limit 1) last on true
           where not cs.completed and cs.created_at < now() - v_pending
           group by 1) x;

  select count(distinct sid) filter (where stage in ('extras_offer', 'extras', 'about_you')),
         count(distinct sid) filter (where stage = 'extras')
    into v_reached, v_opted from _st;

  if p_quality then
    select jsonb_build_object(
             'checked', count(*),
             'passed',  count(*) filter (where (r.raw_value #>> '{}') = (it->'attention_check'->>'expected')),
             'pass_rate', case when count(*) >= v_min then
               round((count(*) filter (where (r.raw_value #>> '{}') = (it->'attention_check'->>'expected')))::numeric / count(*), 3) end)
      into v_att
      from _cs cs
      join responses r on r.session_id = cs.sid
      join instrument_versions v on v.id = cs.inst
      cross join lateral jsonb_array_elements(coalesce(v.definition->'items', '[]'::jsonb)) it
     where it->>'key' = r.item_key and it ? 'attention_check';
  end if;

  return jsonb_build_object(
    'started', v_started,
    'completed', v_completed,
    'pending', v_pending_n,
    'rate_base', v_base,
    'min_n', v_min,
    'completion_rate', case when v_base >= v_min and v_base > 0 then round(v_completed::numeric / v_base, 3) end,
    'stop_points', case when v_base >= v_min then v_stops end,
    'extras_reached', v_reached,
    'extras_opt_in_rate', case when v_reached >= v_min then round(v_opted::numeric / v_reached, 3) end,
    'attention_check', v_att);
end;
$$;
revoke all on function public._completion_core(uuid, uuid, date, date, int, boolean) from public, anon, authenticated;

insert into public.platform_settings (key, value, note) values
  ('completion_pending_hours', '48'::jsonb,
   'Unfinished sessions younger than this are "pending" (a phone may still be holding answers offline), not drop-outs. Migration 0052.')
on conflict (key) do nothing;

create or replace function public.org_completion(
  p_org_slug text, p_season_start date default null, p_season_end date default null
) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  return _completion_core(_require_org_member(p_org_slug), null, p_season_start, p_season_end, null, false);
end $$;
grant execute on function public.org_completion(text, date, date) to authenticated;

create or replace function public.link_completion(p_org_slug text, p_link_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_member(p_org_slug);
begin
  if not exists (select 1 from distribution_links where id = p_link_id and org_id = v_org) then
    raise exception 'link not found';
  end if;
  return _completion_core(v_org, p_link_id, null, null,
                          setting_int('room_min_n', setting_int('min_group_n', 10)), false);
end $$;
grant execute on function public.link_completion(text, uuid) to authenticated;

-- Collab console: every live organisation, plus the attention-check line.
create or replace function public.collab_completion()
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if my_role() not in ('admin', 'collab') then
    raise exception 'only the Collab can see completion across organisations';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('org', o.short_name, 'name', o.name)
                     || _completion_core(o.id, null, null, null, null, true) order by o.name)
      from organisations o where not o.is_demo and o.status = 'active'), '[]'::jsonb);
end $$;
grant execute on function public.collab_completion() to authenticated;


-- ─── 0053_two_level_consent.sql ────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — two-level consent (migration 0053)
--
-- Decisions (Ulrich, 8 Oct 2026):
--   1. One consent per ORGANISATION — exactly where it lives now (0042).
--   2. One consent per SURVEY SENT — stored, and visible to administrators:
--      which organisations agreed and which not, for what, and when.
--   3. No consent, no participation.
--   4/5. "Why consent?" (src/content/consent/why-consent.ts) is shown with
--      every consent request; each confirmation stores which version.
--
-- A "survey sent" is any link that can collect: the organisation's own link
-- (distribution_link_id null) and every room link (0028). Consent attaches to
-- the link — reprinting a QR needs no new consent; a new room does. Test
-- links (0038) are never live and need none.
--
-- What a survey consent records: the countries it runs in, the age bands it
-- invites (validated against the ACTIVE instrument's age_band options — never
-- hard-coded), whether that includes minors, how parental consent was
-- gathered, an optional ethics reference, and — for countries marked
-- block_until_advice in consent_country_rules — a required local-advice
-- reference. Rows are append-only: a new confirmation supersedes, a revoke
-- keeps the row. Staff names and dates only; nothing about any respondent.
--
-- Enforcement (fails closed, demo organisations exempt as everywhere):
--   * a live session can't be created without a current survey consent for
--     its organisation + link;
--   * a session can't take an age band the survey wasn't consented for;
--   * after a statement-version change, older consents keep collecting for
--     survey_consent_grace_days (14), then stop until reconfirmed.
--
-- consent_country_rules is seeded from src/data/consent-countries.json
-- (tests/consentCountriesSeed.test.ts keeps the two identical). Reference
-- only, never legal advice; change it by PR, like the instrument.
-- ============================================================================

insert into public.platform_settings (key, value, note) values
  ('survey_consent_statement_version', '"2026-10-v1"'::jsonb,
   'Version of the per-survey consent statement (src/lib/consent.ts SURVEY_CONSENT_STATEMENT_VERSION). Bump both together. Migration 0053.'),
  ('survey_consent_statement_since', to_jsonb(now()),
   'When the current survey statement version took effect; consents on an older version keep collecting for survey_consent_grace_days after this. Migration 0053.'),
  ('why_consent_version', '"2026-10-v1"'::jsonb,
   'Version of the "Why consent?" text shown with every consent request (src/content/consent/why-consent.ts). Migration 0053.'),
  ('survey_consent_grace_days', '14'::jsonb,
   'Days a survey consent on an older statement version keeps collecting before it must be reconfirmed. Migration 0053.')
on conflict (key) do nothing;

insert into public.reserved_short_names (name, reason) values
  ('resources', 'site: /resources/consent'), ('our-story', 'site: /our-story')
on conflict (name) do nothing;

-- ----------------------------------------------------------------------------
-- 1. The country reference (public reference data)
-- ----------------------------------------------------------------------------
create table if not exists public.consent_country_rules (
  country_code           text primary key,
  country                text not null,
  care_level             text not null check (care_level in ('standard', 'care', 'high', 'block_until_advice')),
  parental_consent_under int  not null,
  main_law               text not null,
  parental_consent_note  text not null,
  faith_data             text not null,
  ethics_review          text not null,
  data_abroad            text not null,
  summary                text not null,
  reference_version      text not null,
  updated_at             timestamptz not null default now()
);
alter table public.consent_country_rules enable row level security;
drop policy if exists "consent country rules are public reference" on public.consent_country_rules;
create policy "consent country rules are public reference"
  on public.consent_country_rules for select using (true);

insert into public.consent_country_rules
  (country_code, country, care_level, parental_consent_under, main_law, parental_consent_note,
   faith_data, ethics_review, data_abroad, summary, reference_version) values
  ('US', 'United States', 'standard', 13, 'COPPA (FTC); state privacy laws vary', '13 (COPPA)', 'No federal category; some states yes', 'Best practice. An IRB is required only for federally funded research', 'No general limit', 'Standard', '2026-10-v1'),
  ('CA', 'Canada', 'standard', 14, 'PIPEDA (often doesn''t cover non-commercial charities); Quebec Law 25', '14 in Quebec; no fixed federal age', 'Yes in Quebec: express consent', 'Best practice (TCPS 2 binds funded institutions)', 'Quebec: privacy impact assessment first', 'Standard', '2026-10-v1'),
  ('GB', 'United Kingdom', 'standard', 13, 'UK GDPR + DPA 2018, amended 2025 (ICO)', '13 for online services', 'Yes, special category', 'Best practice', 'EU adequate; US via the UK–US data bridge', 'Standard', '2026-10-v1'),
  ('DE', 'Germany', 'standard', 16, 'GDPR + BDSG; churches may use their own regime (KDG, DSG-EKD)', '16 (GDPR default; to confirm)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard; check which church regime applies', '2026-10-v1'),
  ('FR', 'France', 'standard', 15, 'GDPR + Loi Informatique et Libertés (CNIL)', '15, parent and child jointly', 'Yes, special category', 'Best practice', 'As Germany', 'Standard', '2026-10-v1'),
  ('IN', 'India', 'care', 18, 'DPDP Act 2023; core duties from 13 May 2027', '18', 'No separate category', 'Best practice', 'Allowed unless the country is restricted', 'Care: anti-conversion laws in some states', '2026-10-v1'),
  ('ZA', 'South Africa', 'care', 18, 'POPIA (Information Regulator)', '18', 'Yes, special personal information', 'Best practice (NHREC binds health research)', 'Adequate-protection test; may need Regulator authorisation for children''s data', 'Standard+', '2026-10-v1'),
  ('NG', 'Nigeria', 'care', 18, 'NDPA 2023 + GAID 2025 (NDPC)', '18, with age verification', 'Yes', 'Best practice', 'Adequacy, an approved instrument, or informed consent', 'Standard+', '2026-10-v1'),
  ('CN', 'China', 'block_until_advice', 14, 'PIPL 2021 (CAC)', '14', 'Yes, separate consent', 'n/a: state approval governs', 'CAC assessment or contract, plus separate consent', 'Do not run without PRC legal advice', '2026-10-v1'),
  ('ID', 'Indonesia', 'care', 18, 'PDP Law 27/2022; agency not yet operating', '18', 'Religion not listed; children''s data is sensitive', 'Best practice', 'Adequacy, safeguards or consent', 'Care: local advice on religious propagation', '2026-10-v1'),
  ('VN', 'Vietnam', 'high', 18, 'Law 91/2025 on Personal Data + Decree 356 (in force 1 Jan 2026)', '18; parent and child both consent (to confirm)', 'Yes', 'Best practice', 'Transfer impact assessment filed with the Ministry of Public Security', 'High: registered churches only', '2026-10-v1'),
  ('BR', 'Brazil', 'standard', 12, 'LGPD + ECA Digital, 2026 (ANPD)', '12 under LGPD; parental authorisation advised for all under-18s', 'Yes, highlighted consent', 'Not required for anonymous opinion surveys (CNS Res. 510/2016) unless academic', 'Contract clauses, consent or adequacy', 'Standard', '2026-10-v1'),
  ('MX', 'Mexico', 'standard', 18, 'LFPDPPP 2025 (SABG)', '18', 'Yes, express consent', 'Best practice', 'Generally consent; hosting providers often exempt (to confirm)', 'Standard', '2026-10-v1'),
  ('AR', 'Argentina', 'standard', 18, 'Law 25.326 (AAIP); reform pending', '18 (assume)', 'Yes; no one can be compelled to give it', 'Best practice', 'EU adequate; US needs consent or model clauses', 'Standard', '2026-10-v1'),
  ('SA', 'Saudi Arabia', 'block_until_advice', 18, 'PDPL (SDAIA), actively enforced', '18 (assume)', 'Yes', 'Best practice', 'Adequacy or safeguards', 'Very high: proselytising is banned', '2026-10-v1'),
  ('EG', 'Egypt', 'high', 15, 'Law 151/2020 + Executive Regulations, Nov 2025 (PDPC)', '15 (written); 15–17 depends on circumstances', 'Yes; licence needed; all children''s data sensitive', 'Best practice', 'Licence + adequacy + consent', 'High: existing church communities only', '2026-10-v1'),
  ('PK', 'Pakistan', 'block_until_advice', 18, 'No comprehensive law in force; PECA 2016', '18', 'Not under current law', 'National Bioethics Committee if foreign-funded or multi-province', 'No general limit', 'Very high: blasphemy laws; physical-safety risk', '2026-10-v1'),
  ('BD', 'Bangladesh', 'high', 18, 'Personal Data Protection Ordinance 2025 / Act 2026 (status to confirm)', '18', 'Yes, explicit consent', 'Best practice', 'Some data must stay in-country', 'High', '2026-10-v1'),
  ('CD', 'DR Congo', 'care', 18, 'Digital Code 2023; interim regulator ARPTIC', '18 (assume)', 'Yes', 'Best practice', 'Equivalent protection; authorisation regime not yet applied', 'Moderate', '2026-10-v1'),
  ('ET', 'Ethiopia', 'high', 16, 'Proclamation 1321/2024 (Ethiopian Communications Authority)', '16', 'Yes, written consent', 'Best practice', '**Data must be stored in Ethiopia;** sensitive data needs approval to leave', 'High: conflicts with US/EU hosting', '2026-10-v1'),
  ('TZ', 'Tanzania', 'care', 18, 'PDPA 2022 (PDPC, actively enforcing)', '18, prior written consent', 'Yes; children''s data is sensitive', 'Best practice; a COSTECH research permit may apply', 'PDPC permit before transfer', 'Moderate–high', '2026-10-v1')
on conflict (country_code) do update set
  country = excluded.country, care_level = excluded.care_level,
  parental_consent_under = excluded.parental_consent_under, main_law = excluded.main_law,
  parental_consent_note = excluded.parental_consent_note, faith_data = excluded.faith_data,
  ethics_review = excluded.ethics_review, data_abroad = excluded.data_abroad,
  summary = excluded.summary, reference_version = excluded.reference_version, updated_at = now();

-- ----------------------------------------------------------------------------
-- 2. Survey consents (append-only)
-- ----------------------------------------------------------------------------
create table if not exists public.survey_consents (
  id                       uuid primary key default gen_random_uuid(),
  org_id                   uuid not null references public.organisations(id) on delete cascade,
  -- no cascade: a room with consent history can't be deleted out from under
  -- the register (links are deactivated, never deleted; an org delete still
  -- removes both, because this is checked at the end of the statement)
  distribution_link_id     uuid references public.distribution_links(id),
  survey_statement_version text not null,
  why_consent_version      text not null,
  country_codes            text[] not null,
  age_bands                text[] not null,
  includes_minors          boolean not null,
  parental_consent_method  text not null check (parental_consent_method in
                             ('written_form', 'verified_email', 'other_documented', 'not_applicable_adults_only')),
  ethics_reference         text,
  local_advice_reference   text,
  confirmed_by             uuid references public.app_users(id) on delete set null,
  confirmed_at             timestamptz not null default now(),
  revoked_by               uuid references public.app_users(id) on delete set null,
  revoked_at               timestamptz,
  revoke_reason            text
);
comment on table public.survey_consents is
  'One row per consent confirmation for a survey sent (the org''s own link: distribution_link_id null; or a room link). Append-only: superseded and revoked rows stay, with who and when. Staff data only. Migration 0053.';
create unique index if not exists survey_consents_one_current
  on public.survey_consents (org_id, coalesce(distribution_link_id, '00000000-0000-0000-0000-000000000000'::uuid))
  where revoked_at is null;
create index if not exists survey_consents_org_idx on public.survey_consents (org_id, confirmed_at desc);
alter table public.survey_consents enable row level security;
-- No policies: read and written only through the functions below.

-- Organisation level (0042) also records which "Why consent?" text was
-- current when it confirmed — the card shows it above the confirm button.
alter table public.organisations add column if not exists consent_why_version text;
create or replace function public.stamp_org_why_consent_version()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.consent_attested_at is distinct from old.consent_attested_at and new.consent_attested_at is not null then
    new.consent_why_version := (select value #>> '{}' from platform_settings where key = 'why_consent_version');
  end if;
  return new;
end $$;
drop trigger if exists organisations_stamp_why_consent on public.organisations;
create trigger organisations_stamp_why_consent
  before update of consent_attested_at on public.organisations
  for each row execute function public.stamp_org_why_consent_version();

-- ----------------------------------------------------------------------------
-- 3. Helpers
-- ----------------------------------------------------------------------------
-- "13_17" → true; "18_22" → false. Bands are instrument data, never constants.
create or replace function public._band_is_minor(p_band text)
returns boolean language sql immutable as $$
  select coalesce((regexp_match(p_band, '^\d+_(\d+)$'))[1]::int < 18, false);
$$;

-- The active instrument's age bands a survey may invite (options that don't end the survey).
create or replace function public._invitable_age_bands()
returns text[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(o->>'value' order by ord), '{}')
    from instrument_versions v,
         lateral jsonb_array_elements(v.definition->'items') it,
         lateral jsonb_array_elements(coalesce(it->'options', '[]'::jsonb)) with ordinality as x(o, ord)
   where v.status = 'active' and it->>'key' = 'age_band'
     and not coalesce((o->>'ends_survey')::boolean, false);
$$;

create or replace function public._survey_consent_current(p_org uuid, p_link uuid)
returns public.survey_consents language sql stable security definer set search_path = public as $$
  select * from survey_consents
   where org_id = p_org and distribution_link_id is not distinct from p_link and revoked_at is null
   order by confirmed_at desc limit 1;
$$;

-- current · outdated (older statement, still within grace) · expired (older, past grace) · revoked · none
create or replace function public._survey_consent_state(p_org uuid, p_link uuid)
returns text language plpgsql stable security definer set search_path = public as $$
declare
  r survey_consents;
  v_cur text := (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version');
  v_since timestamptz := coalesce((select (value #>> '{}')::timestamptz from platform_settings where key = 'survey_consent_statement_since'), now());
begin
  r := _survey_consent_current(p_org, p_link);
  if r.id is null then
    return case when exists (select 1 from survey_consents where org_id = p_org and distribution_link_id is not distinct from p_link)
                then 'revoked' else 'none' end;
  end if;
  if r.survey_statement_version = v_cur then return 'current'; end if;
  if now() < v_since + make_interval(days => setting_int('survey_consent_grace_days', 14)) then return 'outdated'; end if;
  return 'expired';
end $$;

create or replace function public.survey_consent_ok(p_org uuid, p_link uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select _survey_consent_state(p_org, p_link) in ('current', 'outdated');
$$;

-- Internal only: these read consent rows by org id (ids are public), so no
-- client role may call them; the entry points below check who is asking.
revoke all on function public._invitable_age_bands() from public, anon, authenticated;
revoke all on function public._survey_consent_current(uuid, uuid) from public, anon, authenticated;
revoke all on function public._survey_consent_state(uuid, uuid) from public, anon, authenticated;
revoke all on function public.survey_consent_ok(uuid, uuid) from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. Enforcement — no consent, no participation
-- ----------------------------------------------------------------------------
create or replace function public.refuse_sessions_without_survey_consent()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_demo boolean; r survey_consents;
begin
  select c.org_id, coalesce(o.is_demo, false) into v_org, v_demo
    from campaigns c join organisations o on o.id = c.org_id where c.id = new.campaign_id;
  if v_demo then return new; end if;
  if not survey_consent_ok(v_org, new.distribution_link_id) then
    raise exception 'this survey has not been confirmed for consent and is not collecting responses';
  end if;
  if new.age_band is not null then
    r := _survey_consent_current(v_org, new.distribution_link_id);
    if not (new.age_band = any (r.age_bands)) then
      raise exception 'this survey is not open to this age group';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists sessions_refuse_without_survey_consent on public.sessions;
create trigger sessions_refuse_without_survey_consent
  before insert on public.sessions
  for each row execute function public.refuse_sessions_without_survey_consent();

create or replace function public.refuse_unconsented_age_band()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_demo boolean; r survey_consents;
begin
  if new.age_band is null or new.age_band is not distinct from old.age_band then return new; end if;
  select c.org_id, coalesce(o.is_demo, false) into v_org, v_demo
    from campaigns c join organisations o on o.id = c.org_id where c.id = new.campaign_id;
  if v_demo then return new; end if;
  r := _survey_consent_current(v_org, new.distribution_link_id);
  if r.id is null or not (new.age_band = any (r.age_bands)) then
    raise exception 'this survey is not open to this age group';
  end if;
  return new;
end $$;

drop trigger if exists sessions_refuse_unconsented_age_band on public.sessions;
create trigger sessions_refuse_unconsented_age_band
  before update of age_band on public.sessions
  for each row execute function public.refuse_unconsented_age_band();

-- ----------------------------------------------------------------------------
-- 5. Confirm / revoke (organisation admins; platform admins on their behalf)
-- ----------------------------------------------------------------------------
create or replace function public._org_admin_authority(p_org uuid)
returns text language sql stable security definer set search_path = public as $$
  select case
    when exists (select 1 from org_members m where m.org_id = p_org and m.user_id = auth.uid()
                  and m.status = 'active' and m.role = 'org_admin') then 'own_organisation'
    when my_role() = 'admin' then 'administrator'
  end;
$$;
revoke all on function public._org_admin_authority(uuid) from public, anon, authenticated;

create or replace function public.survey_consent_status(p_org_slug text, p_link_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _require_org_member(p_org_slug); r survey_consents;
begin
  r := _survey_consent_current(v_org, p_link_id);
  return jsonb_build_object(
    'link_id', p_link_id,
    'state', _survey_consent_state(v_org, p_link_id),
    'confirmed_at', r.confirmed_at,
    'confirmed_by', (select coalesce(full_name, email) from app_users where id = r.confirmed_by),
    'country_codes', to_jsonb(r.country_codes),
    'age_bands', to_jsonb(r.age_bands),
    'includes_minors', r.includes_minors,
    'parental_consent_method', r.parental_consent_method,
    'ethics_reference', r.ethics_reference,
    'local_advice_reference', r.local_advice_reference,
    'statement_version', r.survey_statement_version,
    'why_consent_version', r.why_consent_version);
end $$;
grant execute on function public.survey_consent_status(text, uuid) to authenticated;

create or replace function public.confirm_survey_consent(
  p_org_slug text,
  p_link_id uuid,
  p_country_codes text[],
  p_age_bands text[],
  p_parental_consent_method text,
  p_ethics_reference text,
  p_local_advice_reference text,
  p_statement_version text,
  p_why_consent_version text
) returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype;
  v_auth text;
  v_bands text[] := _invitable_age_bands();
  v_minors boolean;
  v_blocked text[];
  v_unknown text[];
  v_org_current text := (select value #>> '{}' from platform_settings where key = 'consent_statement_version');
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select * into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if not found then raise exception 'organisation not found'; end if;
  v_auth := _org_admin_authority(v_org.id);
  if v_auth is null then raise exception 'only an organisation admin can confirm consent for a survey'; end if;

  if v_org.consent_attested_at is null or v_org.consent_statement_version is distinct from v_org_current then
    raise exception 'confirm consent for your organisation first (Survey settings → Consent)';
  end if;
  if p_statement_version is distinct from (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version')
     or p_why_consent_version is distinct from (select value #>> '{}' from platform_settings where key = 'why_consent_version') then
    raise exception 'the consent text has changed — reload the page and read the current version';
  end if;
  if p_link_id is not null and not exists (select 1 from distribution_links where id = p_link_id and org_id = v_org.id) then
    raise exception 'link not found';
  end if;
  if p_link_id is not null and exists (select 1 from distribution_links where id = p_link_id and is_test) then
    raise exception 'test links never collect real answers and need no consent';
  end if;

  if coalesce(array_length(p_country_codes, 1), 0) = 0 then raise exception 'say which countries this survey runs in'; end if;
  select array_agg(c) into v_unknown from unnest(p_country_codes) c
   where c !~ '^OTHER:.{2,}$' and not exists (select 1 from consent_country_rules r where r.country_code = c);
  if v_unknown is not null then raise exception 'unknown country code(s): %', array_to_string(v_unknown, ', '); end if;
  select array_agg(r.country) into v_blocked from consent_country_rules r
   where r.country_code = any (p_country_codes) and r.care_level = 'block_until_advice';
  if v_blocked is not null and nullif(btrim(coalesce(p_local_advice_reference, '')), '') is null then
    raise exception 'record the local legal advice you have taken for: %', array_to_string(v_blocked, ', ');
  end if;

  if coalesce(array_length(p_age_bands, 1), 0) = 0 then raise exception 'say which age groups this survey invites'; end if;
  if exists (select 1 from unnest(p_age_bands) b where not (b = any (v_bands))) then
    raise exception 'age groups must be among: %', array_to_string(v_bands, ', ');
  end if;
  v_minors := exists (select 1 from unnest(p_age_bands) b where _band_is_minor(b));
  if v_minors and p_parental_consent_method = 'not_applicable_adults_only' then
    raise exception 'this survey invites under-18s: say how parental consent was gathered';
  end if;
  if not v_minors and p_parental_consent_method is distinct from 'not_applicable_adults_only' then
    p_parental_consent_method := 'not_applicable_adults_only';
  end if;

  update survey_consents set revoked_at = now(), revoked_by = auth.uid(), revoke_reason = 'superseded'
   where org_id = v_org.id and distribution_link_id is not distinct from p_link_id and revoked_at is null;

  insert into survey_consents (org_id, distribution_link_id, survey_statement_version, why_consent_version,
                               country_codes, age_bands, includes_minors, parental_consent_method,
                               ethics_reference, local_advice_reference, confirmed_by)
  values (v_org.id, p_link_id, p_statement_version, p_why_consent_version, p_country_codes, p_age_bands, v_minors,
          p_parental_consent_method, nullif(btrim(p_ethics_reference), ''), nullif(btrim(p_local_advice_reference), ''), auth.uid());

  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org.id, v_auth, 'confirm_survey_consent',
          jsonb_build_object('link_id', p_link_id, 'countries', p_country_codes, 'age_bands', p_age_bands,
                             'statement_version', p_statement_version, 'why_consent_version', p_why_consent_version));

  return survey_consent_status(p_org_slug, p_link_id);
end $$;
revoke all on function public.confirm_survey_consent(text, uuid, text[], text[], text, text, text, text, text) from public, anon;
grant execute on function public.confirm_survey_consent(text, uuid, text[], text[], text, text, text, text, text) to authenticated;

create or replace function public.revoke_survey_consent(p_org_slug text, p_link_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_auth text;
begin
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'organisation not found'; end if;
  v_auth := _org_admin_authority(v_org);
  if v_auth is null then raise exception 'only an organisation admin can withdraw consent for a survey'; end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then raise exception 'say why consent is withdrawn'; end if;
  update survey_consents set revoked_at = now(), revoked_by = auth.uid(), revoke_reason = p_reason
   where org_id = v_org and distribution_link_id is not distinct from p_link_id and revoked_at is null;
  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org, v_auth, 'revoke_survey_consent', jsonb_build_object('link_id', p_link_id, 'reason', p_reason));
  return survey_consent_status(p_org_slug, p_link_id);
end $$;
revoke all on function public.revoke_survey_consent(text, uuid, text) from public, anon;
grant execute on function public.revoke_survey_consent(text, uuid, text) to authenticated;

-- Every survey an organisation can send, with its consent state (dashboard).
create or replace function public.org_survey_consents(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _require_org_member(p_org_slug);
begin
  return jsonb_build_object(
    'org_attested', (select consent_attested_at is not null from organisations where id = v_org),
    -- only an org admin (or a platform admin) can confirm; the UI hides the button otherwise
    'can_confirm', _org_admin_authority(v_org) is not null,
    'surveys', (
      select jsonb_agg(survey_consent_status(p_org_slug, x.id) || jsonb_build_object('name', x.name) order by x.ord, x.name)
        from (select null::uuid id, 'Your survey'::text name, 0 ord
              union all
              select l.id, l.name, 1 from distribution_links l where l.org_id = v_org and not l.is_test) x));
end $$;
grant execute on function public.org_survey_consents(text) to authenticated;

-- What the respondent's phone may know: is this survey open, and to which
-- age bands. No staff names, no dates.
create or replace function public.survey_consent_public(p_org_slug text, p_link_slug text default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype; v_link uuid; r survey_consents;
begin
  select * into v_org from organisations where short_name = p_org_slug or slug = p_org_slug limit 1;
  if not found then return jsonb_build_object('open', false); end if;
  if coalesce(v_org.is_demo, false) then return jsonb_build_object('open', true, 'age_bands', null); end if;
  if p_link_slug is not null then
    select id into v_link from distribution_links where org_id = v_org.id and slug = p_link_slug;
    if v_link is null then return jsonb_build_object('open', false); end if;
  end if;
  if v_org.consent_attested_at is null or not survey_consent_ok(v_org.id, v_link) then
    return jsonb_build_object('open', false);
  end if;
  r := _survey_consent_current(v_org.id, v_link);
  return jsonb_build_object('open', true, 'age_bands', to_jsonb(r.age_bands));
end $$;
grant execute on function public.survey_consent_public(text, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 6. The admin consent register
-- ----------------------------------------------------------------------------
create or replace function public.admin_consent_register()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_cur text := (select value #>> '{}' from platform_settings where key = 'consent_statement_version');
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can see the consent register'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'org_id', o.id, 'short_name', o.short_name, 'name', o.name, 'country', o.country, 'status', o.status,
      'org_consent', jsonb_build_object(
        'attested', o.consent_attested_at is not null,
        'attested_at', o.consent_attested_at,
        'attested_by', (select coalesce(full_name, email) from app_users where id = o.consent_attested_by),
        'statement_version', o.consent_statement_version,
        'why_consent_version', o.consent_why_version,
        'current', o.consent_statement_version is not distinct from v_cur),
      'surveys', (
        select coalesce(jsonb_agg(jsonb_build_object(
          'link_id', x.id, 'name', x.name,
          'state', _survey_consent_state(o.id, x.id),
          'history', (select coalesce(jsonb_agg(jsonb_build_object(
                        'confirmed_at', s.confirmed_at,
                        'confirmed_by', (select coalesce(full_name, email) from app_users where id = s.confirmed_by),
                        'countries', to_jsonb(s.country_codes), 'age_bands', to_jsonb(s.age_bands),
                        'includes_minors', s.includes_minors, 'method', s.parental_consent_method,
                        'ethics_reference', s.ethics_reference, 'local_advice_reference', s.local_advice_reference,
                        'statement_version', s.survey_statement_version, 'why_consent_version', s.why_consent_version,
                        'revoked_at', s.revoked_at,
                        'revoked_by', (select coalesce(full_name, email) from app_users where id = s.revoked_by),
                        'revoke_reason', s.revoke_reason) order by s.confirmed_at desc), '[]'::jsonb)
                      from survey_consents s
                     where s.org_id = o.id and s.distribution_link_id is not distinct from x.id)
        ) order by x.ord, x.name), '[]'::jsonb)
        from (select null::uuid id, 'Organisation link'::text name, 0 ord
              union all
              select l.id, l.name, 1 from distribution_links l where l.org_id = o.id and not l.is_test) x)
    ) order by o.name)
    from organisations o where not o.is_demo), '[]'::jsonb);
end $$;
grant execute on function public.admin_consent_register() to authenticated;

-- ----------------------------------------------------------------------------
-- 7. Readiness: 0051's body plus one NON-blocking line — which organisations
--    have confirmed consent but not yet for their own survey link.
-- ----------------------------------------------------------------------------
create or replace function public.pilot_readiness()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_checks jsonb := '[]'::jsonb;
  v_retention jsonb := (select value from platform_settings where key = 'respondent_retention_months');
  v_unattested jsonb;
  v_attested jsonb;
  v_versions jsonb;
  v_locked boolean := public.collection_locked();
  v_overdue bigint := public.deidentify_overdue_count();
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can run the readiness check';
  end if;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_unattested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is null;

  select coalesce(jsonb_agg(o.short_name order by o.short_name), '[]'::jsonb) into v_attested
    from organisations o
   where not o.is_demo and o.status = 'active' and o.consent_attested_at is not null;

  select coalesce(jsonb_agg(v.version order by v.created_at desc), '[]'::jsonb) into v_versions
    from instrument_versions v where v.status = 'active';

  v_checks := v_checks
    || jsonb_build_object('check', 'Global view is not published yet',
         'blocking', true,
         'ok', not setting_bool('publish_global_view', false),
         'detail', 'publish_global_view stays false until the live space has crossed the gate.')
    || jsonb_build_object('check', 'Organisations collect once they confirm consent',
         'blocking', false,
         'ok', jsonb_array_length(v_unattested) = 0,
         'detail',
           case when jsonb_array_length(v_attested) = 0 then 'Collecting: none yet. '
                else 'Collecting: ' || (select string_agg(x, ', ') from jsonb_array_elements_text(v_attested) x) || '. ' end
           || case when jsonb_array_length(v_unattested) = 0 then 'Every active organisation has confirmed.'
                   else 'Waiting to confirm (their real links stay closed): '
                        || (select string_agg(x, ', ') from jsonb_array_elements_text(v_unattested) x) || '.' end)
    || jsonb_build_object('check', 'Each survey sent has its own consent',
         'blocking', false,
         'ok', not exists (select 1 from organisations o
                            where not o.is_demo and o.status = 'active' and o.consent_attested_at is not null
                              and not survey_consent_ok(o.id, null)),
         'detail', coalesce((
           select 'Organisations whose own link still needs survey consent (it stays closed until then): '
                  || string_agg(o.short_name, ', ' order by o.short_name) || '.'
             from organisations o
            where not o.is_demo and o.status = 'active' and o.consent_attested_at is not null
              and not survey_consent_ok(o.id, null)),
           'Every consented organisation has confirmed consent for its own link (rooms are confirmed one by one).'))
    || jsonb_build_object('check', 'A retention period has been decided',
         'blocking', true,
         'ok', v_retention is not null and jsonb_typeof(v_retention) = 'number',
         'detail', format('De-identified after %s days; kept up to %s months, then folded into totals.',
                          setting_int('respondent_deidentify_after_days', 60),
                          coalesce(v_retention #>> '{}', '—')))
    || jsonb_build_object('check', 'Nothing is past the de-identification window',
         'blocking', true,
         'ok', v_overdue = 0,
         'detail', case when v_overdue = 0 then 'The daily de-identification job is up to date.'
                        else v_overdue || ' live sessions are overdue — run deidentify_stale_sessions() and check the schedule.' end)
    || jsonb_build_object('check', 'Exactly one instrument version is active',
         'blocking', true,
         'ok', jsonb_array_length(v_versions) = 1,
         'detail', 'Active: ' || coalesce((select string_agg(x, ', ') from jsonb_array_elements_text(v_versions) x), 'none') || '. Run npm run db:seed after an instrument change.')
    || jsonb_build_object('check', 'Critical-mass gates are set',
         'blocking', true,
         'ok', setting_int('critical_mass_gate', 0) > 0 and setting_int('country_critical_mass_gate', 0) >= setting_int('critical_mass_gate', 0),
         'detail', format('org/region %s · country %s · smallest group %s',
                          setting_int('critical_mass_gate', 0), setting_int('country_critical_mass_gate', 0), setting_int('min_group_n', 0)))
    || jsonb_build_object('check', 'Collection lock',
         'blocking', false,
         'ok', not v_locked,
         'detail', case when v_locked
                        then 'Locked: the survey runs end to end but nothing is stored. Unlock by migration when you go live (0048).'
                        else 'Unlocked: live answers are being stored.' end);

  return jsonb_build_object(
    'ready', not exists (select 1 from jsonb_array_elements(v_checks) c
                          where coalesce((c->>'blocking')::boolean, true) and not (c->>'ok')::boolean),
    'collection_locked', v_locked,
    'checks', v_checks,
    'data_spaces', data_space_report(),
    -- kept for older clients: the same items as plain strings
    'not_checkable_here', (select jsonb_agg(label order by ord) from pilot_signoff_items),
    'hand_checks', (select jsonb_agg(jsonb_build_object(
                      'item', i.item, 'label', i.label, 'requires_note', i.requires_note,
                      'confirmed', s.confirmed_at is not null,
                      'confirmed_at', s.confirmed_at,
                      'confirmed_by', coalesce(u.full_name, u.email),
                      'note', s.note) order by i.ord)
                    from pilot_signoff_items i
                    left join pilot_signoffs s on s.item = i.item and s.revoked_at is null
                    left join app_users u on u.id = s.confirmed_by),
    'all_signed_off', not exists (select 1 from pilot_signoff_items i
                                   where not exists (select 1 from pilot_signoffs s
                                                      where s.item = i.item and s.revoked_at is null)),
    'checked_at', now()
  );
end;
$$;
grant execute on function public.pilot_readiness() to authenticated;


-- ─── 0054_dashboard_panels_and_survey_messages.sql ─────────────────────

-- 0054 · Dashboard panels an organisation chooses, and a welcome and closing
--        message for each survey (distribution link).
--
-- 1. organisations.dashboard_panels — { key: boolean } for "Edit your dashboard
--    → Your dashboard" (src/lib/dashboardPanels.ts). Missing key = shown.
--    Display only: it never changes what is collected, scored or gated.
--    Read by any active member; changed by an organisation admin.
--
-- 2. distribution_links.welcome_message / closing_message — each survey's own
--    first and last screen. Empty = the organisation's own message, else the
--    standard text. Written by the organisation's own staff, shown to
--    respondents; never holds anything about a respondent.
--
-- Additive only. No existing row changes meaning; every function keeps its
-- signature, so older clients keep working.

alter table public.organisations
  add column if not exists dashboard_panels jsonb;

alter table public.organisations
  drop constraint if exists organisations_dashboard_panels_object;
alter table public.organisations
  add constraint organisations_dashboard_panels_object
  check (dashboard_panels is null or jsonb_typeof(dashboard_panels) = 'object');

alter table public.distribution_links
  add column if not exists welcome_message text,
  add column if not exists closing_message text;

alter table public.distribution_links
  drop constraint if exists distribution_links_message_length;
alter table public.distribution_links
  add constraint distribution_links_message_length
  check (coalesce(length(welcome_message), 0) <= 600 and coalesce(length(closing_message), 0) <= 600);


-- 1a. Read: any active member of the organisation (or a platform admin / Collab).
create or replace function public.org_dashboard_panels(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if auth.uid() is null or (
    not exists (select 1 from org_members m where m.org_id = v_org.id and m.user_id = auth.uid() and m.status = 'active')
    and my_role() not in ('admin', 'collab')
  ) then
    raise exception 'not authorised for this organisation';
  end if;
  return jsonb_build_object(
    'panels', coalesce(v_org.dashboard_panels, '{}'::jsonb),
    'can_edit', exists (select 1 from org_members m where m.org_id = v_org.id and m.user_id = auth.uid() and m.status = 'active' and m.role = 'org_admin')
  );
end;
$$;
grant execute on function public.org_dashboard_panels(text) to authenticated;


-- 1b. Write: organisation admin only. Booleans only, known shape only.
create or replace function public.org_set_dashboard_panels(p_org_slug text, p_panels jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid := _require_org_admin(p_org_slug); v_bad text;
begin
  if p_panels is null or jsonb_typeof(p_panels) <> 'object' then
    raise exception 'panels must be an object of on/off choices';
  end if;
  select k into v_bad from jsonb_each(p_panels) as e(k, v)
   where jsonb_typeof(v) <> 'boolean' or k !~ '^[a-z_]{1,40}$' limit 1;
  if v_bad is not null then raise exception 'not an on/off choice: %', v_bad; end if;

  update organisations set dashboard_panels = p_panels where id = v_org;
  return jsonb_build_object('ok', true);
end;
$$;
grant execute on function public.org_set_dashboard_panels(text, jsonb) to authenticated;


-- 2a. Write a survey's messages: the same people who can make or rename it
--     (any active member, as upsert_distribution_link, 0044).
create or replace function public.set_distribution_link_messages(
  p_org_slug text, p_link_id uuid, p_welcome text, p_closing text
) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_id uuid;
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;
  if v_uid is null or not exists (
    select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active'
  ) then
    raise exception 'not authorised for this organisation';
  end if;
  if length(coalesce(p_welcome, '')) > 600 or length(coalesce(p_closing, '')) > 600 then
    raise exception 'messages must be 600 characters or fewer';
  end if;

  update distribution_links
     set welcome_message = nullif(btrim(p_welcome), ''),
         closing_message = nullif(btrim(p_closing), '')
   where id = p_link_id and org_id = v_org.id
  returning id into v_id;
  if v_id is null then raise exception 'link not found'; end if;
  return jsonb_build_object('id', v_id);
end;
$$;
grant execute on function public.set_distribution_link_messages(text, uuid, text, text) to authenticated;


-- 2b. resolve_distribution_link(): + the survey's messages (0044 body otherwise).
create or replace function public.resolve_distribution_link(p_org_slug text, p_link_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_org_id uuid; v_link record; v_now timestamptz := now();
begin
  select id into v_org_id from organisations where slug = p_org_slug;
  if v_org_id is null then raise exception 'organisation not found'; end if;

  select * into v_link from distribution_links where org_id = v_org_id and slug = p_link_slug;
  if not found then raise exception 'link not found'; end if;

  return jsonb_build_object(
    'name', v_link.name,
    'audience', 'community',
    'item_set', v_link.item_set,
    'active_from', v_link.active_from,
    'active_to', v_link.active_to,
    'is_open', (v_link.active_from is null or v_link.active_from <= v_now)
           and (v_link.active_to   is null or v_link.active_to   >= v_now),
    'is_test', coalesce(v_link.is_test, false),
    'welcome_message', v_link.welcome_message,
    'closing_message', v_link.closing_message
  );
end;
$$;
grant execute on function public.resolve_distribution_link(text, text) to anon, authenticated;


-- 2c. org_distribution_links(): + the survey's messages (0044 body otherwise,
--     incl. its place floor).
create or replace function public.org_distribution_links(p_org_slug text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_org public.organisations%rowtype; v_now timestamptz := now();
begin
  select * into v_org from organisations where slug = p_org_slug;
  if not found then raise exception 'org not found'; end if;

  if v_uid is null or (
    not exists (select 1 from org_members m where m.org_id = v_org.id and m.user_id = v_uid and m.status = 'active')
    and my_role() not in ('admin', 'collab')
  ) then
    raise exception 'not authorised for this organisation';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id,
      'name', l.name,
      'slug', l.slug,
      'audience', 'community',
      'item_set', l.item_set,
      'active_from', l.active_from,
      'active_to', l.active_to,
      'welcome_message', l.welcome_message,
      'closing_message', l.closing_message,
      'status', case
        when l.active_from is not null and l.active_from > v_now then 'scheduled'
        when l.active_to   is not null and l.active_to   < v_now then 'ended'
        else 'active'
      end,
      'n', coalesce(cnt.n, 0),
      'places', coalesce(places.list, '[]'::jsonb),
      'places_total', coalesce(places.total, 0)
    ) order by l.created_at desc)
    from distribution_links l
    left join (
      select s.distribution_link_id, count(*) n
      from sessions s
      where s.distribution_link_id is not null and s.completed
      group by s.distribution_link_id
    ) cnt on cnt.distribution_link_id = l.id
    left join lateral (
      select
        jsonb_agg(numbered.place order by numbered.place) filter (where numbered.rn <= 8) as list,
        max(numbered.rn) as total
      from (
        select distinct_places.place, row_number() over (order by distinct_places.place) as rn
        from (
          select trim(both ', ' from coalesce(s.city, '') ||
                      case when s.city is not null and s.country is not null then ', ' else '' end ||
                      coalesce(s.country, '')) as place
          from sessions s
          where s.distribution_link_id = l.id and s.completed and (s.city is not null or s.country is not null)
          group by 1
          having count(*) >= setting_int('min_group_n', 10)
        ) distinct_places
      ) numbered
    ) places on true
    where l.org_id = v_org.id
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.org_distribution_links(text) to authenticated;


-- ─── 0055_setup_call_follow_up.sql ─────────────────────────────────────

-- 0055 · The 30-minute setup call — tracked, and followed up.
--
-- Before this: "Would you join a 30-minute setup call?" offered Yes / Maybe /
-- No, but the column was a boolean, so "Maybe" was stored as nothing; and the
-- request only showed in the admin queue until the application was turned
-- into an organisation, then disappeared — nobody could see who still needed
-- a call.
--
-- Now:
--   waitlist_contacts.setup_call             'yes' | 'maybe' | 'no' (null = not answered)
--   waitlist_contacts.setup_call_emailed_at  when an administrator followed up
--   waitlist_contacts.setup_call_emailed_by  who did
--   admin_setup_calls()                      every yes / maybe, whatever the
--                                            application's status, newest first
--   admin_mark_setup_call(id, emailed)       tick it off (or undo)
--
-- waitlist_qualify() now takes 'setup_call' (and still accepts the old
-- 'wants_setup_call' boolean from cached pages). wants_setup_call is kept in
-- step (true only for 'yes') so the priority score and older readers agree.
-- The join form no longer asks how discipleship is measured, what decision the
-- score would change, or whether the organisation is in the Collab; those
-- columns stay (existing answers are kept) and are simply no longer written.
--
-- Adult staff contact details only — never joined to respondents.

alter table public.waitlist_contacts
  add column if not exists setup_call text,
  add column if not exists setup_call_emailed_at timestamptz,
  add column if not exists setup_call_emailed_by uuid references auth.users(id) on delete set null;

alter table public.waitlist_contacts drop constraint if exists waitlist_contacts_setup_call_check;
alter table public.waitlist_contacts
  add constraint waitlist_contacts_setup_call_check check (setup_call is null or setup_call in ('yes', 'maybe', 'no'));

update public.waitlist_contacts
   set setup_call = case when wants_setup_call then 'yes' else 'no' end
 where setup_call is null and wants_setup_call is not null;


create or replace function public.waitlist_qualify(
  p_email text, p_payload jsonb
) returns void
language plpgsql security definer set search_path = public as $$
declare v_email citext; v_countries text[]; v_primary text; v_score int := 0; v_peers int; v_call text;
begin
  v_email := lower(btrim(p_email))::citext;
  if not exists (select 1 from waitlist_contacts w where w.email = v_email) then
    raise exception 'not on the list yet';
  end if;

  v_call := lower(nullif(btrim(coalesce(
              p_payload->>'setup_call',
              case (p_payload->>'wants_setup_call') when 'true' then 'yes' when 'false' then 'no' end
            , '')), ''));
  if v_call is not null and v_call not in ('yes', 'maybe', 'no') then v_call := null; end if;

  select array(select left(btrim(x), 80) from jsonb_array_elements_text(
           coalesce(p_payload->'countries', '[]'::jsonb)) x where btrim(x) <> '')
    into v_countries;
  v_primary := v_countries[1];

  update waitlist_contacts w set
    countries           = nullif(v_countries, '{}'),
    primary_country     = v_primary,
    reach_band          = left(nullif(btrim(p_payload->>'reach_band'), ''), 40),
    languages           = nullif(array(select left(btrim(x), 60)
                            from jsonb_array_elements_text(coalesce(p_payload->'languages','[]'::jsonb)) x
                            where btrim(x) <> ''), '{}'),
    -- Retired questions: an answer is kept if one is sent, never wiped if not.
    measures_today      = coalesce(left(nullif(btrim(p_payload->>'measures_today'), ''), 2000), w.measures_today),
    decision_it_changes = coalesce(left(nullif(btrim(p_payload->>'decision_it_changes'), ''), 2000), w.decision_it_changes),
    is_collab_member    = coalesce((p_payload->>'is_collab_member')::boolean, w.is_collab_member),
    setup_call          = v_call,
    wants_setup_call    = case v_call when 'yes' then true when 'no' then false when 'maybe' then false else null end,
    status              = case when w.status = 'new' then 'qualified' else w.status end,
    updated_at          = now()
  where w.email = v_email;

  -- Priority orders cluster assembly (weights as in 0008, legible on purpose).
  select count(*) into v_peers
    from waitlist_contacts w
   where v_primary is not null and w.primary_country = v_primary and w.email <> v_email;

  select coalesce(
    (case when v_peers >= 3 then 40 else 0 end)
  + 25
  + (case when v_call = 'yes' then 20 when v_call = 'maybe' then 10 else 0 end)
  + (case when (select is_collab_member from waitlist_contacts where email = v_email) then 15 else 0 end)
  + (case when p_payload->>'reach_band' in ('500–2,000','2,000–10,000','10,000+') then 10 else 0 end)
  + 5 * (select count(*) from waitlist_contacts r
          where r.referred_by = (select id from waitlist_contacts where email = v_email))
  , 0) into v_score;

  update waitlist_contacts set priority_score = v_score where email = v_email;
end;
$$;
grant execute on function public.waitlist_qualify(text, jsonb) to anon, authenticated;


create or replace function public.admin_setup_calls()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can see setup calls'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', w.id, 'email', w.email, 'org_name', w.org_name, 'role', w.role,
      'country', w.primary_country, 'reach_band', w.reach_band, 'languages', w.languages,
      'setup_call', w.setup_call, 'status', w.status, 'created_at', w.created_at,
      'emailed_at', w.setup_call_emailed_at,
      'emailed_by', (select u.email from app_users u where u.id = w.setup_call_emailed_by)
    ) order by (w.setup_call_emailed_at is not null), (w.setup_call = 'maybe'), w.created_at desc)
    from waitlist_contacts w
    where w.setup_call in ('yes', 'maybe') and w.status not in ('declined', 'bounced')
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.admin_setup_calls() to authenticated;


create or replace function public.admin_mark_setup_call(p_id uuid, p_emailed boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then raise exception 'only an administrator can follow up setup calls'; end if;
  update waitlist_contacts
     set setup_call_emailed_at = case when p_emailed then now() else null end,
         setup_call_emailed_by = case when p_emailed then auth.uid() else null end,
         updated_at = now()
   where id = p_id;
  if not found then raise exception 'not found'; end if;
  return jsonb_build_object('ok', true);
end;
$$;
grant execute on function public.admin_mark_setup_call(uuid, boolean) to authenticated;


-- ─── 0056_dashboard_tour_and_admin_comms.sql ───────────────────────────

-- ============================================================================
-- The Jesus Index — first-visit dashboard walkthrough + Collab comms to
-- Org Administrators (migration 0056)
--
--   1. org_members.tour_state / tour_completed_at
--        The step-by-step walkthrough an organisation member sees the first
--        time they open their dashboard. Kept per person per organisation, so
--        it shows once on any device and a Coordinator added later gets their
--        own first visit.
--        my_dashboard_tour(slug) · mark_dashboard_tour(slug, 'done'|'skipped')
--
--   2. comms_templates — the emails the Collab sends Org Administrators.
--        'sequence' templates are the onboarding steps, in order; 'update'
--        templates are one-off announcements. Editable from the console
--        (Administrator → E · Comms), seeded here with the six steps.
--
--   3. comms_sends — what was sent, to whom, for which organisation, by whom.
--        It is what the sequence board reads to show each person's NEXT step.
--
--   4. Admin-only functions (every one checks my_role() = 'admin' first):
--        admin_comms_templates() · admin_comms_save_template(...) ·
--        admin_comms_delete_template(key) · admin_comms_recipients(...) ·
--        admin_comms_log(rows) · admin_comms_history(limit) ·
--        admin_comms_set_name(email, name)
--
-- The audience is never a stored list: admin_comms_recipients() reads the
-- Org Administrators that exist at the moment of sending (active members with
-- role 'org_admin', plus outstanding 'org_admin' invitations), so everyone
-- added since the last send is included automatically.
--
-- Everything here is about ADULT STAFF of organisations (a work email, an
-- optional name, the organisation they run). Nothing touches respondents,
-- sessions or responses, and no function here returns a single number about
-- anyone's results. The email itself is sent by the server route
-- /api/admin/comms (Resend), which calls these functions AS the signed-in
-- administrator — no service-role key is involved.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. The first-visit walkthrough.
-- ----------------------------------------------------------------------------
alter table public.org_members
  add column if not exists tour_state text,
  add column if not exists tour_completed_at timestamptz;

alter table public.org_members drop constraint if exists org_members_tour_state_check;
alter table public.org_members
  add constraint org_members_tour_state_check check (tour_state is null or tour_state in ('done', 'skipped'));

comment on column public.org_members.tour_state is
  'First-visit dashboard walkthrough: null = not seen yet (show it), done = finished, skipped = closed early. Replayable any time from the dashboard (?tour=1).';

-- Should this person see the walkthrough on this organisation's dashboard?
-- Members only: an administrator stepping into someone else's dashboard is
-- not "activating" it, so they are never shown it automatically.
create or replace function public.my_dashboard_tour(p_org_slug text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid; m org_members%rowtype;
begin
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null then return jsonb_build_object('show', false, 'member', false); end if;

  select * into m from org_members where org_id = v_org and user_id = auth.uid() and status = 'active';
  if not found then return jsonb_build_object('show', false, 'member', false); end if;

  return jsonb_build_object(
    'show', m.tour_state is null,
    'member', true,
    'role', m.role,
    'state', m.tour_state,
    'completed_at', m.tour_completed_at
  );
end;
$$;
grant execute on function public.my_dashboard_tour(text) to authenticated;

create or replace function public.mark_dashboard_tour(p_org_slug text, p_state text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_n int;
begin
  if p_state not in ('done', 'skipped') then raise exception 'state must be done or skipped'; end if;
  select id into v_org from organisations where slug = p_org_slug;
  if v_org is null then raise exception 'org not found'; end if;
  if auth.uid() is null then raise exception 'sign in first'; end if;

  update org_members
     set tour_state = p_state,
         -- "done" wins over "skipped": finishing a replay after skipping once counts.
         tour_completed_at = case when p_state = 'done' then now() else tour_completed_at end
   where org_id = v_org and user_id = auth.uid() and status = 'active'
     and (tour_state is distinct from 'done' or p_state = 'done');
  get diagnostics v_n = row_count;
  return jsonb_build_object('ok', true, 'updated', v_n);
end;
$$;
grant execute on function public.mark_dashboard_tour(text, text) to authenticated;


-- ----------------------------------------------------------------------------
-- 2. Templates.
-- ----------------------------------------------------------------------------
create table if not exists public.comms_templates (
  key         text primary key check (key ~ '^[a-z0-9_]{2,60}$'),
  title       text not null check (length(btrim(title)) between 1 and 120),
  subject     text not null check (length(btrim(subject)) between 1 and 200),
  body        text not null check (length(body) between 1 and 20000),
  kind        text not null default 'update' check (kind in ('sequence', 'update')),
  position    int,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references auth.users(id) on delete set null
);

alter table public.comms_templates enable row level security;
-- No policies on purpose: read and written only through the admin_* functions below.


-- ----------------------------------------------------------------------------
-- 3. The send log.
-- ----------------------------------------------------------------------------
create table if not exists public.comms_sends (
  id              uuid primary key default gen_random_uuid(),
  template_key    text,               -- null for a one-off written from blank
  subject         text not null,
  recipient_email citext not null,
  org_id          uuid references public.organisations(id) on delete set null,
  org_name        text,               -- kept as sent, so history still reads after a rename or a deletion
  mode            text not null check (mode in ('single', 'broadcast')),
  status          text not null check (status in ('sent', 'failed')),
  provider_id     text,
  error           text,
  sent_by         uuid references auth.users(id) on delete set null,
  sent_at         timestamptz not null default now()
);

alter table public.comms_sends enable row level security;
-- No policies on purpose: admins only, through the functions below.

create index if not exists idx_comms_sends_recipient on public.comms_sends(recipient_email, org_id, template_key) where status = 'sent';
create index if not exists idx_comms_sends_sent_at on public.comms_sends(sent_at desc);

-- A name to greet an invited person by, before they have ever signed in.
alter table public.org_invites add column if not exists full_name text;


-- ----------------------------------------------------------------------------
-- 4. Admin functions.
-- ----------------------------------------------------------------------------
create or replace function public._require_platform_admin()
returns void language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or my_role() <> 'admin' then
    raise exception 'only an administrator can use comms';
  end if;
end;
$$;
revoke all on function public._require_platform_admin() from public, anon, authenticated;


create or replace function public.admin_comms_templates()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_platform_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'key', t.key, 'title', t.title, 'subject', t.subject, 'body', t.body,
             'kind', t.kind, 'position', t.position, 'updated_at', t.updated_at,
             'updated_by', (select coalesce(u.full_name, u.email) from app_users u where u.id = t.updated_by))
           order by (t.kind = 'update'), t.position nulls last, t.title)
      from comms_templates t
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.admin_comms_templates() to authenticated;


create or replace function public.admin_comms_save_template(
  p_key text, p_title text, p_subject text, p_body text,
  p_kind text default 'update', p_position int default null
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_key text := lower(btrim(coalesce(p_key, '')));
begin
  perform _require_platform_admin();
  if v_key = '' then
    -- A new template: derive a key from its title.
    v_key := left(regexp_replace(lower(btrim(coalesce(p_title, ''))), '[^a-z0-9]+', '_', 'g'), 50);
    v_key := btrim(v_key, '_');
    if length(v_key) < 2 then v_key := 'update'; end if;
    if exists (select 1 from comms_templates where key = v_key) then
      v_key := v_key || '_' || to_char(now(), 'YYYYMMDDHH24MISS');
    end if;
  end if;
  if p_kind not in ('sequence', 'update') then raise exception 'kind must be sequence or update'; end if;

  insert into comms_templates (key, title, subject, body, kind, position, updated_at, updated_by)
  values (v_key, btrim(p_title), btrim(p_subject), p_body, p_kind, case when p_kind = 'sequence' then p_position end, now(), auth.uid())
  on conflict (key) do update
     set title = excluded.title, subject = excluded.subject, body = excluded.body,
         kind = excluded.kind, position = excluded.position,
         updated_at = now(), updated_by = auth.uid();
  return jsonb_build_object('ok', true, 'key', v_key);
end;
$$;
grant execute on function public.admin_comms_save_template(text, text, text, text, text, int) to authenticated;


-- Only one-off updates can be deleted; the sequence steps are the board's columns.
create or replace function public.admin_comms_delete_template(p_key text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  perform _require_platform_admin();
  delete from comms_templates where key = p_key and kind = 'update';
  get diagnostics v_n = row_count;
  if v_n = 0 then raise exception 'only a one-off update template can be deleted'; end if;
  return jsonb_build_object('ok', true);
end;
$$;
grant execute on function public.admin_comms_delete_template(text) to authenticated;


-- Every Org Administrator right now — one row per person per organisation —
-- with what each has already been sent. Closed organisations are left out;
-- the sandbox (is_demo) only when asked for; outstanding invitations unless
-- asked not to. p_email narrows to one address (the composer's look-up).
create or replace function public.admin_comms_recipients(
  p_include_sandbox boolean default false,
  p_include_invited boolean default true,
  p_email text default null
)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_email text := nullif(lower(btrim(coalesce(p_email, ''))), '');
begin
  perform _require_platform_admin();
  return coalesce((
    with people as (
      select lower(u.email) as email, u.full_name as name, o.id as org_id, o.name as org_name,
             o.slug as org_slug, o.status as org_status, o.is_demo, 'member'::text as source
        from org_members m
        join organisations o on o.id = m.org_id
        join app_users u on u.id = m.user_id
       where m.role = 'org_admin' and m.status = 'active' and u.email is not null
      union all
      select lower(i.email::text), i.full_name, o.id, o.name, o.slug, o.status, o.is_demo, 'invite'
        from org_invites i
        join organisations o on o.id = i.org_id
       where i.role = 'org_admin' and i.accepted_at is null and p_include_invited
         -- an invitation that has since become a membership is already listed above
         and not exists (
           select 1 from org_members m join app_users u on u.id = m.user_id
            where m.org_id = i.org_id and lower(u.email) = lower(i.email::text) and m.status = 'active'
         )
    ), picked as (
      select distinct on (p.email, p.org_id) p.*
        from people p
       where p.org_status <> 'closed'
         and (p_include_sandbox or not p.is_demo)
         and (v_email is null or p.email = v_email)
       order by p.email, p.org_id, (p.source = 'member') desc
    )
    select jsonb_agg(jsonb_build_object(
             'email', p.email, 'name', p.name, 'org_id', p.org_id, 'org_name', p.org_name,
             'org_slug', p.org_slug, 'org_status', p.org_status, 'is_demo', p.is_demo,
             'source', p.source,
             'sent', coalesce((
               select jsonb_object_agg(s.template_key, s.last_at)
                 from (select template_key, max(sent_at) as last_at
                         from comms_sends
                        where status = 'sent' and template_key is not null
                          and lower(recipient_email::text) = p.email and org_id = p.org_id
                        group by template_key) s
             ), '{}'::jsonb))
           order by p.org_name, p.email)
      from picked p
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.admin_comms_recipients(boolean, boolean, text) to authenticated;


-- Record what the server route sent. Only a known Org Administrator for that
-- organisation can be logged against it, so the log cannot be filled with
-- addresses that were never part of the audience.
create or replace function public.admin_comms_log(p_rows jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; v_n int := 0; v_org uuid; v_email text;
begin
  perform _require_platform_admin();
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' then raise exception 'rows must be an array'; end if;
  if jsonb_array_length(p_rows) > 1000 then raise exception 'at most 1000 rows at a time'; end if;

  for r in select * from jsonb_array_elements(p_rows) loop
    v_email := lower(btrim(r->>'email'));
    v_org := nullif(r->>'org_id', '')::uuid;
    if not exists (
      select 1 from org_members m join app_users u on u.id = m.user_id
       where m.org_id = v_org and lower(u.email) = v_email and m.role = 'org_admin'
      union all
      select 1 from org_invites i where i.org_id = v_org and lower(i.email::text) = v_email and i.role = 'org_admin'
    ) then
      raise exception '% is not an Org Administrator of that organisation', v_email;
    end if;
    insert into comms_sends (template_key, subject, recipient_email, org_id, org_name, mode, status, provider_id, error, sent_by)
    values (
      nullif(r->>'template_key', ''),
      left(coalesce(r->>'subject', ''), 300),
      v_email,
      v_org,
      (select name from organisations where id = v_org),
      coalesce(r->>'mode', 'single'),
      coalesce(r->>'status', 'sent'),
      left(r->>'provider_id', 200),
      left(r->>'error', 1000),
      auth.uid()
    );
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('ok', true, 'logged', v_n);
end;
$$;
grant execute on function public.admin_comms_log(jsonb) to authenticated;


create or replace function public.admin_comms_history(p_limit int default 100)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_platform_admin();
  return coalesce((
    select jsonb_agg(x order by (x->>'sent_at') desc)
      from (
        select jsonb_build_object(
                 'id', s.id, 'template_key', s.template_key,
                 'template_title', (select t.title from comms_templates t where t.key = s.template_key),
                 'subject', s.subject, 'email', s.recipient_email, 'org_name', s.org_name,
                 'mode', s.mode, 'status', s.status, 'error', s.error, 'sent_at', s.sent_at,
                 'sent_by', (select coalesce(u.full_name, u.email) from app_users u where u.id = s.sent_by)) as x
          from comms_sends s
         order by s.sent_at desc
         limit greatest(1, least(coalesce(p_limit, 100), 500))
      ) h
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.admin_comms_history(int) to authenticated;


-- Save the name an administrator typed, so the next email greets them by it.
create or replace function public.admin_comms_set_name(p_email text, p_name text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_email text := lower(btrim(coalesce(p_email, ''))); v_name text := nullif(btrim(coalesce(p_name, '')), '');
begin
  perform _require_platform_admin();
  if v_name is not null and length(v_name) > 120 then raise exception 'that name is too long'; end if;
  update app_users set full_name = v_name where lower(email) = v_email;
  update org_invites set full_name = v_name where lower(email::text) = v_email;
  return jsonb_build_object('ok', true);
end;
$$;
grant execute on function public.admin_comms_set_name(text, text) to authenticated;


-- ----------------------------------------------------------------------------
-- 5. The six onboarding steps. Seeded once; edited from the console after
-- that (a re-run of this migration never overwrites an edit).
-- ----------------------------------------------------------------------------
insert into public.comms_templates (key, title, subject, body, kind, position) values
('step_1_dashboard', 'How to get started — understanding your dashboard',
 'Getting started with your {{org_name}} dashboard',
$t$Hi {{first_name}},

Welcome — {{org_name}} is on the Jesus Index. Your dashboard is ready, and it's yours: your brand, your links, your results.

Sign in with your ministry email here: {{dashboard_url}}

The first time you open it, a short walkthrough shows you around (about two minutes). You can replay it any time: {{tour_url}}

Three things worth knowing from day one:

- **The house and its rooms.** The house is every response from every {{org_name}} link. Each link you send — a camp, a youth night, a small group — is its own room, and every room rolls up into the house.
- **The J12 matrix.** Three questions (Follow, Mission, World) across four tiers (Exposure, Response, Formation, Multiplication). Read it left to right as depth: how far the journey has gone.
- **Aggregates only.** You'll never see an individual answer — nobody can. A score appears once enough young people have completed the Index, so no number can point back to one person.

Next up: sending your first survey. I'll send you the how-to shortly — or jump ahead and press "+ Start a new survey" on your dashboard.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 1),

('step_2_first_survey', 'Sending your first survey',
 'Send your first {{org_name}} survey',
$t$Hi {{first_name}},

Ready to hear from your young people? Here's the shortest path to your first real responses.

1. **Try it yourself first.** On your dashboard press "+ Start a new survey" and tick Test. Answers on a test link never count anywhere and are deleted after a week, so click through it as often as you like.
2. **Confirm consent.** A link won't accept answers until consent is confirmed — for {{org_name}}, and for the survey you're sending. (Next email is all about this.)
3. **Make a link for each moment.** One link per camp, event or group gives you a room for each — and they all add up in your house.
4. **Share it.** Copy the link or print the QR code. It takes about seven minutes on a phone, works on a weak signal, and nobody needs an account.

Your survey's home link: {{survey_url}}
Your dashboard: {{dashboard_url}}

Tip: give people the time in the room to do it — completion is far higher than "do it later".

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 2),

('step_3_consent', 'How do I work on consent?',
 'Consent for {{org_name}}: what you do, and what the Index never holds',
$t$Hi {{first_name}},

Consent is the step that protects your young people, so we've made it impossible to skip — and as simple as we can.

**Consent happens with you, not with us.** You know your young people, their families and your country's rules. You gather consent (including a parent's or guardian's for under-18s, where the law in your country asks for it); the Index never holds consent forms, names or contact details.

It works at two levels:

- **For {{org_name}} as a whole** — once, under "Edit your dashboard": {{settings_url}}
- **For each survey you send** — press "Confirm consent" on that survey's card on your dashboard.

No consent, no participation: a link stays closed until both are confirmed. Under-13s are thanked and leave at the age question, and nothing about them is kept.

Our consent resource has plain-language guidance and country notes for 21 countries: {{consent_url}}

Not sure what applies where you are? Just reply to this email and we'll help you work it out.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 3),

('step_4_results', 'Understanding my results',
 'Your {{org_name}} results — and what to do with them',
$t$Hi {{first_name}},

Once enough young people have completed the Index, {{org_name}}'s results appear on your dashboard: {{dashboard_url}}

How to read them:

- **The J12 index** is your overall score, on a 1–5 scale, with the number of people behind it right beside it.
- **The matrix** shows where the journey is strong and where it narrows — across Follow, Mission and World, from Exposure to Multiplication.
- **Overlay the Collab** to compare your house with the pooled picture across the NextGen Global Collab.
- **Rooms** show each link on its own, so you can see what a camp did differently from a weekly group.

Every number is about those who completed the Index — never your whole community.

**A score is only useful if it changes what you do next.** That's what the "What does this mean?" button on your dashboard is for. Ask anything — "why is Mission lower than Follow?", "what do we do about Formation?" — and the Collab team will come back to you with help turning it into strategy:

{{consult_url}}

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 4),

('step_5_yearly_rhythm', 'Building a yearly rhythm',
 'A yearly rhythm for {{org_name}}',
$t$Hi {{first_name}},

One reading tells you where you are. A reading every year tells you whether what you're doing is working — that's when the Index becomes a strategy tool.

Your dashboard groups responses into seasons (a year, starting 1 June by default), so you can pick any season and compare it with the last.

A simple rhythm that works for most ministries:

1. **Plan** — choose your survey window and the moments you'll use (camp, a youth night, small groups). Confirm consent.
2. **Run** — the same window each year, so this year compares fairly with last year. A link per moment.
3. **Review** — sit down with your team around the matrix. Where did it grow? Where did it narrow?
4. **Act** — choose one or two things to change. Ask "What does this mean?" if you'd like help.
5. **Repeat** — next season, look for the shift.

Put next year's window in the calendar now — it's the easiest step to forget.

Your dashboard: {{dashboard_url}}

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 5),

('step_6_about_collab', 'Who is the NextGen Global Collab, and why did they build the Index?',
 'Why the Index exists — and why {{org_name}} matters to it',
$t$Hi {{first_name}},

A little about who's behind the Index, and why {{org_name}} being part of it matters.

The **NextGen Global Collab** is a coalition of 30+ ministries around the world with one shared goal: that every young person aged 13–30 has a real opportunity to follow Jesus by 2033.

A goal like that needs a way to know whether we're getting there. A single global research study would have been slow, expensive and far from the young people it measures. So the Collab chose a different path: one shared, simple measure that any ministry — down to a single local church — can run for itself, for free.

Every ministry sees its own results instantly. Together, the anonymised results build a picture none of us could build alone — where young people are encountering Jesus, where the journey narrows, and what helps them go deeper. A country only appears in that shared picture once enough young people there have taken part, so nothing is ever overclaimed.

So every survey {{org_name}} runs does two things: it helps you lead well, and it helps the whole movement see more clearly.

Thank you for being part of it.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 6)
on conflict (key) do nothing;


-- ─── 0057_see_a_demo_short_name.sql ────────────────────────────────────

-- ============================================================================
-- The Jesus Index — reserve /see-a-demo (migration 0057, Oct 2026)
--
-- The public demo page moved to its own route, /see-a-demo, with the global
-- view and the three sample ministries ("See your: Ministry · Organisation ·
-- Church"). A static route shadows the [org] route, so an organisation must
-- never be able to claim the same short name — its survey link would open
-- the demo page instead. Reference data only; nothing about any respondent.
-- ============================================================================

insert into public.reserved_short_names (name, reason) values
  ('see-a-demo', 'site: /see-a-demo (public demo page)')
on conflict (name) do nothing;


-- ─── 0058_consent_reference_all_countries.sql ──────────────────────────

-- ============================================================================
-- The Jesus Index — consent reference for every country (migration 0058)
--
-- Extends consent_country_rules (0053) from 21 countries to 200: every UN member
-- state plus Vatican City, Palestine, Taiwan, Kosovo, Hong Kong, Macau and
-- Puerto Rico. Seeded from src/data/consent-countries.json, row for row
-- (tests/consentCountriesSeed.test.ts). The 21 rows from 0053 are untouched.
--
-- The 179 new rows are reference_version '2026-10-v2': a FIRST-PASS desk
-- reference prepared for counsel review. Where a statute, age or rule could
-- not be confirmed the row says "to confirm" or "assume", and the age defaults
-- to 18. Reference only, never legal advice.
--
-- care_level is data, and it is enforced: confirm_survey_consent (0053)
-- refuses a survey consent naming any block_until_advice country unless a
-- local-advice reference is recorded. This migration adds
-- 16 such countries (proselytism or apostasy criminalised, minors barred
-- from religious activity, or active conflict) and marks
-- 32 more as high. Change by PR, like the instrument.
-- ============================================================================

insert into public.consent_country_rules
  (country_code, country, care_level, parental_consent_under, main_law, parental_consent_note,
   faith_data, ethics_review, data_abroad, summary, reference_version) values
  ('AF', 'Afghanistan', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: apostasy punishable by death; Christians in hiding', '2026-10-v2'),
  ('AL', 'Albania', 'care', 18, 'Law on Personal Data Protection (GDPR-aligned, 2024; to confirm)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('DZ', 'Algeria', 'block_until_advice', 18, 'Law 18-07 on personal data (amended 2025; to confirm)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Very high: Ordinance 06-03 criminalises inciting a Muslim to convert', '2026-10-v2'),
  ('AD', 'Andorra', 'standard', 18, 'Qualified Law 29/2021 on personal data (GDPR-aligned)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'EU adequate', 'Standard', '2026-10-v2'),
  ('AO', 'Angola', 'care', 18, 'Law 22/11 on Personal Data Protection', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('AG', 'Antigua and Barbuda', 'care', 18, 'Data Protection Act 2013', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('AM', 'Armenia', 'care', 18, 'Law on Protection of Personal Data (2015)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('AU', 'Australia', 'standard', 15, 'Privacy Act 1988, amended 2024 (OAIC); Children''s Online Privacy Code in development', 'No fixed age; the OAIC generally assumes capacity from 15', 'Yes, sensitive information', 'Best practice', 'Allowed; the sender stays accountable (APP 8)', 'Standard', '2026-10-v2'),
  ('AT', 'Austria', 'standard', 14, 'GDPR + national data protection law', '14 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('AZ', 'Azerbaijan', 'high', 18, 'Law on Personal Data (2010)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: religious literature and activity restricted to registered groups', '2026-10-v2'),
  ('BH', 'Bahrain', 'high', 18, 'Law 30/2018 (PDPL)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising Muslims is prohibited; expatriate congregations only', '2026-10-v2'),
  ('BB', 'Barbados', 'standard', 18, 'Data Protection Act 2019', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('BY', 'Belarus', 'high', 18, 'Law 99-Z on Personal Data Protection (2021)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'High: religious activity tightly regulated; surveillance risk', '2026-10-v2'),
  ('BE', 'Belgium', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('BZ', 'Belize', 'care', 18, 'Data Protection Act 2021', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('BJ', 'Benin', 'care', 18, 'Digital Code 2018 (APDP)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('BT', 'Bhutan', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytism is restricted', '2026-10-v2'),
  ('BO', 'Bolivia', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('BA', 'Bosnia and Herzegovina', 'care', 18, 'Law on Protection of Personal Data (to confirm current version)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('BW', 'Botswana', 'care', 18, 'Data Protection Act 2024', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('BN', 'Brunei', 'block_until_advice', 18, 'Personal Data Protection Order 2025 (to confirm)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Very high: the Syariah Penal Code criminalises propagating other religions to Muslims', '2026-10-v2'),
  ('BG', 'Bulgaria', 'standard', 14, 'GDPR + national data protection law', '14 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('BF', 'Burkina Faso', 'high', 18, 'Law 001-2021 (CIL)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'High: jihadist violence; churches targeted in the north and east', '2026-10-v2'),
  ('BI', 'Burundi', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('CV', 'Cabo Verde', 'standard', 18, 'Law 133/V/2001 (as amended)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('KH', 'Cambodia', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('CM', 'Cameroon', 'care', 18, 'Law 2024-017 on personal data (to confirm)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: insecurity in the Anglophone and Far North regions', '2026-10-v2'),
  ('CF', 'Central African Republic', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: armed conflict', '2026-10-v2'),
  ('TD', 'Chad', 'high', 18, 'Law 007/PR/2015 on personal data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: insecurity in several regions', '2026-10-v2'),
  ('CL', 'Chile', 'standard', 14, 'Law 21.719 (new data protection law, in force Dec 2026; replaces Law 19.628)', '14 under Law 21.719', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('CO', 'Colombia', 'standard', 18, 'Law 1581 of 2012 (SIC)', '18; minors'' data only in their best interest, with a representative', 'Yes, sensitive data', 'Best practice', 'Adequate country or SIC declaration', 'Standard', '2026-10-v2'),
  ('KM', 'Comoros', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising and conversion from Islam are penalised', '2026-10-v2'),
  ('CR', 'Costa Rica', 'standard', 18, 'Law 8968 (PRODHAB)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('HR', 'Croatia', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('CU', 'Cuba', 'high', 18, 'Law 149/2022 on Personal Data Protection', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: religious activity monitored; registration required', '2026-10-v2'),
  ('CY', 'Cyprus', 'standard', 14, 'GDPR + national data protection law', '14 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('CZ', 'Czechia', 'standard', 15, 'GDPR + national data protection law', '15 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('CI', 'Côte d''Ivoire', 'care', 18, 'Law 2013-450 (ARTCI)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'ARTCI authorisation for transfers', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('DK', 'Denmark', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('DJ', 'Djibouti', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising Muslims discouraged; existing communities only', '2026-10-v2'),
  ('DM', 'Dominica', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('DO', 'Dominican Republic', 'standard', 18, 'Law 172-13', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('EC', 'Ecuador', 'standard', 18, 'Organic Law on Personal Data Protection 2021', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('SV', 'El Salvador', 'care', 18, 'Personal Data Protection Law (2024; to confirm)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GQ', 'Equatorial Guinea', 'care', 18, 'Law 1/2016 on personal data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('ER', 'Eritrea', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: unregistered churches banned; detention of Christians', '2026-10-v2'),
  ('EE', 'Estonia', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('SZ', 'Eswatini', 'care', 18, 'Data Protection Act 2022', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('FJ', 'Fiji', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('FI', 'Finland', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('GA', 'Gabon', 'care', 18, 'Law 001/2011 on personal data (amended 2023)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GE', 'Georgia', 'care', 18, 'Law on Personal Data Protection (2023)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GH', 'Ghana', 'care', 18, 'Data Protection Act 2012 (DPC)', '18 (assume; to confirm)', 'Yes, special personal data', 'Best practice', 'No general limit identified (to confirm)', 'Care: register with the DPC', '2026-10-v2'),
  ('GR', 'Greece', 'standard', 15, 'GDPR + national data protection law', '15 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('GD', 'Grenada', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GT', 'Guatemala', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GN', 'Guinea', 'care', 18, 'Law L/2016/037 on cybersecurity and personal data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GW', 'Guinea-Bissau', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('GY', 'Guyana', 'care', 18, 'Data Protection Act 2023', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('HT', 'Haiti', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: gang violence and instability', '2026-10-v2'),
  ('HN', 'Honduras', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('HK', 'Hong Kong', 'care', 18, 'Personal Data (Privacy) Ordinance (PCPD)', '18 (assume)', 'No separate category', 'Best practice', 'No general limit identified (to confirm)', 'Care: national security legislation; confirm locally', '2026-10-v2'),
  ('HU', 'Hungary', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('IS', 'Iceland', 'standard', 13, 'GDPR (via the EEA Agreement) + national law', '13 (national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('IR', 'Iran', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: apostasy and evangelism prosecuted; physical-safety risk', '2026-10-v2'),
  ('IQ', 'Iraq', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: conversion from Islam not recognised; security risk', '2026-10-v2'),
  ('IE', 'Ireland', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('IL', 'Israel', 'high', 18, 'Protection of Privacy Law (Amendment 13, in force 2025)', '18 (assume; to confirm)', 'Yes, especially sensitive information', 'Best practice', 'No general limit identified (to confirm)', 'High: the Penal Law restricts religious persuasion of minors; parental consent essential', '2026-10-v2'),
  ('IT', 'Italy', 'standard', 14, 'GDPR + national data protection law', '14 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('JM', 'Jamaica', 'standard', 18, 'Data Protection Act 2020 (Information Commissioner)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('JP', 'Japan', 'standard', 15, 'Act on the Protection of Personal Information (PPC)', 'No fixed age; PPC guidance points to about 12–15', 'Yes, special care-required', 'Best practice', 'Consent, or a recipient with equivalent protection', 'Standard', '2026-10-v2'),
  ('JO', 'Jordan', 'high', 18, 'Personal Data Protection Law No. 24 of 2023', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising Muslims is restricted; existing church communities only', '2026-10-v2'),
  ('KZ', 'Kazakhstan', 'high', 18, 'Law on Personal Data and its Protection (data localisation)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'Data must be stored in Kazakhstan', 'High: missionary work needs registration; minors'' religious participation needs parental consent', '2026-10-v2'),
  ('KE', 'Kenya', 'care', 18, 'Data Protection Act 2019 (ODPC, actively enforcing)', '18', 'Yes, sensitive personal data', 'Best practice; a NACOSTI research licence may apply', 'Safeguards or consent; some data must be kept in Kenya', 'Care: register with the ODPC if required', '2026-10-v2'),
  ('KI', 'Kiribati', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('XK', 'Kosovo', 'care', 18, 'Law 06/L-082 on Personal Data Protection (GDPR-aligned)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('KW', 'Kuwait', 'high', 18, 'Data Privacy Protection Regulation (CITRA, 2021)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising Muslims is prohibited; expatriate congregations only', '2026-10-v2'),
  ('KG', 'Kyrgyzstan', 'high', 18, 'Law on Personal Information', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: religion law tightened in 2025; registration required', '2026-10-v2'),
  ('LA', 'Laos', 'high', 18, 'Law on Electronic Data Protection (2017)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: religious activity tightly controlled', '2026-10-v2'),
  ('LV', 'Latvia', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('LB', 'Lebanon', 'care', 18, 'Law 81/2018 on Electronic Transactions and Personal Data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('LS', 'Lesotho', 'care', 18, 'Data Protection Act 2011', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('LR', 'Liberia', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('LY', 'Libya', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: conflict; proselytising criminalised', '2026-10-v2'),
  ('LI', 'Liechtenstein', 'standard', 16, 'GDPR (via the EEA Agreement) + national law', '16 (national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('LT', 'Lithuania', 'standard', 14, 'GDPR + national data protection law', '14 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('LU', 'Luxembourg', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('MO', 'Macau', 'care', 18, 'Law 8/2005 on Personal Data Protection', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'Authorisation for some transfers', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MG', 'Madagascar', 'care', 18, 'Law 2014-038 on personal data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MW', 'Malawi', 'care', 18, 'Data Protection Act 2024', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MY', 'Malaysia', 'high', 18, 'PDPA 2010, amended 2024', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'Allowed with comparable protection (2024 amendment)', 'High: state laws restrict propagating other religions to Muslims', '2026-10-v2'),
  ('MV', 'Maldives', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: citizens must be Muslim; other religious practice by citizens is barred', '2026-10-v2'),
  ('ML', 'Mali', 'high', 18, 'Law 2013-015 on personal data', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'High: jihadist violence and instability', '2026-10-v2'),
  ('MT', 'Malta', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('MH', 'Marshall Islands', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MR', 'Mauritania', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: apostasy is a capital offence', '2026-10-v2'),
  ('MU', 'Mauritius', 'standard', 16, 'Data Protection Act 2017 (GDPR-aligned)', '16', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('FM', 'Micronesia', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MD', 'Moldova', 'care', 18, 'Law 133/2011 on personal data (reform in progress; to confirm)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MC', 'Monaco', 'standard', 18, 'Law 1.565 of 2024 on personal data (GDPR-aligned; to confirm)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('MN', 'Mongolia', 'care', 18, 'Law on Personal Data Protection (2021)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('ME', 'Montenegro', 'care', 18, 'Law on Personal Data Protection (to confirm current version)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MA', 'Morocco', 'high', 18, 'Law 09-08 (CNDP)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'CNDP authorisation for most transfers', 'High: the Penal Code criminalises shaking a Muslim''s faith', '2026-10-v2'),
  ('MZ', 'Mozambique', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('MM', 'Myanmar', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: civil war; surveillance and attacks on churches', '2026-10-v2'),
  ('NA', 'Namibia', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('NR', 'Nauru', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('NP', 'Nepal', 'high', 18, 'Individual Privacy Act 2018', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: the Criminal Code criminalises proselytism', '2026-10-v2'),
  ('NL', 'Netherlands', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('NZ', 'New Zealand', 'standard', 16, 'Privacy Act 2020 (Privacy Commissioner)', 'No fixed age; take extra care under 16', 'No separate category', 'Best practice', 'Comparable safeguards (IPP 12)', 'Standard', '2026-10-v2'),
  ('NI', 'Nicaragua', 'high', 18, 'Law 787 on Personal Data Protection', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'High: churches and clergy targeted by the government', '2026-10-v2'),
  ('NE', 'Niger', 'high', 18, 'Law 2017-28 on personal data', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'High: jihadist violence and instability', '2026-10-v2'),
  ('KP', 'North Korea', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: Christian practice is severely persecuted', '2026-10-v2'),
  ('MK', 'North Macedonia', 'standard', 14, 'Law on Personal Data Protection 2020 (GDPR-aligned)', '14 (to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('NO', 'Norway', 'standard', 13, 'GDPR (via the EEA Agreement) + national law', '13 (national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('OM', 'Oman', 'high', 18, 'Royal Decree 6/2022 (PDPL)', '18 (assume; to confirm)', 'Yes, permit needed for some processing', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising Muslims is prohibited; expatriate congregations only', '2026-10-v2'),
  ('PW', 'Palau', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('PS', 'Palestine', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: no comprehensive law; security and social risk', '2026-10-v2'),
  ('PA', 'Panama', 'standard', 18, 'Law 81 of 2019', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('PG', 'Papua New Guinea', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('PY', 'Paraguay', 'standard', 18, 'Personal data protection law (2025; to confirm)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('PE', 'Peru', 'standard', 14, 'Law 29733 + 2024 Regulation (ANPDP)', '14', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('PH', 'Philippines', 'standard', 18, 'Data Privacy Act 2012 (NPC)', '18', 'Yes, sensitive personal information', 'Best practice', 'Allowed; the controller stays accountable', 'Standard', '2026-10-v2'),
  ('PL', 'Poland', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('PT', 'Portugal', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('PR', 'Puerto Rico', 'standard', 13, 'US federal law (COPPA) + Puerto Rico law', '13 (COPPA)', 'No federal category', 'Best practice', 'No general limit', 'Standard', '2026-10-v2'),
  ('QA', 'Qatar', 'high', 18, 'Law 13/2016 on Personal Data Privacy', '18 (assume; to confirm)', 'Yes, special nature data', 'Best practice', 'No general limit identified (to confirm)', 'High: proselytising Muslims is prohibited; expatriate congregations only', '2026-10-v2'),
  ('CG', 'Republic of the Congo', 'care', 18, 'Law 29-2019 on personal data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('RO', 'Romania', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('RU', 'Russia', 'high', 18, 'Federal Law 152-FZ on Personal Data', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'Russian citizens'' data must first be stored in Russia; transfer notifications', 'High: missionary activity restricted (2016 amendments); data must be stored in Russia', '2026-10-v2'),
  ('RW', 'Rwanda', 'care', 18, 'Law 058/2021 on personal data', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'Authorisation from NCSA; storage in Rwanda unless authorised', 'Care: data localisation unless authorised', '2026-10-v2'),
  ('KN', 'Saint Kitts and Nevis', 'care', 18, 'Data Protection Act 2018', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('LC', 'Saint Lucia', 'care', 18, 'Data Protection Act 2011', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('VC', 'Saint Vincent and the Grenadines', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('WS', 'Samoa', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('SM', 'San Marino', 'standard', 18, 'Law 171/2018 (GDPR-aligned)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('SN', 'Senegal', 'care', 18, 'Law 2008-12 (CDP)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'CDP authorisation for transfers', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('RS', 'Serbia', 'standard', 15, 'Law on Personal Data Protection 2018 (GDPR-aligned)', '15 for online services (to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('SC', 'Seychelles', 'care', 18, 'Data Protection Act 2023', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('SL', 'Sierra Leone', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('SG', 'Singapore', 'standard', 13, 'Personal Data Protection Act 2012 (PDPC)', '13 (PDPC guidance)', 'Not a listed category', 'Best practice', 'Comparable protection required', 'Standard', '2026-10-v2'),
  ('SK', 'Slovakia', 'standard', 16, 'GDPR + national data protection law', '16 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('SI', 'Slovenia', 'standard', 15, 'GDPR + national data protection law', '15 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('SB', 'Solomon Islands', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('SO', 'Somalia', 'block_until_advice', 18, 'Data Protection Act 2023', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Very high: converts from Islam face lethal danger; conflict', '2026-10-v2'),
  ('KR', 'South Korea', 'standard', 14, 'Personal Information Protection Act (PIPC)', '14', 'Yes, sensitive information', 'Best practice', 'Consent, certification or adequacy', 'Standard', '2026-10-v2'),
  ('SS', 'South Sudan', 'high', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'High: armed conflict and fragile security', '2026-10-v2'),
  ('ES', 'Spain', 'standard', 14, 'GDPR + national data protection law', '14 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('LK', 'Sri Lanka', 'care', 18, 'Personal Data Protection Act 2022 (phased in)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('SD', 'Sudan', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: armed conflict; severe risk to Christians', '2026-10-v2'),
  ('SR', 'Suriname', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('SE', 'Sweden', 'standard', 13, 'GDPR + national data protection law', '13 (GDPR Art. 8 national age for online services)', 'Yes, special category', 'Best practice', 'US via the EU–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('CH', 'Switzerland', 'standard', 16, 'Revised Federal Act on Data Protection (FADP, 2023)', 'No fixed age: the child''s capacity of judgement (often taken as about 16)', 'Yes, sensitive data', 'Best practice', 'US via the Swiss–US Data Privacy Framework or contract clauses', 'Standard', '2026-10-v2'),
  ('SY', 'Syria', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: conflict and fragile security', '2026-10-v2'),
  ('ST', 'São Tomé and Príncipe', 'care', 18, 'Law 03/2016 on personal data', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TW', 'Taiwan', 'standard', 18, 'Personal Data Protection Act (PDPC being established)', '18 (age of majority)', 'Not a listed category (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('TJ', 'Tajikistan', 'block_until_advice', 18, 'Law on Personal Data Protection (2018)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Very high: minors are barred from religious activity outside the family', '2026-10-v2'),
  ('TH', 'Thailand', 'care', 20, 'Personal Data Protection Act 2019 (PDPC)', 'Under 20 (Thai age of majority), with exceptions; to confirm', 'Yes, sensitive data', 'Best practice', 'Adequate protection or safeguards', 'Care: parental consent may be needed for 18–19-year-olds', '2026-10-v2'),
  ('BS', 'The Bahamas', 'standard', 18, 'Data Protection Act 2003', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Standard', '2026-10-v2'),
  ('GM', 'The Gambia', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TL', 'Timor-Leste', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TG', 'Togo', 'care', 18, 'Law 2019-014 on personal data', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TO', 'Tonga', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TT', 'Trinidad and Tobago', 'care', 18, 'Data Protection Act 2011 (partly in force)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TN', 'Tunisia', 'high', 18, 'Organic Law 2004-63 (INPDP)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'High: social and legal pressure on converts; existing communities only', '2026-10-v2'),
  ('TM', 'Turkmenistan', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: religious activity tightly controlled; surveillance', '2026-10-v2'),
  ('TV', 'Tuvalu', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('TR', 'Türkiye', 'care', 18, 'KVKK, Law 6698 (KVKK Authority); transfer rules amended 2024', '18', 'Yes, special category', 'Best practice', 'Adequacy, standard contract notified to the Authority, or explicit consent', 'Care: confirm locally; social pressure on converts', '2026-10-v2'),
  ('UG', 'Uganda', 'care', 18, 'Data Protection and Privacy Act 2019 (PDPO)', '18, with parental consent', 'Yes, special personal data', 'Best practice; UNCST registration for research', 'Adequate protection in the receiving country', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('UA', 'Ukraine', 'care', 18, 'Law of Ukraine on Personal Data Protection (2010)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'No general limit identified (to confirm)', 'Care: martial law; confirm safety for gatherings and data', '2026-10-v2'),
  ('AE', 'United Arab Emirates', 'high', 18, 'Federal Decree-Law 45/2021 (PDPL)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'Adequacy or safeguards', 'High: proselytising Muslims is a criminal offence; registered churches serve expatriates', '2026-10-v2'),
  ('UY', 'Uruguay', 'standard', 18, 'Law 18.331 (URCDP); EU adequate', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'Adequate country or safeguards', 'Standard', '2026-10-v2'),
  ('UZ', 'Uzbekistan', 'high', 18, 'Law ZRU-547 on Personal Data (2019; data localisation)', '18 (assume; to confirm)', 'Yes, special category', 'Best practice', 'Citizens'' data must be stored in Uzbekistan', 'High: proselytism is banned', '2026-10-v2'),
  ('VU', 'Vanuatu', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('VA', 'Vatican City', 'care', 18, 'Vatican data protection norms (to confirm)', '18 (assume; to confirm)', 'Yes (to confirm)', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('VE', 'Venezuela', 'care', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Care: instability; confirm locally', '2026-10-v2'),
  ('YE', 'Yemen', 'block_until_advice', 18, 'No comprehensive data protection law identified (to confirm)', '18 (assume; to confirm)', 'No specific rule identified', 'Best practice', 'No general limit identified (to confirm)', 'Very high: conflict; apostasy punishable', '2026-10-v2'),
  ('ZM', 'Zambia', 'care', 18, 'Data Protection Act 2021', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2'),
  ('ZW', 'Zimbabwe', 'care', 18, 'Cyber and Data Protection Act 2021 (POTRAZ)', '18 (assume; to confirm)', 'Yes, sensitive data', 'Best practice', 'No general limit identified (to confirm)', 'Care: first pass, confirm locally', '2026-10-v2')
on conflict (country_code) do update set
  country = excluded.country, care_level = excluded.care_level,
  parental_consent_under = excluded.parental_consent_under, main_law = excluded.main_law,
  parental_consent_note = excluded.parental_consent_note, faith_data = excluded.faith_data,
  ethics_review = excluded.ethics_review, data_abroad = excluded.data_abroad,
  summary = excluded.summary, reference_version = excluded.reference_version, updated_at = now();


-- ─── 0059_adopt_dropping_unscored.sql ──────────────────────────────────

-- ============================================================================
-- The Jesus Index — adopting an instrument that DROPS named unscored items
-- (migration 0059, instrument v6)
--
-- WHY
-- adopt_instrument_version() (0039) moves a campaign/wave onto a new version
-- only when the new version asks EVERYTHING the old one asks, with identical
-- scoring tags. v6 is the pilot instrument agreed by the Collab on 14 Oct 2026,
-- and it deliberately asks LESS than v5: who_is_jesus, continue_to_extras and
-- city are gone. Under the 0039 rule every v5 campaign would stay on v5 while
-- the survey ships v6 — so save_response() would reject v6's new key
-- (attention_check_unengaged) with 'unknown item', and a phone's outbox would
-- keep retrying it.
--
-- WHAT
-- adopt_instrument_version(p_version, p_drop_unscored text[] default '{}').
-- A version is a safe predecessor when every key it asks is EITHER asked by
-- the target with identical domain / tier / type / scored / reverse flags (the
-- 0039 rule, unchanged), OR is named in p_drop_unscored AND is unscored in the
-- predecessor. So:
--   * no scored item can ever be dropped this way — a version that would lose
--     one is simply left where it is;
--   * nothing is dropped unless a reviewed instrument file names it
--     (instrument.v6.json "adopts_from" → the seed scripts pass the list);
--   * called with one argument it behaves exactly as 0039 did.
-- Responses keep their own item_id, so every past answer still binds to the
-- version it was captured under (non-negotiable #3). Nothing about any
-- respondent is read, stored or exposed.
--
-- The single-argument function is dropped first: keeping it beside a
-- two-argument one with a default would make every one-argument call
-- ambiguous (the 0027 overload lesson).
-- ============================================================================

drop function if exists public.adopt_instrument_version(text);

create or replace function public.adopt_instrument_version(p_version text, p_drop_unscored text[] default '{}')
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_target uuid;
  v_ok uuid[];
  v_campaigns int := 0;
  v_waves int := 0;
  v_drop text[] := coalesce(p_drop_unscored, '{}');
begin
  select id into v_target from instrument_versions where version = p_version;
  if v_target is null then raise exception 'instrument version % not found', p_version; end if;
  if not exists (select 1 from items where instrument_version_id = v_target) then
    raise exception 'instrument version % has no items — seed it first', p_version;
  end if;
  -- A key the target still asks can't also be "dropped": that would be a typo
  -- in the instrument file, and silently ignoring it would hide the mistake.
  if exists (select 1 from items where instrument_version_id = v_target and key = any(v_drop)) then
    raise exception 'p_drop_unscored names a key that % still asks', p_version;
  end if;

  select coalesce(array_agg(iv.id), '{}') into v_ok
  from instrument_versions iv
  where iv.id <> v_target
    and exists (select 1 from items where instrument_version_id = iv.id)
    and not exists (
      select 1 from items old
      where old.instrument_version_id = iv.id
        -- an unscored item the target explicitly drops is allowed to go …
        and not (old.key = any(v_drop) and old.scored = false)
        -- … everything else must be asked identically.
        and not exists (
          select 1 from items nw
          where nw.instrument_version_id = v_target
            and nw.key = old.key
            and nw.question_domain = old.question_domain
            and nw.tier = old.tier
            and nw.type = old.type
            and nw.scored = old.scored
            and nw.reverse_scored = old.reverse_scored
        )
    );

  update campaigns set instrument_version_id = v_target where instrument_version_id = any(v_ok);
  get diagnostics v_campaigns = row_count;
  update waves set instrument_version_id = v_target where instrument_version_id = any(v_ok);
  get diagnostics v_waves = row_count;

  return jsonb_build_object(
    'adopted_into', p_version,
    'from_versions', (select coalesce(jsonb_agg(version), '[]') from instrument_versions where id = any(v_ok)),
    'dropped_unscored', to_jsonb(v_drop),
    'campaigns', v_campaigns,
    'waves', v_waves,
    'left_behind', (select count(*) from campaigns where instrument_version_id <> v_target)
  );
end;
$$;

revoke all on function public.adopt_instrument_version(text, text[]) from public, anon, authenticated;

comment on function public.adopt_instrument_version(text, text[]) is
  'Moves campaigns/waves onto p_version when it asks everything their version asks with identical scoring tags, except unscored keys the instrument file explicitly drops (p_drop_unscored). Never drops a scored item. Run by the seed scripts only (0039, 0059).';


-- ─── 0060_admin_platform_controls.sql ──────────────────────────────────

-- ============================================================================
-- The Jesus Index — admin platform controls + reserve /survey (migration 0060, Oct 2026)
--
-- 1. /survey is a new public page (the entire survey, read-only, generated
--    from the instrument). A static route shadows the [org] route, so no
--    organisation may claim the short name "survey" — its link would open
--    this page instead. Same pattern as 0057 (/see-a-demo).
--
-- 2. The Administrator console's "Console" tab gains the three controls the
--    console spec always drew but nothing could change without SQL:
--      critical_mass_gate          (org / region / city gate)
--      country_critical_mass_gate  (country gate)
--      publish_global_view         (the single switch that can overclaim)
--    They stay versioned config in platform_settings (CLAUDE.md #1, #3);
--    this only gives an administrator a logged way to move them.
--
--    Guard rails, all in the database:
--      · administrators only (my_role()), like set_org_status()
--      · an allow-list of keys — this is not a general settings editor
--      · gates are whole numbers ≥ 1
--      · publishing the global view is refused while the LIVE space has
--        fewer completed responses than critical_mass_gate. Sandbox (demo)
--        data never counts. Un-publishing is always allowed.
--      · every change is written to platform_settings_log with who, what,
--        old and new value — nothing about any respondent.
-- ============================================================================

insert into public.reserved_short_names (name, reason) values
  ('survey', 'site: /survey (the entire survey, read-only)')
on conflict (name) do nothing;

create table if not exists public.platform_settings_log (
  id          uuid primary key default gen_random_uuid(),
  actor       uuid references public.app_users(id),
  key         text not null,
  old_value   jsonb,
  new_value   jsonb not null,
  created_at  timestamptz not null default now()
);
alter table public.platform_settings_log enable row level security;
-- No policies: read only through admin_platform_controls() below.

-- ----------------------------------------------------------------------------
-- Read: the three settings, the live completed count beside them (the sample
-- size always sits next to the publish switch), and the last few changes.
-- ----------------------------------------------------------------------------
create or replace function public.admin_platform_controls()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() <> 'admin' then
    raise exception 'platform controls are for administrators';
  end if;
  return jsonb_build_object(
    'gate', setting_int('critical_mass_gate', 400),
    'country_gate', setting_int('country_critical_mass_gate', 2000),
    'global_view_published', setting_bool('publish_global_view', false),
    'live_completed', (
      select count(*)
        from sessions s
        join campaigns c on c.id = s.campaign_id
        join organisations o on o.id = c.org_id
       where s.completed and o.is_demo = false
    ),
    'log', coalesce((
      select jsonb_agg(x order by x.created_at desc) from (
        select l.key, l.old_value, l.new_value, l.created_at, u.email
          from platform_settings_log l
          left join auth.users u on u.id = l.actor
         order by l.created_at desc
         limit 5
      ) x
    ), '[]'::jsonb)
  );
end;
$$;
grant execute on function public.admin_platform_controls() to authenticated;

-- ----------------------------------------------------------------------------
-- Write: one allow-listed setting at a time, validated and logged.
-- ----------------------------------------------------------------------------
create or replace function public.admin_set_platform_setting(p_key text, p_value jsonb)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_old  jsonb;
  v_live bigint;
  v_gate int;
begin
  if my_role() <> 'admin' then
    raise exception 'only an administrator can change platform settings';
  end if;
  if p_key not in ('critical_mass_gate', 'country_critical_mass_gate', 'publish_global_view') then
    raise exception '% is not a setting this control can change', p_key;
  end if;

  if p_key in ('critical_mass_gate', 'country_critical_mass_gate') then
    if jsonb_typeof(p_value) <> 'number' or (p_value #>> '{}')::numeric <> floor((p_value #>> '{}')::numeric)
       or (p_value #>> '{}')::numeric < 1 then
      raise exception 'a gate must be a whole number of at least 1';
    end if;
  else
    if jsonb_typeof(p_value) <> 'boolean' then
      raise exception 'publish_global_view must be true or false';
    end if;
    if (p_value #>> '{}')::boolean then
      v_gate := setting_int('critical_mass_gate', 400);
      select count(*) into v_live
        from sessions s
        join campaigns c on c.id = s.campaign_id
        join organisations o on o.id = c.org_id
       where s.completed and o.is_demo = false;
      if v_live < v_gate then
        raise exception 'the live space has % completed responses; the global view stays unpublished until it reaches the gate of %', v_live, v_gate;
      end if;
    end if;
  end if;

  select value into v_old from platform_settings where key = p_key;
  if v_old is not distinct from p_value then
    return admin_platform_controls();
  end if;

  insert into platform_settings (key, value, updated_at) values (p_key, p_value, now())
  on conflict (key) do update set value = excluded.value, updated_at = now();

  insert into platform_settings_log (actor, key, old_value, new_value)
  values ((select id from app_users where id = auth.uid()), p_key, v_old, p_value);

  return admin_platform_controls();
end;
$$;
grant execute on function public.admin_set_platform_setting(text, jsonb) to authenticated;


-- ─── 0061_reserve_pitch_short_name.sql ─────────────────────────────────

-- ============================================================================
-- The Jesus Index — reserve the /pitch short name (migration 0061, round 8)
-- ============================================================================
-- /pitch now serves the leadership pitch (public/pitch/index.html, built from
-- the live instrument by scripts/build-pitch.mjs). Reserve the name so no
-- organisation can claim it as its survey short name and collide with it.
-- No data is touched.
insert into public.reserved_short_names (name, reason) values
  ('pitch', 'site: /pitch (leadership pitch, 0061)')
on conflict (name) do nothing;


-- ─── 0062_waitlist_notify_guard.sql ────────────────────────────────────

-- ============================================================================
-- The Jesus Index — the waitlist emails only answer a real, fresh sign-up
-- (migration 0062, launch readiness, Oct 2026)
-- ============================================================================
-- WHY
-- /api/waitlist-notify was unauthenticated and sent its "You're in" email to
-- whatever address was POSTed to it, with whatever organisation name came with
-- it. Anyone could use the site's verified sending domain to email anyone,
-- as often as they liked — burning the Resend quota and, worse, the domain's
-- sender reputation, which the sign-in (magic-link) emails depend on.
--
-- WHAT
-- waitlist_claim_notification(p_email, p_kind) — the route asks the database
-- before it sends anything:
--   * 'join': a waitlist row for that address created in the last
--     10 minutes whose confirmation has NOT been sent yet. The row is marked
--     sent in the same statement, so a second call (or a replay) gets nothing.
--   * 'setup_call': the same address said yes / maybe to a setup call in the
--     last 10 minutes, and the team hasn't been told yet. Marked the same way.
-- It returns what the database holds (email, organisation, role …) — the route
-- writes the email from THAT, never from the request body.
--
-- Residual: someone can still sign a stranger up once (exactly as before),
-- and that stranger then gets exactly one confirmation. Never two, never a
-- stream, and never text that wasn't saved as a sign-up first.
-- Nothing about any respondent is read or written.
-- ============================================================================

alter table public.waitlist_contacts
  add column if not exists confirmation_emailed_at timestamptz,
  add column if not exists setup_call_notified_at  timestamptz;

-- Rows that existed before this migration have already had (or missed) their
-- email; never let them be claimed now.
update public.waitlist_contacts
   set confirmation_emailed_at = coalesce(confirmation_emailed_at, created_at)
 where confirmation_emailed_at is null
   and created_at < now() - interval '10 minutes';

create or replace function public.waitlist_claim_notification(p_email text, p_kind text default 'join')
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_email citext := lower(btrim(coalesce(p_email, '')))::citext;
  v_row   jsonb;
begin
  if p_kind = 'join' then
    update waitlist_contacts w
       set confirmation_emailed_at = now()
     where w.email = v_email
       and w.created_at > now() - interval '10 minutes'
       and w.confirmation_emailed_at is null
    returning jsonb_build_object(
      'email', w.email, 'org_name', w.org_name, 'role', w.role, 'referral_code', w.referral_code)
      into v_row;
  elsif p_kind = 'setup_call' then
    update waitlist_contacts w
       set setup_call_notified_at = now()
     where w.email = v_email
       and w.updated_at > now() - interval '10 minutes'
       and w.setup_call in ('yes', 'maybe')
       and w.setup_call_notified_at is null
    returning jsonb_build_object(
      'email', w.email, 'org_name', w.org_name, 'role', w.role, 'setup_call', w.setup_call,
      'countries', array_to_string(w.countries, ', '), 'reach', w.reach_band)
      into v_row;
  else
    raise exception 'kind must be join or setup_call';
  end if;
  return v_row;  -- null: nothing to send
end;
$$;

revoke all on function public.waitlist_claim_notification(text, text) from public;
grant execute on function public.waitlist_claim_notification(text, text) to anon, authenticated;


-- ─── 0063_comms_stages.sql ─────────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — Communication in stages (migration 0063, launch readiness)
-- ============================================================================
-- WHY
-- The Collab → Org Administrator emails (0056) were one sequence: setting up
-- and launching a survey. The relationship goes on after that. The board now
-- has four stages, each its own sequence of steps:
--   launch   Launch                       — set up, consent, first survey, pitch documents
--   support  Support and Encouragement    — check in; make asking for help easy
--   reading  Reading your Data            — results, Collab Intelligence, consulting
--   global   Global Perspective           — part of something bigger, with live figures
--
-- WHAT
-- 1. comms_templates.stage (default 'launch' — every existing template is a
--    Launch template). Positions number the steps WITHIN a stage.
-- 2. admin_comms_templates() returns the stage; admin_comms_save_template()
--    takes it. The old six-argument function is dropped first, so a call with
--    named arguments can never be ambiguous (the 0027 overload lesson).
-- 3. admin_comms_global_facts(): the live figures the Global Perspective
--    emails may quote — organisations taking part, the countries THOSE
--    ORGANISATIONS are based in, and one worldwide total of completed
--    surveys. Live space only. No per-country respondent figure, so an email
--    can never say more about a place than the map's critical-mass gate allows.
-- 4. The new templates, seeded once (a re-run never overwrites an edit).
-- 5. Launch step 2 said "about seven minutes"; the survey is about eight (five
--    for the J12-only version). Corrected only where nobody has edited it.
--
-- Everything here is about ADULT STAFF of organisations. No respondent data
-- is read except one count of completed surveys.
-- ============================================================================

alter table public.comms_templates
  add column if not exists stage text not null default 'launch';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'comms_templates_stage_check') then
    alter table public.comms_templates
      add constraint comms_templates_stage_check check (stage in ('launch', 'support', 'reading', 'global'));
  end if;
end $$;


create or replace function public.admin_comms_templates()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_platform_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'key', t.key, 'title', t.title, 'subject', t.subject, 'body', t.body,
             'kind', t.kind, 'position', t.position, 'stage', t.stage, 'updated_at', t.updated_at,
             'updated_by', (select coalesce(u.full_name, u.email) from app_users u where u.id = t.updated_by))
           order by array_position(array['launch','support','reading','global'], t.stage),
                    (t.kind = 'update'), t.position nulls last, t.title)
      from comms_templates t
  ), '[]'::jsonb);
end;
$$;
grant execute on function public.admin_comms_templates() to authenticated;


drop function if exists public.admin_comms_save_template(text, text, text, text, text, int);

create or replace function public.admin_comms_save_template(
  p_key text, p_title text, p_subject text, p_body text,
  p_kind text default 'update', p_position int default null, p_stage text default null
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_key text := lower(btrim(coalesce(p_key, '')));
begin
  perform _require_platform_admin();
  if v_key = '' then
    -- A new template: derive a key from its title.
    v_key := left(regexp_replace(lower(btrim(coalesce(p_title, ''))), '[^a-z0-9]+', '_', 'g'), 50);
    v_key := btrim(v_key, '_');
    if length(v_key) < 2 then v_key := 'update'; end if;
    if exists (select 1 from comms_templates where key = v_key) then
      v_key := v_key || '_' || to_char(now(), 'YYYYMMDDHH24MISS');
    end if;
  end if;
  if p_kind not in ('sequence', 'update') then raise exception 'kind must be sequence or update'; end if;
  if p_stage is not null and p_stage not in ('launch', 'support', 'reading', 'global') then
    raise exception 'stage must be launch, support, reading or global';
  end if;

  insert into comms_templates (key, title, subject, body, kind, position, stage, updated_at, updated_by)
  values (v_key, btrim(p_title), btrim(p_subject), p_body, p_kind,
          case when p_kind = 'sequence' then p_position end, coalesce(p_stage, 'launch'), now(), auth.uid())
  on conflict (key) do update
     set title = excluded.title, subject = excluded.subject, body = excluded.body,
         kind = excluded.kind, position = excluded.position,
         -- Saving without a stage keeps the template where it is.
         stage = coalesce(p_stage, comms_templates.stage),
         updated_at = now(), updated_by = auth.uid();
  return jsonb_build_object('ok', true, 'key', v_key);
end;
$$;
grant execute on function public.admin_comms_save_template(text, text, text, text, text, int, text) to authenticated;


create or replace function public.admin_comms_global_facts()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_platform_admin();
  return jsonb_build_object(
    'org_count', (select count(*) from organisations o where not o.is_demo and o.status = 'active'),
    'countries', coalesce((
       select jsonb_agg(c order by c)
         from (select distinct btrim(o.country) c
                 from organisations o
                where not o.is_demo and o.status = 'active' and nullif(btrim(o.country), '') is not null) x
     ), '[]'::jsonb),
    'completion_count', (
       select count(*)
         from sessions s
         join campaigns c on c.id = s.campaign_id
         join organisations o on o.id = c.org_id
        where not o.is_demo and s.completed),
    'checked_at', now()
  );
end;
$$;
revoke all on function public.admin_comms_global_facts() from public;
grant execute on function public.admin_comms_global_facts() to authenticated;


-- Launch step 2: the survey length, where nobody has edited the seeded text.
update public.comms_templates
   set body = replace(body, 'It takes about seven minutes on a phone',
                      'It takes about eight minutes on a phone (about five for the J12-only version)')
 where key = 'step_2_first_survey' and updated_by is null
   and body like '%It takes about seven minutes on a phone%';


insert into public.comms_templates (key, title, subject, body, kind, position, stage) values

-- ── Launch ──────────────────────────────────────────────────────────────────
('launch_pitch_docs', 'Share it with your team: the pitch documents',
 'Bring your team along — the Jesus Index in three documents',
$t$Hi {{first_name}},

Most ministries don't run the Index alone. A pastor, a board, volunteers or a partner usually want to understand it first. We've made that easy.

Three documents, ready to download, print or forward: {{pitch_docs_url}}

- **The leadership pitch** — why a shared measure, how it works, and the promises it keeps. For your senior leaders or board.
- **The two-pager** — what the Index is and what a young person answers. For anyone who asks "what is this?"
- **The pitch and demo guide** — how to walk someone through it in ten minutes, step by step.

Two more places that help people see it for themselves:

- The full pitch, online: {{pitch_url}}
- See a Demo, with a fictional ministry, organisation and church and every figure invented: {{demo_url}}

If someone on your team has a question we haven't answered, just reply. We'd love to help.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 7, 'launch'),

-- ── Support and Encouragement ──────────────────────────────────────────────
('support_check_in', 'Checking in — how is it going?',
 'How is the Jesus Index going for {{org_name}}?',
$t$Hi {{first_name}},

A quick check-in from the Jesus Index team. How is it going for {{org_name}}?

Whatever stage you're at, if anything is unclear or stuck, we'd genuinely like to help. Just reply to this email — a real person reads it. People most often ask us about:

- **Getting set up** — your logo, colour and welcome message, or adding a colleague: {{team_url}}
- **Consent** — what to gather, especially for 13–17s, and how to confirm it: {{consent_url}}
- **Sending a survey** — test links, a link for each camp or group, printing a QR code: {{dashboard_url}}
- **Reading results** — what a number means and what to do about it: {{consult_url}}

A two-minute walkthrough of your dashboard is here any time: {{tour_url}}

No question is too small. Asking early saves a lot of time later.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 1, 'support'),

('support_encouragement', 'Keep going — what you are doing matters',
 'Keep going, {{first_name}} — this matters',
$t$Hi {{first_name}},

We wanted to say thank you. Taking time to ask young people how they are really following Jesus — not just whether they turned up — is not a small thing. You're helping {{org_name}} see what God is doing, and where the next step is.

A few things that help other ministries get more young people through the survey:

- **Give it time in the room.** Ten minutes at the start of a youth night beats "do it later" every time.
- **Say why.** Tell them it's anonymous, that nobody sees their answers, and that it helps you serve them better.
- **One link per moment.** A camp, a youth night and a small group each get their own link, so you can see each one: {{dashboard_url}}
- **Let them skip.** Every young person can skip a question or stop; that's part of what makes the answers honest.

If response is slower than you hoped, or something isn't working the way you expected, reply and tell us. We'll think it through with you.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 2, 'support'),

-- ── Reading your Data ──────────────────────────────────────────────────────
('reading_your_results', 'Reading your data',
 'Reading the {{org_name}} results',
$t$Hi {{first_name}},

Your dashboard is where {{org_name}}'s results live: {{dashboard_url}}

A few things to know as you read it:

- **Every number is about those who have completed the Index** — never your whole ministry or community. The number of people behind each score sits right beside it.
- **Small groups stay private.** A score appears once 10 people have completed the Index, so no number can point back to one young person.
- **Read the matrix as a journey.** Left to right is depth — Exposure, Response, Formation, Multiplication. Where a row narrows is where young people are getting stuck.
- **Two pictures, never mixed.** Those following Jesus feed the J12; those not yet following answer their own questions, shown separately.

Then look wider. **Collab Intelligence** shows the pooled picture across every ministry taking part, so you can see where {{org_name}} is like everyone else and where it's different: {{intelligence_url}}

Comparisons for a place open only once enough people there have completed the Index, so some views stay grey for a while. That's the Index being honest, not empty.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 1, 'reading'),

('reading_consulting', 'From a score to a strategy — consulting',
 'What should {{org_name}} do with these results?',
$t$Hi {{first_name}},

A score is only useful if it changes what you do next.

That's what the **"What does this mean?"** button on your dashboard is for. Ask anything about the view you're looking at — "why is Mission lower than Follow?", "what do we do about Formation?", "is this normal for a church our size?" — and it goes to a Collab facilitator with that view attached:

{{consult_url}}

A facilitator will come back to you to help turn what you see into a plan: one or two things to change this season, and how you'll know next year whether they worked.

Before you ask, it can help to look at Collab Intelligence, so you know how {{org_name}} compares with the pooled picture: {{intelligence_url}}

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 2, 'reading'),

-- ── Global Perspective ─────────────────────────────────────────────────────
('global_something_bigger', 'You are part of something bigger',
 '{{org_name}} is one of {{org_count}} organisations in the Jesus Index',
$t$Hi {{first_name}},

When {{org_name}} runs the Jesus Index, you're not doing it alone.

Right now **{{org_count}} organisations** in **{{country_count}} countries** are taking part: {{country_list}}.

Together, young people have completed the Index **{{completion_count}} times** so far. Every one of those answers stays anonymous, and every finding is about those who have completed the Index — never a whole country or community.

That's the point of a shared measure. Each ministry sees its own young people clearly. Together, we start to see what none of us could see alone: where young people are meeting Jesus, where the journey narrows, and what helps them go deeper — on the road to every young person having a real opportunity to follow Jesus by 2033.

The pooled picture grows here: {{intelligence_url}}

Thank you for being part of it.

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 1, 'global'),

('global_invite_peers', 'Bring the ministries around you',
 'Who else should be in the picture with {{org_name}}?',
$t$Hi {{first_name}},

Comparisons for a place switch on only once enough young people there have completed the Index — 400 for a city or area, 2,000 for a country. Until then, the map stays grey. Honestly.

The fastest way to get there is the ministries you already know. Today **{{org_count}} organisations** in **{{country_count}} countries** are taking part. Every church, school ministry or network that joins near you brings your area closer to comparisons you can all use.

It's free for every ministry, and it stays free. If you know someone who should be in the picture, send them here: {{site_url}}/join

And if you'd like to share why you're doing it, the pitch documents are ready to forward: {{pitch_docs_url}}

{{sender_name}}
The Jesus Index · jfindx.org$t$,
 'sequence', 2, 'global')

on conflict (key) do nothing;


-- ─── 0064_launch_settings.sql ──────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — launch settings (migration 0064, launch readiness)
-- ============================================================================
-- 1. REPORTING GATES CONFIRMED (decision 9). The working values become the
--    launch values, written explicitly so the database states them rather
--    than relying on earlier defaults:
--      min_group_n                 10    no score for fewer than 10 people
--      room_min_n                  10    the same floor for one survey link
--      critical_mass_gate         400    a city or area (none collected in v7)
--      country_critical_mass_gate 2000   a country
--    Still versioned config: a later migration can change any of them.
--
-- 2. THE SURVEY CONSENT STATEMENT, version 2026-10-v2. v1 had organisations
--    confirm that young people would be told "they can skip any question".
--    The 50 scored questions have no Skip, so that sentence was not true.
--    v2 says they can stop at any time (src/lib/consent.ts; same version
--    there). Survey consents given under v1 keep collecting for the
--    survey_consent_grace_days (14) after survey_consent_statement_since, then
--    ask to be reconfirmed — the mechanism migration 0053 built for exactly this.
--
-- Nothing about any respondent is read or changed.
-- ============================================================================

insert into public.platform_settings (key, value, note, updated_at) values
  ('min_group_n',                '10'::jsonb,   'Confirmed for launch (decision 9, migration 0064): no score for fewer than 10 people.', now()),
  ('room_min_n',                 '10'::jsonb,   'Confirmed for launch (decision 9, migration 0064): the same floor for a single survey link.', now()),
  ('critical_mass_gate',         '400'::jsonb,  'Confirmed for launch (decision 9, migration 0064): a city or area needs 400 completions.', now()),
  ('country_critical_mass_gate', '2000'::jsonb, 'Confirmed for launch (decision 9, migration 0064): a country needs 2,000 completions.', now())
on conflict (key) do update set value = excluded.value, note = excluded.note, updated_at = now();

update public.platform_settings
   set value = '"2026-10-v2"'::jsonb, updated_at = now(),
       note = 'Version of the per-survey consent statement (src/lib/consent.ts SURVEY_CONSENT_STATEMENT_VERSION). Bump both together. v2 (0064): "can stop at any time", no promise of skipping any question.'
 where key = 'survey_consent_statement_version';

update public.platform_settings
   set value = to_jsonb(now()), updated_at = now()
 where key = 'survey_consent_statement_since';


-- ─── 0065_unlock_collection.sql ────────────────────────────────────────

-- ============================================================================
-- The Jesus Index — UNLOCK COLLECTION (migration 0065)
-- ============================================================================
-- Migration 0048 locked collection: real links ran end to end but stored
-- nothing until pilot readiness was signed off. Readiness has been signed off
-- (who signed off and when is recorded in the pull request that adds this
-- file, as docs/PILOT_LAUNCH_CHECKLIST.md §6 requires).
--
-- From the moment this runs, a REAL link stores answers — for an organisation
-- whose organisation consent AND survey consent are both confirmed (0042,
-- 0053), within the age groups that survey was consented for. Every other
-- guard stays exactly as it was: no consent, no participation; under-13s and
-- over-30s leave at the first question with nothing kept; small groups stay
-- suppressed; the sandbox never mixes with the live space.
--
-- To lock again: a new migration setting it back to true. Never a toggle in
-- the Supabase dashboard. collection_locked() still FAILS CLOSED if this
-- setting is ever missing.
-- ============================================================================

update public.platform_settings
   set value = 'false'::jsonb, updated_at = now(),
       note = 'Unlocked for launch by migration 0065 after pilot readiness sign-off. Set back to true only by a new migration.'
 where key = 'collection_locked';


-- ─── 0066_rename_jesus_following_index.sql ─────────────────────────────

-- ============================================================================
-- The Jesus Following Index — the name in stored copy (migration 0066)
-- ============================================================================
-- Nov 2026: the public name changes from "The Jesus Index" to "The Jesus
-- Following Index", and the bare short form "the Index" is retired. The app's
-- own copy changes in code; this migration carries the same change into the
-- one place copy lives in the database: the Collab's email templates
-- (comms_templates — seeded by 0056 and 0063, editable in the console).
--
-- Deliberately narrow:
--   * Only the product name changes. A template an admin has edited keeps every
--     other word they wrote.
--   * comms_sends is NOT touched — it is the record of what was actually sent.
--   * Earlier migrations are history and are not edited; on a fresh database
--     they seed the old wording and this file renames it, exactly as in prod.
--   * "Exploration Index" (Route B) is a different index and is left alone;
--     the word boundaries below never match it.
--   * Idempotent: once renamed, neither pattern matches again.
-- ============================================================================

update public.comms_templates t
   set title   = r.title,
       subject = r.subject,
       body    = r.body,
       updated_at = now()
  from (
    select key,
           regexp_replace(replace(title,   'Jesus Index', 'Jesus Following Index'), '\m([Tt])he Index\M', '\1he Jesus Following Index', 'g') as title,
           regexp_replace(replace(subject, 'Jesus Index', 'Jesus Following Index'), '\m([Tt])he Index\M', '\1he Jesus Following Index', 'g') as subject,
           regexp_replace(replace(body,    'Jesus Index', 'Jesus Following Index'), '\m([Tt])he Index\M', '\1he Jesus Following Index', 'g') as body
      from public.comms_templates
  ) r
 where t.key = r.key
   and (t.title is distinct from r.title or t.subject is distinct from r.subject or t.body is distinct from r.body);


-- ─── 0067_us_spelling_and_collab_name.sql ──────────────────────────────

-- ============================================================================
-- US spelling and the Collab's name in stored copy (migration 0067)
-- ============================================================================
-- Dec 2026: the site standardizes on US spelling, and the Collab is always
-- "Next Gen Global Collab" (never "NextGen Global Collab" / "NextGen Collab").
-- The app's own copy changes in code; this carries the same change into the
-- one place copy lives in the database: the Collab's email templates
-- (comms_templates — seeded by 0056 and 0063, editable in the console).
--
-- Same rules as 0066:
--   * Only these words change; an admin's own edits keep every other word.
--   * comms_sends is NOT touched — it is the record of what was sent.
--   * Earlier migrations are history and are not edited.
--   * Word-bounded and idempotent: once changed, nothing matches again.
-- ============================================================================

update public.comms_templates t
   set title   = r.title,
       subject = r.subject,
       body    = r.body,
       updated_at = now()
  from (
    select key,
           regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(title,
             'NextGen Global Collab|NextGen Collab', 'Next Gen Global Collab', 'g'),
             '\m([Oo])rganis(e|es|ed|ing|ation|ations|ational)\M', '\1rganiz\2', 'g'),
             '\mORGANIS(ATION|ATIONS)\M', 'ORGANIZ\1', 'g'),
             '\m([Cc])olour(s|ed|ing|ful)?\M', '\1olor\2', 'g'),
             '\m([Ll])abelled\M', '\1abeled', 'g') as title,
           regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(subject,
             'NextGen Global Collab|NextGen Collab', 'Next Gen Global Collab', 'g'),
             '\m([Oo])rganis(e|es|ed|ing|ation|ations|ational)\M', '\1rganiz\2', 'g'),
             '\mORGANIS(ATION|ATIONS)\M', 'ORGANIZ\1', 'g'),
             '\m([Cc])olour(s|ed|ing|ful)?\M', '\1olor\2', 'g'),
             '\m([Ll])abelled\M', '\1abeled', 'g') as subject,
           regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(body,
             'NextGen Global Collab|NextGen Collab', 'Next Gen Global Collab', 'g'),
             '\m([Oo])rganis(e|es|ed|ing|ation|ations|ational)\M', '\1rganiz\2', 'g'),
             '\mORGANIS(ATION|ATIONS)\M', 'ORGANIZ\1', 'g'),
             '\m([Cc])olour(s|ed|ing|ful)?\M', '\1olor\2', 'g'),
             '\m([Ll])abelled\M', '\1abeled', 'g') as body
      from public.comms_templates
  ) r
 where t.key = r.key
   and (t.title is distinct from r.title or t.subject is distinct from r.subject or t.body is distinct from r.body);

-- /organisation became /organization (the old path redirects). Reserve both so
-- no organization can claim either as its survey short name.
insert into public.reserved_short_names (name, reason) values
  ('organization', 'site: /organization (0067)'),
  ('organisation', 'site: redirects to /organization (0067)')
on conflict (name) do nothing;


-- ─── 0068_activity_suite.sql ───────────────────────────────────────────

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


-- ─── 0069_suite_rollups_years_demo.sql ─────────────────────────────────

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


-- ─── 0070_consent_per_country.sql ──────────────────────────────────────

-- ============================================================================
-- 0070 · Consent: one affirmation per organization, then one confirmation per
--        country, per survey.
--
-- Asked by Word of Life (Dec 2026): "I confirm consent for the US now; later I
-- onboard someone in Argentina. Can I add that, separately?" Before this, a
-- survey had ONE consent row listing all its countries, so adding a country
-- meant re-confirming the whole survey and superseding the US confirmation.
--
-- 1. THE ORGANIZATION LEVEL becomes an affirmation about the future: "we will
--    gather the consent our context requires for every survey we send"
--    (src/lib/consent.ts, statement 2026-12-v2). Wording changed, so the
--    version changes with it (the rule from 0042). Organizations that
--    confirmed v1 keep collecting on every survey they have already
--    confirmed; the console asks them to re-affirm before they add a country.
--
-- 2. THE SURVEY LEVEL is per country. survey_consents gains country_code: one
--    current row per (organization, survey, country). Confirming Argentina
--    adds an Argentina row and leaves the United States row alone; withdrawing
--    one country (revoke_survey_country_consent) leaves the others collecting.
--    confirm_survey_consent() keeps its signature: several countries at once
--    still works, and makes one row each. Existing multi-country rows are
--    split into one row per country, keeping who confirmed and when; the
--    original stays in the register, marked as split.
--
--    A survey is open while at least one of its countries is confirmed. The
--    age groups it accepts are the union of its confirmed countries' groups.
--    The respondent's country is asked at the END of the survey (v7), so the
--    database cannot refuse a respondent by country at the first screen;
--    per-country confirmation is the organization's record of where it has
--    gathered consent, as it was before. Flagged for researchers: a later
--    version could ask country first if per-country enforcement is wanted.
--
-- 3. The per-survey statement text is unchanged ("This survey will run in
--    <country> and invites…"), so its version is NOT bumped and no survey
--    needs reconfirming.
--
-- Staff records only. Nothing about any respondent is read or changed.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. The organization affirmation, version 2026-12-v2
-- ----------------------------------------------------------------------------
update public.platform_settings
   set value = '"2026-12-v2"'::jsonb, updated_at = now(),
       note = 'Version of the organization consent affirmation (src/lib/consent.ts CONSENT_STATEMENT_VERSION). Bump both together. v2 (0070): an affirmation that the organization will gather consent for every survey it sends; each survey is then confirmed country by country.'
 where key = 'consent_statement_version';

-- ----------------------------------------------------------------------------
-- 2. One row per country
-- ----------------------------------------------------------------------------
alter table public.survey_consents add column if not exists country_code text;
comment on column public.survey_consents.country_code is
  'The one country this confirmation covers (a code from consent_country_rules, or OTHER:<name>). Current rows always have one; country_codes mirrors it as a one-element array for older readers. Migration 0070.';

-- Fill one from the other, so older writers (and the test helpers) that only
-- give country_codes keep working.
create or replace function public.survey_consents_fill_country()
returns trigger language plpgsql as $$
begin
  if new.country_code is null and coalesce(array_length(new.country_codes, 1), 0) = 1 then
    new.country_code := new.country_codes[1];
  end if;
  if new.country_code is not null and (new.country_codes is null or new.country_codes <> array[new.country_code]) then
    new.country_codes := array[new.country_code];
  end if;
  return new;
end $$;

drop trigger if exists survey_consents_fill_country on public.survey_consents;
create trigger survey_consents_fill_country
  before insert on public.survey_consents
  for each row execute function public.survey_consents_fill_country();

-- The old "one current row per survey" rule goes before the split.
drop index if exists public.survey_consents_one_current;

-- Single-country rows (current or not) simply take their code.
update public.survey_consents
   set country_code = country_codes[1]
 where country_code is null and coalesce(array_length(country_codes, 1), 0) = 1;

-- Current multi-country rows: one new row per country, same person and time.
do $$
declare r public.survey_consents; c text;
begin
  for r in select * from public.survey_consents
            where revoked_at is null and country_code is null loop
    foreach c in array r.country_codes loop
      insert into public.survey_consents (org_id, distribution_link_id, survey_statement_version, why_consent_version,
                                          country_code, country_codes, age_bands, includes_minors, parental_consent_method,
                                          ethics_reference, local_advice_reference, confirmed_by, confirmed_at)
      values (r.org_id, r.distribution_link_id, r.survey_statement_version, r.why_consent_version,
              c, array[c], r.age_bands, r.includes_minors, r.parental_consent_method,
              r.ethics_reference, r.local_advice_reference, r.confirmed_by, r.confirmed_at);
    end loop;
    update public.survey_consents
       set revoked_at = now(), revoke_reason = 'split into one confirmation per country (migration 0070)'
     where id = r.id;
  end loop;
end $$;

create unique index if not exists survey_consents_one_current_per_country
  on public.survey_consents (org_id, coalesce(distribution_link_id, '00000000-0000-0000-0000-000000000000'::uuid), country_code)
  where revoked_at is null;

alter table public.survey_consents drop constraint if exists survey_consents_current_has_country;
alter table public.survey_consents
  add constraint survey_consents_current_has_country check (revoked_at is not null or country_code is not null);

comment on table public.survey_consents is
  'One row per consent confirmation for one country of one survey sent (the org''s own link: distribution_link_id null; or a room link). Append-only: superseded and withdrawn rows stay, with who and when. Staff data only. Migrations 0053, 0070.';

-- ----------------------------------------------------------------------------
-- 3. Reading a survey's state across its countries
-- ----------------------------------------------------------------------------

-- Is the platform's survey statement still accepting this row's version?
create or replace function public._survey_consent_version_ok(p_version text)
returns boolean language sql stable security definer set search_path = public as $$
  select p_version = (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version')
      or now() < coalesce((select (value #>> '{}')::timestamptz from platform_settings where key = 'survey_consent_statement_since'), now())
                 + make_interval(days => setting_int('survey_consent_grace_days', 14));
$$;
revoke all on function public._survey_consent_version_ok(text) from public, anon, authenticated;

-- current (some country on the current statement) · outdated (older, within
-- grace) · expired (older, past grace) · revoked (had some, none now) · none
create or replace function public._survey_consent_state(p_org uuid, p_link uuid)
returns text language plpgsql stable security definer set search_path = public as $$
declare v_cur text := (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version');
begin
  if not exists (select 1 from survey_consents where org_id = p_org and distribution_link_id is not distinct from p_link and revoked_at is null) then
    return case when exists (select 1 from survey_consents where org_id = p_org and distribution_link_id is not distinct from p_link)
                then 'revoked' else 'none' end;
  end if;
  if exists (select 1 from survey_consents where org_id = p_org and distribution_link_id is not distinct from p_link
                and revoked_at is null and survey_statement_version = v_cur) then
    return 'current';
  end if;
  if now() < coalesce((select (value #>> '{}')::timestamptz from platform_settings where key = 'survey_consent_statement_since'), now())
             + make_interval(days => setting_int('survey_consent_grace_days', 14)) then
    return 'outdated';
  end if;
  return 'expired';
end $$;

-- The age groups a survey accepts: every group any of its collecting countries invites.
create or replace function public._survey_consent_bands(p_org uuid, p_link uuid)
returns text[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct b order by b), '{}'::text[])
    from survey_consents s, unnest(s.age_bands) b
   where s.org_id = p_org and s.distribution_link_id is not distinct from p_link
     and s.revoked_at is null and _survey_consent_version_ok(s.survey_statement_version);
$$;
revoke all on function public._survey_consent_bands(uuid, uuid) from public, anon, authenticated;

-- One survey's countries, each with its own confirmation.
create or replace function public._survey_consent_countries(p_org uuid, p_link uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'country_code', s.country_code,
           'state', case when s.survey_statement_version = (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version') then 'current'
                         when _survey_consent_version_ok(s.survey_statement_version) then 'outdated' else 'expired' end,
           'confirmed_at', s.confirmed_at,
           'confirmed_by', (select coalesce(full_name, email) from app_users where id = s.confirmed_by),
           'age_bands', to_jsonb(s.age_bands),
           'includes_minors', s.includes_minors,
           'parental_consent_method', s.parental_consent_method,
           'ethics_reference', s.ethics_reference,
           'local_advice_reference', s.local_advice_reference,
           'statement_version', s.survey_statement_version)
         order by s.confirmed_at, s.country_code), '[]'::jsonb)
    from survey_consents s
   where s.org_id = p_org and s.distribution_link_id is not distinct from p_link and s.revoked_at is null;
$$;
revoke all on function public._survey_consent_countries(uuid, uuid) from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 4. Enforcement — the same rules, read across countries
-- ----------------------------------------------------------------------------
create or replace function public.refuse_sessions_without_survey_consent()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_demo boolean;
begin
  select c.org_id, coalesce(o.is_demo, false) into v_org, v_demo
    from campaigns c join organisations o on o.id = c.org_id where c.id = new.campaign_id;
  if v_demo then return new; end if;
  if not survey_consent_ok(v_org, new.distribution_link_id) then
    raise exception 'this survey has not been confirmed for consent and is not collecting responses';
  end if;
  if new.age_band is not null and not (new.age_band = any (_survey_consent_bands(v_org, new.distribution_link_id))) then
    raise exception 'this survey is not open to this age group';
  end if;
  return new;
end $$;

create or replace function public.refuse_unconsented_age_band()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_demo boolean;
begin
  if new.age_band is null or new.age_band is not distinct from old.age_band then return new; end if;
  select c.org_id, coalesce(o.is_demo, false) into v_org, v_demo
    from campaigns c join organisations o on o.id = c.org_id where c.id = new.campaign_id;
  if v_demo then return new; end if;
  if not (new.age_band = any (_survey_consent_bands(v_org, new.distribution_link_id))) then
    raise exception 'this survey is not open to this age group';
  end if;
  return new;
end $$;

-- What the respondent's phone may know: open, and to which age groups. No
-- countries, no staff names, no dates.
create or replace function public.survey_consent_public(p_org_slug text, p_link_slug text default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org public.organisations%rowtype; v_link uuid;
begin
  select * into v_org from organisations where short_name = p_org_slug or slug = p_org_slug limit 1;
  if not found then return jsonb_build_object('open', false); end if;
  if coalesce(v_org.is_demo, false) then return jsonb_build_object('open', true, 'age_bands', null); end if;
  if p_link_slug is not null then
    select id into v_link from distribution_links where org_id = v_org.id and slug = p_link_slug;
    if v_link is null then return jsonb_build_object('open', false); end if;
  end if;
  if v_org.consent_attested_at is null or not survey_consent_ok(v_org.id, v_link) then
    return jsonb_build_object('open', false);
  end if;
  return jsonb_build_object('open', true, 'age_bands', to_jsonb(_survey_consent_bands(v_org.id, v_link)));
end $$;
grant execute on function public.survey_consent_public(text, text) to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 5. Status, confirm, withdraw
-- ----------------------------------------------------------------------------

-- The survey as a whole (as before: the latest confirmation's details, and
-- every confirmed country) plus `countries`, one entry per country.
create or replace function public.survey_consent_status(p_org_slug text, p_link_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_org uuid := _require_org_member(p_org_slug); r survey_consents;
begin
  r := _survey_consent_current(v_org, p_link_id);
  return jsonb_build_object(
    'link_id', p_link_id,
    'state', _survey_consent_state(v_org, p_link_id),
    'confirmed_at', r.confirmed_at,
    'confirmed_by', (select coalesce(full_name, email) from app_users where id = r.confirmed_by),
    'country_codes', (select to_jsonb(array_agg(s.country_code order by s.confirmed_at, s.country_code))
                        from survey_consents s
                       where s.org_id = v_org and s.distribution_link_id is not distinct from p_link_id and s.revoked_at is null),
    'age_bands', case when r.id is null then null else to_jsonb(_survey_consent_bands(v_org, p_link_id)) end,
    'includes_minors', case when r.id is null then null
                            else exists (select 1 from unnest(_survey_consent_bands(v_org, p_link_id)) b where _band_is_minor(b)) end,
    'parental_consent_method', r.parental_consent_method,
    'ethics_reference', r.ethics_reference,
    'local_advice_reference', r.local_advice_reference,
    'statement_version', r.survey_statement_version,
    'why_consent_version', r.why_consent_version,
    'countries', _survey_consent_countries(v_org, p_link_id));
end $$;
grant execute on function public.survey_consent_status(text, uuid) to authenticated;

create or replace function public.confirm_survey_consent(
  p_org_slug text,
  p_link_id uuid,
  p_country_codes text[],
  p_age_bands text[],
  p_parental_consent_method text,
  p_ethics_reference text,
  p_local_advice_reference text,
  p_statement_version text,
  p_why_consent_version text
) returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_org public.organisations%rowtype;
  v_auth text;
  v_bands text[] := _invitable_age_bands();
  v_minors boolean;
  v_blocked text[];
  v_unknown text[];
  v_codes text[];
  c text;
  v_org_current text := (select value #>> '{}' from platform_settings where key = 'consent_statement_version');
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select * into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if not found then raise exception 'organisation not found'; end if;
  v_auth := _org_admin_authority(v_org.id);
  if v_auth is null then raise exception 'only an organisation admin can confirm consent for a survey'; end if;

  if v_org.consent_attested_at is null or v_org.consent_statement_version is distinct from v_org_current then
    raise exception 'confirm consent for your organisation first (Survey settings → Consent)';
  end if;
  if p_statement_version is distinct from (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version')
     or p_why_consent_version is distinct from (select value #>> '{}' from platform_settings where key = 'why_consent_version') then
    raise exception 'the consent text has changed — reload the page and read the current version';
  end if;
  if p_link_id is not null and not exists (select 1 from distribution_links where id = p_link_id and org_id = v_org.id) then
    raise exception 'link not found';
  end if;
  if p_link_id is not null and exists (select 1 from distribution_links where id = p_link_id and is_test) then
    raise exception 'test links never collect real answers and need no consent';
  end if;

  select array_agg(distinct btrim(x)) into v_codes from unnest(p_country_codes) x where nullif(btrim(x), '') is not null;
  if coalesce(array_length(v_codes, 1), 0) = 0 then raise exception 'say which countries this survey runs in'; end if;
  select array_agg(x) into v_unknown from unnest(v_codes) x
   where x !~ '^OTHER:.{2,}$' and not exists (select 1 from consent_country_rules r where r.country_code = x);
  if v_unknown is not null then raise exception 'unknown country code(s): %', array_to_string(v_unknown, ', '); end if;
  select array_agg(r.country) into v_blocked from consent_country_rules r
   where r.country_code = any (v_codes) and r.care_level = 'block_until_advice';
  if v_blocked is not null and nullif(btrim(coalesce(p_local_advice_reference, '')), '') is null then
    raise exception 'record the local legal advice you have taken for: %', array_to_string(v_blocked, ', ');
  end if;

  if coalesce(array_length(p_age_bands, 1), 0) = 0 then raise exception 'say which age groups this survey invites'; end if;
  if exists (select 1 from unnest(p_age_bands) b where not (b = any (v_bands))) then
    raise exception 'age groups must be among: %', array_to_string(v_bands, ', ');
  end if;
  v_minors := exists (select 1 from unnest(p_age_bands) b where _band_is_minor(b));
  if v_minors and p_parental_consent_method = 'not_applicable_adults_only' then
    raise exception 'this survey invites under-18s: say how parental consent was gathered';
  end if;
  if not v_minors and p_parental_consent_method is distinct from 'not_applicable_adults_only' then
    p_parental_consent_method := 'not_applicable_adults_only';
  end if;

  -- Only the countries named here are replaced; every other country stays as it was.
  foreach c in array v_codes loop
    update survey_consents set revoked_at = now(), revoked_by = auth.uid(), revoke_reason = 'superseded'
     where org_id = v_org.id and distribution_link_id is not distinct from p_link_id
       and country_code = c and revoked_at is null;
    insert into survey_consents (org_id, distribution_link_id, survey_statement_version, why_consent_version,
                                 country_code, country_codes, age_bands, includes_minors, parental_consent_method,
                                 ethics_reference, local_advice_reference, confirmed_by)
    values (v_org.id, p_link_id, p_statement_version, p_why_consent_version, c, array[c], p_age_bands, v_minors,
            p_parental_consent_method, nullif(btrim(p_ethics_reference), ''), nullif(btrim(p_local_advice_reference), ''), auth.uid());
  end loop;

  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org.id, v_auth, 'confirm_survey_consent',
          jsonb_build_object('link_id', p_link_id, 'countries', v_codes, 'age_bands', p_age_bands,
                             'statement_version', p_statement_version, 'why_consent_version', p_why_consent_version));

  return survey_consent_status(p_org_slug, p_link_id);
end $$;
revoke all on function public.confirm_survey_consent(text, uuid, text[], text[], text, text, text, text, text) from public, anon;
grant execute on function public.confirm_survey_consent(text, uuid, text[], text[], text, text, text, text, text) to authenticated;

-- Withdraw ONE country of one survey. The survey keeps collecting while any
-- other country is confirmed. (revoke_survey_consent still withdraws all.)
create or replace function public.revoke_survey_country_consent(p_org_slug text, p_link_id uuid, p_country_code text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_auth text; v_n int;
begin
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'organisation not found'; end if;
  v_auth := _org_admin_authority(v_org);
  if v_auth is null then raise exception 'only an organisation admin can withdraw consent for a survey'; end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then raise exception 'say why consent is withdrawn'; end if;
  update survey_consents set revoked_at = now(), revoked_by = auth.uid(), revoke_reason = p_reason
   where org_id = v_org and distribution_link_id is not distinct from p_link_id
     and country_code = p_country_code and revoked_at is null;
  get diagnostics v_n = row_count;
  if v_n = 0 then raise exception 'that country is not confirmed for this survey'; end if;
  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org, v_auth, 'revoke_survey_country_consent',
          jsonb_build_object('link_id', p_link_id, 'country', p_country_code, 'reason', p_reason));
  return survey_consent_status(p_org_slug, p_link_id);
end $$;
revoke all on function public.revoke_survey_country_consent(text, uuid, text, text) from public, anon;
grant execute on function public.revoke_survey_country_consent(text, uuid, text, text) to authenticated;


-- ─── 0071_launch_plans.sql ─────────────────────────────────────────────

-- ============================================================================
-- 0071 · Launch plans: getting each organization from "signed up" to "first
--        survey out", one organization at a time.
--
-- December 2026: eleven organizations had a survey link and none had a single
-- response. The Communication templates (0056, 0063) are the same for
-- everyone; what each organization needs next is not. This adds:
--
-- 1. org_launch_plans — one row per organization, written by administrators:
--    a target date and the moment it hangs on (a camp, a youth weekend), the
--    countries planned, a rough number to invite, how the link will be shared,
--    what is in the way in their words, the Collab person walking with them,
--    the next check-in date and notes. Adult staff planning only.
--
-- 2. admin_launch_board() — administrators only. Every organization with what
--    the platform already knows about its road to launch: its Org
--    Administrator (signed in, or invited only), its consent affirmation, each
--    survey's confirmed countries, whether it has tried a test link, how many
--    completions it has (a count — never anything about a person), the plan,
--    and the last email it was sent. The console turns this into a checklist
--    and the next step (src/lib/launch.ts), so the same facts drive the
--    checklist, the email and the board.
--
-- 3. admin_save_launch_plan(org, plan) — administrators only, logged.
--
-- 4. A "Get the ball rolling" template (Launch stage, one-off) written with the
--    new per-organization placeholders: {{launch_checklist}},
--    {{launch_next_step}}, {{launch_next_step_how}}, {{launch_next_step_url}},
--    {{launch_plan_line}}, {{launch_when}} … filled from the board at send time.
--
-- Nothing here reads or writes a respondent's answers.
-- ============================================================================

create table if not exists public.org_launch_plans (
  org_id            uuid primary key references public.organisations(id) on delete cascade,
  target_date       date,
  launch_moment     text check (launch_moment is null or length(launch_moment) <= 160),
  planned_countries text[] not null default '{}',
  expected_reach    int check (expected_reach is null or expected_reach between 0 and 10000000),
  channel           text check (channel is null or length(channel) <= 160),
  blockers          text check (blockers is null or length(blockers) <= 2000),
  collab_owner      text check (collab_owner is null or length(collab_owner) <= 120),
  next_touch        date,
  notes             text check (notes is null or length(notes) <= 4000),
  updated_at        timestamptz not null default now(),
  updated_by        uuid references auth.users(id) on delete set null
);
comment on table public.org_launch_plans is
  'Each organization''s plan to launch its first survey, kept by administrators. Adult staff planning only; nothing about respondents. Migration 0071.';
alter table public.org_launch_plans enable row level security;
-- No policies: read and written only through the admin functions below.

-- ----------------------------------------------------------------------------
-- The board
-- ----------------------------------------------------------------------------
create or replace function public.admin_launch_board(p_include_sandbox boolean default false)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_cur text := (select value #>> '{}' from platform_settings where key = 'consent_statement_version');
begin
  perform _require_platform_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'org_id', o.id, 'slug', o.slug, 'short_name', coalesce(o.short_name, o.slug), 'name', o.name,
      'country', o.country, 'status', o.status, 'is_demo', o.is_demo, 'created_at', o.created_at,
      -- The Org Administrator: a signed-in member first, else the open invitation.
      'org_admin', coalesce(
        (select jsonb_build_object('email', lower(u.email), 'name', u.full_name, 'source', 'member')
           from org_members m join app_users u on u.id = m.user_id
          where m.org_id = o.id and m.role = 'org_admin' and m.status = 'active' and u.email is not null
          order by m.created_at limit 1),
        (select jsonb_build_object('email', lower(i.email::text), 'name', i.full_name, 'source', 'invite', 'invited_at', i.created_at)
           from org_invites i
          where i.org_id = o.id and i.role = 'org_admin' and i.accepted_at is null
          order by i.created_at desc limit 1)),
      'team', (select count(*) from org_members m where m.org_id = o.id and m.status = 'active'),
      'org_consent', jsonb_build_object(
        'attested', o.consent_attested_at is not null,
        'attested_at', o.consent_attested_at,
        'current', o.consent_attested_at is not null and o.consent_statement_version is not distinct from v_cur),
      'surveys', (
        select coalesce(jsonb_agg(jsonb_build_object(
                 'link_id', x.id, 'name', x.name,
                 'state', _survey_consent_state(o.id, x.id),
                 'countries', (select coalesce(to_jsonb(array_agg(s.country_code order by s.confirmed_at)), '[]'::jsonb)
                                 from survey_consents s
                                where s.org_id = o.id and s.distribution_link_id is not distinct from x.id and s.revoked_at is null))
               order by x.ord, x.name), '[]'::jsonb)
          from (select null::uuid id, 'Your survey'::text name, 0 ord
                union all
                select l.id, l.name, 1 from distribution_links l where l.org_id = o.id and not l.is_test) x),
      'test_links', (select count(*) from distribution_links l where l.org_id = o.id and l.is_test),
      'tests_completed', (select count(*) from test_sessions t where t.org_id = o.id and t.completed),
      -- Counts only: how many surveys were finished, and when the last one was.
      'completions', (select count(*) from sessions s join campaigns c on c.id = s.campaign_id
                       where c.org_id = o.id and s.completed),
      'last_completion_on', (select max(s.created_at)::date from sessions s join campaigns c on c.id = s.campaign_id
                              where c.org_id = o.id and s.completed),
      'min_group_n', setting_int('min_group_n', 10),
      'plan', (select jsonb_build_object(
                 'target_date', p.target_date, 'launch_moment', p.launch_moment,
                 'planned_countries', to_jsonb(p.planned_countries), 'expected_reach', p.expected_reach,
                 'channel', p.channel, 'blockers', p.blockers, 'collab_owner', p.collab_owner,
                 'next_touch', p.next_touch, 'notes', p.notes, 'updated_at', p.updated_at,
                 'updated_by', (select coalesce(full_name, email) from app_users where id = p.updated_by))
                 from org_launch_plans p where p.org_id = o.id),
      'last_email', (select jsonb_build_object('sent_at', s.sent_at, 'subject', s.subject, 'template_key', s.template_key)
                       from comms_sends s where s.org_id = o.id and s.status = 'sent'
                      order by s.sent_at desc limit 1)
    ) order by o.name)
    from organisations o
   where o.status <> 'closed' and (p_include_sandbox or not o.is_demo)), '[]'::jsonb);
end $$;
grant execute on function public.admin_launch_board(boolean) to authenticated;

create or replace function public.admin_save_launch_plan(p_org_slug text, p_plan jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_org uuid; v_countries text[];
begin
  perform _require_platform_admin();
  select id into v_org from organisations where slug = p_org_slug or short_name = p_org_slug limit 1;
  if v_org is null then raise exception 'organisation not found'; end if;

  select coalesce(array_agg(distinct btrim(c)) filter (where nullif(btrim(c), '') is not null), '{}')
    into v_countries
    from jsonb_array_elements_text(coalesce(p_plan->'planned_countries', '[]'::jsonb)) c;

  insert into org_launch_plans as p (org_id, target_date, launch_moment, planned_countries, expected_reach, channel,
                                     blockers, collab_owner, next_touch, notes, updated_at, updated_by)
  values (v_org,
          nullif(p_plan->>'target_date', '')::date,
          nullif(btrim(coalesce(p_plan->>'launch_moment', '')), ''),
          v_countries,
          nullif(p_plan->>'expected_reach', '')::int,
          nullif(btrim(coalesce(p_plan->>'channel', '')), ''),
          nullif(btrim(coalesce(p_plan->>'blockers', '')), ''),
          nullif(btrim(coalesce(p_plan->>'collab_owner', '')), ''),
          nullif(p_plan->>'next_touch', '')::date,
          nullif(btrim(coalesce(p_plan->>'notes', '')), ''),
          now(), auth.uid())
  on conflict (org_id) do update set
    target_date = excluded.target_date, launch_moment = excluded.launch_moment,
    planned_countries = excluded.planned_countries, expected_reach = excluded.expected_reach,
    channel = excluded.channel, blockers = excluded.blockers, collab_owner = excluded.collab_owner,
    next_touch = excluded.next_touch, notes = excluded.notes, updated_at = now(), updated_by = auth.uid();

  insert into campaign_action_log (actor, org_id, authority, action, detail)
  values (auth.uid(), v_org, 'administrator', 'save_launch_plan',
          jsonb_build_object('target_date', p_plan->>'target_date', 'countries', v_countries));

  return (select x from jsonb_array_elements(admin_launch_board(true)) x where (x->>'org_id')::uuid = v_org);
end $$;
revoke all on function public.admin_save_launch_plan(text, jsonb) from public, anon;
grant execute on function public.admin_save_launch_plan(text, jsonb) to authenticated;

-- ----------------------------------------------------------------------------
-- The "Get the ball rolling" template (editable like every other)
-- ----------------------------------------------------------------------------
insert into public.comms_templates (key, title, subject, body, kind, position, stage) values
('launch_ball_rolling', 'Get the ball rolling (written for each organization)',
 '{{org_name}}: your next step to a first survey',
$t$Hi {{first_name}},

Thank you for bringing {{org_name}} into the Jesus Following Index. We'd love to help you get your first survey out{{launch_when}}.

Here's where {{org_name}} is today:

{{launch_checklist}}

**Your next step: {{launch_next_step}}**
{{launch_next_step_how}}
{{launch_next_step_url}}

{{launch_plan_line}}

If anything is in the way, just reply to this email. We're glad to get on a 20-minute call and set it up with you.

{{sender_name}}
The Jesus Following Index · jfindx.org$t$,
 'update', null, 'launch')
on conflict (key) do nothing;


-- ─── 0072_suite_reference_demo.sql ─────────────────────────────────────

-- ============================================================================
-- 0072 · Ministry Suite: ONE reference demo, with real demo data in it.
--
-- 0069's "Build demo Suites" fills every demo organization (26 of them), and
-- only steers by Index results those organizations happen to have. What is
-- wanted is a single, complete Suite to look at and point people to.
--
-- suite_reference_demo() (administrators only) makes or refreshes exactly one
-- demo organization, "Riverside Youth · Ministry Suite demo" (/suite-demo):
--   - its own demo Jesus Following Index results: 48 completed surveys in each
--     of the last three years, rising in Response and Formation, so the
--     "Counts and Index" view has an Index side that clears the minimum group;
--   - three years of Suite counts built by 0069's suite_demo_seed() from those
--     results: weekly gatherings, youth nights, events, group snapshots,
--     milestones and a written reflection.
-- It is is_demo = true: the sandbox, never the live space, and
-- supabase/delete_demo_data.sql removes it with every other demo organization.
-- The Index answers are invented, marked as demo like every other sandbox
-- answer, and nobody answered them.
--
-- On a database that already holds demo data (the hosted one), this migration
-- builds the reference demo once, so it is there to open. A fresh database
-- (npm run db:bootstrap) has no demo data and stays empty: the console's
-- "Build the reference Suite" button makes it on demand.
-- ============================================================================

create or replace function public._suite_reference_build()
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_org   uuid;
  v_iv    uuid;
  v_sv    text;
  v_camp  uuid;
  v_bands text[] := _suite_age_bands();
  v_y     int := extract(year from current_date)::int;
  v_sess  int := 0;
  y int; i int; v_at timestamptz; v_sid uuid; v_band text;
  v_seed jsonb;
begin
  insert into organisations (slug, short_name, name, brand_color, country, region, is_demo, verified, membership_tier)
  values ('suite-demo', 'suite-demo', 'Riverside Youth · Ministry Suite demo', '#2f80c4', 'United States', 'North America',
          true, true, 'external')
  on conflict (slug) do update set is_demo = true
  returning id into v_org;
  update organisations set status = 'active' where id = v_org and status is distinct from 'active';
  if not (select is_demo from organisations where id = v_org) then
    raise exception 'suite-demo exists and is not a demo organization';
  end if;

  -- The live instrument (else the newest with scored items).
  select iv.id, iv.scoring_version into v_iv, v_sv
    from instrument_versions iv
   where exists (select 1 from items i where i.instrument_version_id = iv.id and i.scored)
   order by (iv.status = 'active') desc, iv.created_at desc limit 1;
  if v_iv is null then raise exception 'no instrument with scored items to build demo answers from'; end if;

  insert into campaigns (org_id, slug, instrument_version_id, scoring_version, locale, active, source_label)
  values (v_org, 'default', v_iv, coalesce(v_sv, 'v0.1.0'), 'en', true, 'demo')
  on conflict (org_id, slug) do nothing;
  select id into v_camp from campaigns where org_id = v_org and slug = 'default';

  -- Demo Index answers, once: 48 completed surveys a year for three years.
  -- Followers' items only (never the Exploration Index's), each tier on its
  -- own level, Response and Formation rising year on year.
  if not exists (select 1 from sessions s where s.campaign_id = v_camp) then
    for y in v_y - 2 .. v_y loop
      for i in 1 .. 48 loop
        v_at := make_timestamptz(y, 2 + (i % 9), 1 + (i * 7) % 27, 18, 0, 0);
        continue when v_at > now();
        v_band := case when coalesce(array_length(v_bands, 1), 0) = 0 then null
                       else v_bands[1 + (i % array_length(v_bands, 1))] end;
        insert into sessions (campaign_id, age_band, country, locale, completed, created_at)
        values (v_camp, v_band, 'United States', 'en', true, v_at)
        returning id into v_sid;
        insert into responses (session_id, item_id, item_key, raw_value, normalized, tier, question_domain, branch, created_at)
        select v_sid, it.id, it.key, to_jsonb(1 + round(sc / 25)::int), sc, it.tier, it.question_domain, it.branch, v_at + interval '5 minutes'
          from (select it.*,
                       greatest(0, least(100,
                         (case it.tier when 'exposure' then 80 when 'response' then 60
                                       when 'formation' then 46 else 33 end)
                         + (y - (v_y - 2)) * (case it.tier when 'response' then 6 when 'formation' then 7
                                                           when 'multiplication' then 2 else 1 end)
                         + (_suite_rnd(v_sid::text || it.key) * 30 - 15)))::numeric as sc
                  from items it
                 where it.instrument_version_id = v_iv and it.scored
                   and it.tier in ('exposure', 'response', 'formation', 'multiplication')
                   and it.branch is distinct from 'unengaged') it;
        v_sess := v_sess + 1;
      end loop;
    end loop;
  end if;

  v_seed := suite_demo_seed('suite-demo');
  return jsonb_build_object('slug', 'suite-demo', 'name', (select name from organisations where id = v_org),
                            'index_surveys_added', v_sess, 'counts', v_seed->'counts', 'years', v_seed->'years');
end $$;
revoke all on function public._suite_reference_build() from public, anon, authenticated;

create or replace function public.suite_reference_demo()
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform _suite_admin();
  return _suite_reference_build();
end $$;
grant execute on function public.suite_reference_demo() to authenticated;

-- suite_demo_seed() checks for a signed-in administrator, and nobody is signed
-- in while a migration runs. So, for this one statement only (set_config(...,
-- true) ends with the transaction), the build runs as the first platform
-- administrator — the same person who could press the button. Only where demo
-- data already exists (see the header); otherwise nothing happens here.
do $$
declare v_admin uuid := (select id from app_users where role = 'admin' order by created_at limit 1);
begin
  if v_admin is not null and exists (select 1 from organisations where is_demo and slug <> 'suite-demo') then
    perform set_config('request.jwt.claim.sub', v_admin::text, true);
    perform _suite_reference_build();
    perform set_config('request.jwt.claim.sub', '', true);
  end if;
end $$;

