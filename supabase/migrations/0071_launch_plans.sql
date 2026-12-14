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
