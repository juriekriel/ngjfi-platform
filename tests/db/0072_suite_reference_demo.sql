-- 0072: one reference Suite — a demo organization only, administrators only,
-- with its own demo Index results beside three years of counts.
do $$
declare
  v_admin uuid := test.make_user('admin@suite.test', 'admin');
  v_staff uuid := test.make_user('pastor@real.test', 'org');
  v_y     int  := extract(year from current_date)::int;
  v jsonb; v_years jsonb; v_org uuid;
begin
  update instrument_versions set status = 'archived' where status = 'active';
  perform test.make_instrument();
  update instrument_versions set status = 'active' where version = 'vtest';

  perform test.login(v_staff);
  perform test.raises($q$select suite_reference_demo()$q$, '%not found%');

  perform test.login(v_admin);
  v := suite_reference_demo();
  select id into v_org from organisations where slug = 'suite-demo';
  perform test.ok(v->>'slug' = 'suite-demo' and (select is_demo from organisations where id = v_org), 'one demo organization: ' || v::text);
  perform test.ok((v->>'index_surveys_added')::int > 48, 'demo Index answers added');
  perform test.ok((select count(*) from activity_series where org_id = v_org) = 5, 'Suite built');
  perform test.ok((select count(*) from activity_series s join organisations o on o.id = s.org_id where o.slug <> 'suite-demo') = 0,
                  'no other organization touched');

  v_years := suite_years('suite-demo', v_y - 2, v_y)->'years';
  perform test.ok(not (v_years->0->'index'->>'suppressed')::boolean and not (v_years->1->'index'->>'suppressed')::boolean,
                  'the Index side clears the minimum group each year');
  perform test.ok((v_years->1->'index'->'tiers'->>'formation')::numeric > (v_years->0->'index'->'tiers'->>'formation')::numeric,
                  'Formation rises year on year');

  -- Building again refreshes the counts and never doubles the answers.
  v := suite_reference_demo();
  perform test.ok((v->>'index_surveys_added')::int = 0, 'answers not doubled');
  perform test.ok((select count(*) from activity_series where org_id = v_org) = 5, 'counts rebuilt, not doubled');
end $$;
