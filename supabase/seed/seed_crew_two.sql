-- SpotA, seed for crew B, 22 Aug 2026.
--
-- Crew A ("Crew A", code SPOTAHAPPYCLEMENT, seed_crew.sql) keeps its own row.
-- This adds the second one. Two rows in `groups` are two sealed crews on
-- their own: every RLS policy reads through current_group_id(), so nothing
-- else is needed to keep them watertight.
--
-- Named B rather than after anybody. The pair used to read "Clément's crew"
-- and "Clem's crew", one name at a glance, and the switcher now lists both
-- side by side while the invite quotes the crew by name.
--
-- The code is stored UPPERCASE on purpose. join_group() matches on
-- `invite_code = upper(p_code)`, so a lowercase row could never be joined,
-- whatever the tester types. The tester may type any case they like.
--
-- DO NOT PASTE THIS BEFORE 20260821115921_storage_crew_scope.sql IS APPLIED.
-- Until that migration is live, spots_storage_select is `bucket_id = 'spots'`
-- with no path condition, so a member of crew B could sign a URL for every
-- one of crew A's photos. The guard below refuses to run rather than trusting
-- whoever pastes this to remember the order.

do $$
begin
  if not exists (
    select 1 from supabase_migrations.schema_migrations
    where version = '20260821115921'
  ) then
    raise exception
      'storage_crew_scope is not applied, run supabase db push before seeding crew B';
  end if;
end $$;

insert into groups (name, invite_code)
values ('Crew B', 'SPOTACLEMENTFELIZ')
on conflict (invite_code) do update set name = excluded.name;
