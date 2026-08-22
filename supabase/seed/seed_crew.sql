-- SpotA, seed for crew A.
--
-- Crew A is "Crew A", code SPOTAHAPPYCLEMENT. Crew B is seed_crew_two.sql.
-- The two are named A and B on purpose. They used to read "Clément's crew"
-- and "Clem's crew", which are one name at a glance, and that no longer
-- holds: the switcher lists both side by side and the invite message quotes
-- the crew by name.
--
-- The code is stored UPPERCASE on purpose. join_group() matches on
-- `invite_code = upper(p_code)`, so a lowercase row could never be joined,
-- whatever case the tester types.
--
-- The UPDATE comes first, and it is the whole reason this is two statements.
-- The crew already exists in the live base under an older code, and the
-- INSERT below conflicts on invite_code rather than on the crew, so on its own
-- it would add a SECOND crew A instead of recoding the one that holds every
-- spot posted so far. On a fresh base the update matches nothing and the
-- insert does the work.
--
-- It matches BOTH older codes because which one is live has not been checked:
-- C7B9C6 if this seed was never re-pasted, SPOTACLEMENT2026A if it was. Should
-- both rows somehow exist, groups_invite_code_key raises here rather than
-- letting the base carry two crews A.
--
-- Re-pasting also RENAMES the live row: the conflict clause sets the name, so
-- a crew still reading "Clément's crew" becomes "Crew A" and keeps every spot
-- and every player it already holds.

update groups set invite_code = 'SPOTAHAPPYCLEMENT'
 where invite_code in ('C7B9C6', 'SPOTACLEMENT2026A');

insert into groups (name, invite_code)
values ('Crew A', 'SPOTAHAPPYCLEMENT')
on conflict (invite_code) do update set name = excluded.name;
