-- SpotA, seed for the first crew.
--
-- "Clément's crew" with a deterministic invite code, kept in sync with
-- demoCrewInviteCode in lib/config.dart until the code entry screen lands.
--
-- The code is stored UPPERCASE on purpose. join_group() matches on
-- `invite_code = upper(p_code)`, so a lowercase row could never be joined,
-- whatever case the tester types.
--
-- The UPDATE comes first, and it is the whole reason this is two statements.
-- The crew already exists in the live base under its old code C7B9C6, and the
-- INSERT below conflicts on invite_code rather than on the crew, so on its own
-- it would add a SECOND "Clément's crew" instead of recoding the one that
-- holds every spot posted so far. On a fresh base the update matches nothing
-- and the insert does the work.

update groups set invite_code = 'SPOTACLEMENT2026A' where invite_code = 'C7B9C6';

insert into groups (name, invite_code)
values ('Clément''s crew', 'SPOTACLEMENT2026A')
on conflict (invite_code) do update set name = excluded.name;
