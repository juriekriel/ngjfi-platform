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
