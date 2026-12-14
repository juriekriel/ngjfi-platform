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
