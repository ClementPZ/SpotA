-- SpotA, the solo fallback on the 2 SOCIAL dares, 2026-10-12 to 2026-12-11.
--
-- REQUIRES the prompt_hints migration (20260823161500) and the dares of
-- seed_prompts_2026-10-12_2026-12-11.sql already pasted. UPDATE, NOT UPSERT:
-- an update that matches nothing is a silent no-op, so check the count at the
-- bottom rather than trusting it ran.
--
-- The two fallbacks are the ones already written for the same two dares in
-- seed_prompt_hints_2026-08-23_2026-10-15.sql (26 Sep and 3 Oct), carried
-- over because the dares are the same. The Saturday rule is gone, so these
-- sit on a Sunday and a Monday.
--
-- THE SPANISH IS A DRAFT, never read by a native speaker.
--
-- Strings are dollar-quoted. Idempotent, re-running is safe. Paste in the
-- Supabase SQL editor.

update prompts set
  hint    = $$Alone? Shoot the first thing you touch.$$,
  hint_fr = $$Personne ? Photographie le premier truc que tu touches.$$,
  hint_es = $$¿Solo? Fotografía lo primero que toques.$$
where date = '2026-10-18';

update prompts set
  hint    = $$Alone? Teach the crew something.$$,
  hint_fr = $$Personne ? Apprends un truc à ton crew.$$,
  hint_es = $$¿Solo? Enséñale algo a tu crew.$$
where date = '2026-10-19';

-- Expected: 2 rows, none null.
-- select date, hint from prompts where date between '2026-10-12' and '2026-12-11' and hint is not null order by date;
