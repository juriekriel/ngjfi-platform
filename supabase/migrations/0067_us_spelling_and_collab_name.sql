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
