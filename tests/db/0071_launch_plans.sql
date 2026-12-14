-- 0071: the launch board — administrators only, counts only, a plan per organization.
do $$
declare
  v_admin uuid := test.make_user('admin@collab.test', 'admin');
  v_oa    uuid := test.make_user('lead@cru.test', 'org');
  v_org   uuid := test.make_org('cru-test', true);
  v_quiet uuid := test.make_org('quiet-test', false);
  b jsonb; o jsonb; q jsonb;
begin
  perform test.unlock();
  insert into org_members (org_id, user_id, role, status) values (v_org, v_oa, 'org_admin', 'active');
  insert into org_invites (org_id, email, role) values (v_quiet, 'pastor@quiet.test', 'org_admin');

  -- Only administrators.
  perform test.ok(test.via_api(v_oa, 'select public.admin_launch_board()') like '%only an administrator%', 'org admins cannot read the board');
  perform test.ok(test.via_api(v_oa, $q$select public.admin_save_launch_plan('cru-test', '{}')$q$) like '%only an administrator%', 'nor save a plan');

  -- Two completions on cru-test (the helper confirms a survey consent for AR).
  perform test.make_session(v_org, interval '2 days');
  perform test.make_session(v_org, interval '1 day');

  perform test.login(v_admin);
  b := admin_launch_board();
  select x into o from jsonb_array_elements(b) x where x->>'short_name' = 'cru-test';
  select x into q from jsonb_array_elements(b) x where x->>'short_name' = 'quiet-test';

  perform test.ok(o->'org_admin'->>'source' = 'member' and o->'org_admin'->>'email' = 'lead@cru.test', 'org admin found: ' || coalesce(o->>'org_admin', 'none'));
  perform test.ok(q->'org_admin'->>'source' = 'invite', 'an invitation counts as invited, not signed in');
  perform test.ok((o->'org_consent'->>'current')::boolean and not (q->'org_consent'->>'attested')::boolean, 'consent affirmation read');
  perform test.ok((o->>'completions')::int = 2 and (q->>'completions')::int = 0, 'completions are counted');
  perform test.ok(o->'surveys'->0->'countries' = '["AR"]'::jsonb, 'confirmed countries listed: ' || (o->'surveys')::text);
  perform test.ok(b::text not like '%age_band%' and b::text not like '%"session%', 'no respondent detail on the board');

  -- Save a plan, read it back.
  o := admin_save_launch_plan('cru-test', jsonb_build_object(
         'target_date', '2027-02-14', 'launch_moment', 'Winter camp', 'planned_countries', jsonb_build_array('US', 'AR', ' '),
         'expected_reach', '300', 'collab_owner', 'Ulrich', 'next_touch', '2027-01-05', 'blockers', 'Waiting on board sign-off'));
  perform test.ok(o->'plan'->>'launch_moment' = 'Winter camp' and o->'plan'->'planned_countries' = '["AR", "US"]'::jsonb,
                  'plan saved: ' || (o->'plan')::text);
  perform test.ok((o->'plan'->>'expected_reach')::int = 300, 'reach saved');
  -- Saving again replaces.
  o := admin_save_launch_plan('cru-test', jsonb_build_object('launch_moment', 'Spring retreat'));
  perform test.ok(o->'plan'->>'launch_moment' = 'Spring retreat' and o->'plan'->>'target_date' is null, 'replaced, not merged');
  perform test.ok(exists (select 1 from campaign_action_log where action = 'save_launch_plan' and org_id = v_org), 'logged');

  -- The template is there.
  perform test.ok(exists (select 1 from comms_templates where key = 'launch_ball_rolling' and stage = 'launch'), 'ball-rolling template seeded');
end $$;
