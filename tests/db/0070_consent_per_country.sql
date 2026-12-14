-- 0070: the organization affirms once; each survey is then confirmed country by
-- country, and a country can be added or withdrawn without touching the others.
do $$
declare
  v_oa    uuid := test.make_user('lead@wol.test', 'org');
  v_org   uuid := test.make_org('per-country', true);
  v_camp  uuid;
  v_us    uuid;
  v_us_at timestamptz;
  v_cur   text := (select value #>> '{}' from platform_settings where key = 'survey_consent_statement_version');
  v_why   text := (select value #>> '{}' from platform_settings where key = 'why_consent_version');
  r jsonb;
begin
  perform test.ok((select value #>> '{}' from platform_settings where key = 'consent_statement_version') = '2026-12-v2',
                  'organization affirmation is version 2026-12-v2');
  perform test.unlock();
  update instrument_versions set status = 'archived' where status = 'active';
  perform test.make_instrument();
  update instrument_versions set status = 'active' where version = 'vtest';
  v_camp := test.campaign(v_org);
  insert into org_members (org_id, user_id, role, status) values (v_org, v_oa, 'org_admin', 'active');
  perform test.login(v_oa);

  -- The United States first, adults only.
  r := confirm_survey_consent('per-country', null, '{US}', '{18_22,23_30}', 'not_applicable_adults_only', null, null, v_cur, v_why);
  perform test.ok(r->>'state' = 'current' and jsonb_array_length(r->'countries') = 1, 'one country: ' || r::text);
  select id, confirmed_at into v_us, v_us_at from survey_consents where org_id = v_org and country_code = 'US' and revoked_at is null;
  perform test.raises(format($q$insert into sessions (campaign_id, locale, age_band) values (%L, 'en', '13_17')$q$, v_camp), '%not open to this age group%');

  -- Later: Argentina, separately, with 13–17s and parental consent.
  r := confirm_survey_consent('per-country', null, '{AR}', '{13_17,18_22}', 'written_form', null, null, v_cur, v_why);
  perform test.ok(jsonb_array_length(r->'countries') = 2, 'two countries now');
  perform test.ok(r->'country_codes' @> '["US", "AR"]'::jsonb and jsonb_array_length(r->'country_codes') = 2, 'both listed: ' || (r->'country_codes')::text);
  perform test.ok(exists (select 1 from survey_consents where id = v_us and revoked_at is null and confirmed_at = v_us_at),
                  'the United States confirmation was left alone');
  perform test.ok(r->'age_bands' = '["13_17", "18_22", "23_30"]'::jsonb and (r->>'includes_minors')::boolean,
                  'the survey accepts every group its countries invite');
  insert into sessions (campaign_id, locale, age_band) values (v_camp, 'en', '13_17');

  -- Re-confirming Argentina replaces only Argentina.
  r := confirm_survey_consent('per-country', null, '{AR}', '{18_22}', 'not_applicable_adults_only', null, null, v_cur, v_why);
  perform test.ok((select count(*) from survey_consents where org_id = v_org and revoked_at is null) = 2, 'still one row per country');
  perform test.ok(exists (select 1 from survey_consents where id = v_us and revoked_at is null), 'US untouched by an Argentina update');

  -- Withdraw one country: the others keep collecting.
  r := revoke_survey_country_consent('per-country', null, 'US', 'program ended');
  perform test.ok(r->>'state' = 'current' and r->'country_codes' = '["AR"]'::jsonb, 'Argentina still open: ' || r::text);
  insert into sessions (campaign_id, locale, age_band) values (v_camp, 'en', '18_22');
  perform test.raises(format($q$insert into sessions (campaign_id, locale, age_band) values (%L, 'en', '23_30')$q$, v_camp), '%not open to this age group%');
  perform test.raises($q$select revoke_survey_country_consent('per-country', null, 'US', 'again')$q$, '%not confirmed for this survey%');

  -- Withdraw the last one: closed.
  r := revoke_survey_country_consent('per-country', null, 'AR', 'done');
  perform test.ok(r->>'state' = 'revoked', 'no countries left: closed');
  perform test.raises(format($q$insert into sessions (campaign_id, locale) values (%L, 'en')$q$, v_camp), '%not been confirmed%');

  -- A current row must name one country.
  perform test.raises(format($q$insert into survey_consents (org_id, survey_statement_version, why_consent_version, country_codes, age_bands, includes_minors, parental_consent_method)
                                 values (%L, 'x', 'x', '{US,AR}', '{18_22}', false, 'not_applicable_adults_only')$q$, v_org),
                      '%survey_consents_current_has_country%');

  -- An organization that affirmed the older statement must re-affirm before adding a country.
  update organisations set consent_statement_version = '2026-10-v1' where id = v_org;
  perform test.raises(format($q$select confirm_survey_consent('per-country', null, '{BR}', '{18_22}', 'not_applicable_adults_only', null, null, %L, %L)$q$, v_cur, v_why),
                      '%confirm consent for your organisation first%');
end $$;
