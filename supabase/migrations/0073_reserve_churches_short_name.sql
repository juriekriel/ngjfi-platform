-- ============================================================================
-- The Jesus Following Index — reserve the /churches short name (migration 0073)
-- ============================================================================
-- /churches now serves the church page (src/app/churches/page.tsx, Dec 2026).
-- Reserve the name so no organisation can claim it as its survey short name
-- and collide with it. No data is touched.
insert into public.reserved_short_names (name, reason) values
  ('churches', 'site: /churches (church page, 0073)')
on conflict (name) do nothing;
