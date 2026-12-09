-- Migration 0069: snapshot measures roll up as "latest"; suite_years reads
-- several years; the demo builds only for demo orgs, only for admins, and its
-- counts follow the org's own Index from year to year.
do $$
declare
  v_admin uuid := test.make_user('admin@test.org', 'admin');
  v_staff uuid := test.make_user('pastor@real.org', 'org');
  v_demo  uuid := test.make_org('demo-church');
  v_real  uuid := test.make_org('real-church');
  v_y     int  := extract(year from current_date)::int;
  y int; i int; v jsonb; v_years jsonb; c0 int; g0 int; g1 int; g2 int; v_snap int; v_sum int;
begin
  update organisations set is_demo = true where id = v_demo;
  insert into org_members (org_id, user_id, role, status) values (v_real, v_staff, 'org_admin', 'active');

  -- The demo org's own Index: 12 completions a year, each year higher.
  for y in v_y - 2 .. v_y loop
    for i in 1 .. 12 loop
      perform test.make_session(v_demo, now() - make_timestamptz(y, 3, 1 + i, 12, 0, 0), null, null, null,
                                40 + (y - (v_y - 2)) * 15);
    end loop;
  end loop;

  -- Only administrators, only demo orgs.
  perform test.login(v_staff);
  perform test.raises($q$select suite_demo_seed()$q$, '%not found%');
  perform test.raises($q$select suite_demo_clear()$q$, '%not found%');
  perform test.login(v_admin);
  perform test.raises($q$select suite_demo_seed('real-church')$q$, '%not found%');
  perform test.raises($q$select suite_demo_clear('real-church')$q$, '%not found%');

  v := suite_demo_seed('demo-church');
  perform test.ok((v->>'orgs')::int = 1, 'one demo org built');
  perform test.ok(not exists (select 1 from activity_series where org_id = v_real), 'real org untouched');

  -- Age bands came from the instrument (no band that ends the survey).
  perform test.ok(exists (select 1 from activity_counts where age_band = '13_17'), 'headcount split by instrument bands');
  perform test.ok(not exists (select 1 from activity_counts where age_band = 'under_13'), 'no band that ends the survey');

  -- Several years, Index beside counts.
  v_years := suite_years('demo-church', v_y - 2, v_y)->'years';
  perform test.ok(jsonb_array_length(v_years) = 3, 'three years');
  perform test.ok(not (v_years->0->'index'->>'suppressed')::boolean, 'first year Index usable');
  perform test.raises(format($q$select suite_years('demo-church', %s, %s)$q$, v_y - 9, v_y), '%six years%');
  -- Like with like: with the current year in view, every year runs to today's date.
  perform test.ok(suite_years('demo-church', v_y - 2, v_y)->>'year_to_date' is not null, 'year to date flagged');
  perform test.ok((v_years->0->'counts'->>'until')::date = _suite_same_day(v_y - 2), 'earlier years cut at the same date');
  perform test.ok(suite_years('demo-church', v_y - 3, v_y - 1)->>'year_to_date' is null, 'finished years are whole years');
  perform test.ok(suite_overview('demo-church')->>'year_to_date' is not null, 'overview compares to the same date');

  -- Counts follow the Index: every tier rose, so at least two of the three
  -- tier-led counts rose with it (the third may be this org's story tier).
  c0 := ((v_years->1->'counts'->'totals'->>'commitments')::int > (v_years->0->'counts'->'totals'->>'commitments')::int)::int
      + ((v_years->1->'counts'->'totals'->>'baptisms')::int > (v_years->0->'counts'->'totals'->>'baptisms')::int)::int
      + ((v_years->1->'counts'->'totals'->>'group_leaders')::int > (v_years->0->'counts'->'totals'->>'group_leaders')::int)::int;
  perform test.ok(c0 >= 2, format('counts follow their Index tiers (%s of 3 rose)', c0));
  -- And one story tier, with its own milestone.
  perform test.ok(exists (select 1 from activity_milestones where org_id = v_demo and tier in ('response', 'formation', 'multiplication')), 'story milestone');
  -- Guests rise every year whatever the Index does (the built-in divergence).
  g0 := (v_years->0->'counts'->'totals'->>'first_time_guests')::int;
  g1 := (v_years->1->'counts'->'totals'->>'first_time_guests')::int;
  perform test.ok(g1 > g0, 'guests rise');

  -- Snapshots are not summed: people in groups = the latest count, not three terms added.
  select sum(c.value) into v_sum
    from activity_counts c join activity_measures m on m.id = c.measure_id
    join activity_occurrences oc on oc.id = c.occurrence_id join activity_series s on s.id = oc.series_id
   where s.org_id = v_demo and m.key = 'people_in_groups' and extract(year from oc.occurred_on) = v_y - 1;
  v_snap := (v_years->1->'counts'->'totals'->>'people_in_groups')::int;
  perform test.ok(v_snap < v_sum and v_snap > 0, format('snapshot rolled up as latest (%s, not %s)', v_snap, v_sum));

  perform test.ok(jsonb_array_length(suite_years('demo-church', v_y - 2, v_y)->'milestones') >= 3, 'milestones each year');
  perform test.ok(exists (select 1 from activity_reflections where org_id = v_demo and year = v_y - 1), 'a reflection on last year');

  -- Building again replaces, never doubles.
  perform suite_demo_seed('demo-church');
  perform test.ok((select count(*) from activity_series where org_id = v_demo) = 5, 'rebuilt, not doubled');

  -- Custom measures can be snapshots too.
  perform suite_add_measure('demo-church', 'Mentors active', 'groups', 'multiplication', false, 'latest');
  perform test.ok((select rollup from activity_measures where org_id = v_demo and label = 'Mentors active') = 'latest', 'custom snapshot');

  perform test.ok(suite_demo_clear('demo-church') = 1, 'cleared');
  perform test.ok(not exists (select 1 from activity_series where org_id = v_demo), 'nothing left');
end $$;
