-- Migration 0068: the Ministry Suite door is admin-only until an org's flag is
-- on; a closed door looks like no door; counts are validated; nothing about a
-- person can be stored; the Index side keeps its floor.
do $$
declare
  v_admin  uuid := test.make_user('admin@test.org', 'admin');
  v_member uuid := test.make_user('pastor@riverside.org', 'org');
  v_other  uuid := test.make_user('someone@else.org', 'org');
  v_org    uuid := test.make_org('riverside');
  v_series uuid;
  v_res    jsonb;
begin
  insert into org_members (org_id, user_id, role, status) values (v_org, v_member, 'org_admin', 'active');

  -- No table is readable or writable directly.
  perform test.ok(not has_table_privilege('authenticated', 'public.activity_counts', 'select'), 'counts not selectable');
  perform test.ok(not has_table_privilege('anon', 'public.activity_series', 'insert'), 'series not insertable');

  -- No column anywhere in the Suite can hold a person.
  perform test.ok(not exists (
    select 1 from information_schema.columns
     where table_schema = 'public' and table_name like 'activity\_%'
       and column_name ~ '(email|phone|first_name|last_name|full_name|birth|person|member_name)'),
    'no person columns');

  -- Anonymous and ordinary users: the door does not exist.
  perform test.login(null);
  perform test.ok((suite_access('riverside')->>'allowed')::boolean = false, 'anon: not allowed');
  perform test.raises($q$select suite_overview('riverside')$q$, '%not found%');

  perform test.login(v_other);
  perform test.ok((suite_access('riverside')->>'allowed')::boolean = false, 'outsider: not allowed');
  perform test.raises($q$select suite_setup('riverside')$q$, '%not found%');
  perform test.raises($q$select suite_admin_orgs()$q$, '%not found%');

  -- Even the org's own admin is out while the flag is off.
  perform test.login(v_member);
  perform test.ok((suite_access('riverside')->>'allowed')::boolean = false, 'member: closed while flag off');
  perform test.raises($q$select suite_overview('riverside')$q$, '%not found%');
  -- A closed door and a missing org raise the same thing.
  perform test.raises($q$select suite_overview('no-such-org')$q$, '%not found%');
  perform test.raises($q$select suite_set_enabled('riverside', true)$q$, '%not found%');

  -- A platform administrator gets in, as a preview.
  perform test.login(v_admin);
  v_res := suite_access('riverside');
  perform test.ok((v_res->>'allowed')::boolean and (v_res->>'admin_preview')::boolean, 'admin: preview');
  perform test.ok(jsonb_array_length(suite_admin_orgs()) >= 1, 'admin sees the entrance list');

  v_series := suite_add_series('riverside', 'Youth night', 'gathering', 'weekly');
  perform test.raises(format($q$select suite_add_series('riverside', 'X', 'party')$q$), '%check%');

  -- Recording: validation.
  perform test.raises(format($q$select suite_record('riverside', %L, current_date, '[{"measure":"nope","value":3}]'::jsonb)$q$, v_series), '%unknown measure%');
  perform test.raises(format($q$select suite_record('riverside', %L, current_date, '[{"measure":"headcount","value":-1}]'::jsonb)$q$, v_series), '%check%');
  perform test.raises(format($q$select suite_record('riverside', %L, current_date, '[{"measure":"headcount","value":"lots"}]'::jsonb)$q$, v_series), '%whole numbers%');
  perform test.raises(format($q$select suite_record('riverside', %L, current_date + 30, '[]'::jsonb)$q$, v_series), '%has happened%');

  -- Recording: by age band, replaced on re-entry.
  v_res := suite_record('riverside', v_series, current_date,
    '[{"measure":"headcount","age_band":"13_17","value":64},{"measure":"headcount","age_band":"18_22","value":31},
      {"measure":"first_time_guests","age_band":"13_17","value":6},{"measure":"commitments","value":2}]'::jsonb,
    'New worship team');
  perform test.ok((v_res->>'counts')::int = 4, 'four counts stored');
  -- An age band on a measure that is not split by age is folded to the total.
  perform test.ok((select count(*) from activity_counts c join activity_measures m on m.id = c.measure_id
                    where m.key = 'first_time_guests' and c.age_band = '') = 1, 'band dropped on unsplit measure');
  perform suite_record('riverside', v_series, current_date, '[{"measure":"headcount","age_band":"13_17","value":70}]'::jsonb, null);
  perform test.ok((select count(*) from activity_counts) = 1, 'occurrence replaced, not appended');
  perform test.ok((suite_occurrence('riverside', v_series, current_date)->'counts'->0->>'value')::int = 70, 'occurrence readable');

  -- Overview: totals, and the Index side suppressed below its floor.
  v_res := suite_overview('riverside');
  perform test.ok((v_res->'this'->'totals'->>'headcount')::int = 70, 'headcount total');
  perform test.ok((v_res->'this'->>'avg_weekly_headcount')::int = 70, 'avg weekly headcount');
  perform test.ok((v_res->'index'->'this'->>'suppressed')::boolean, 'index suppressed below min_group_n');
  perform test.ok(v_res->'index'->'this'->'items' is null, 'no per-item data in the Suite');

  -- Custom measures and milestones, reflections.
  perform suite_add_measure('riverside', 'Bible plan sign-ups', 'responses', 'formation', false);
  perform test.raises($q$select suite_add_measure('riverside', 'Bible plan sign-ups', 'responses')$q$, '%already exists%');
  perform suite_add_milestone('riverside', current_date, 'Moved youth night to Fridays');
  perform suite_save_reflection('riverside', extract(year from current_date)::int, 'exposure_up_response_flat', 'No follow-up step.');
  v_res := suite_overview('riverside');
  perform test.ok(jsonb_array_length(v_res->'milestones') = 1, 'milestone listed');
  perform test.ok(v_res->'reflections' ? 'exposure_up_response_flat', 'reflection saved');

  -- Opening the door to the org's team is a flag.
  perform suite_set_enabled('riverside', true);
  perform test.login(v_member);
  v_res := suite_access('riverside');
  perform test.ok((v_res->>'allowed')::boolean and not (v_res->>'admin_preview')::boolean, 'member in once flag on');
  perform test.login(v_other);
  perform test.ok((suite_access('riverside')->>'allowed')::boolean = false, 'outsider still out');
end $$;
