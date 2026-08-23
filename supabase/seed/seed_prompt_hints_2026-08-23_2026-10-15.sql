-- SpotA, the solo fallback on the 7 SOCIAL dares, 2026-08-23 to 2026-10-15.
--
-- REQUIRES migration 20260823161500_prompt_hints.sql. This file writes hint,
-- hint_fr and hint_es, which do not exist on prompts until it has run.
--
-- ALSO REQUIRES the client to read the columns. Until today.dart renders them,
-- these rows are written and never seen, exactly like text_fr and text_es are
-- today. Pasting this early is harmless, it just does nothing yet.
--
-- Why these exist at all is in the migration header. The short version: a
-- SOCIAL dare with nobody around is unplayable, and the failure is invisible
-- because the screen still looks right. The dare keeps asking, the fallback
-- gives whoever is alone a way in.
--
-- UPDATE, NOT UPSERT, ON PURPOSE. The dares themselves are seeded by
-- seed_prompts_2026-08-23_2026-10-15.sql and these rows must already exist.
-- An update that matches nothing is a silent no-op, so check the count at the
-- bottom rather than trusting it ran.
--
-- The fallback is one short sentence, shorter than the dare it sits under, and
-- it opens on the question rather than on an instruction: the player reads it
-- only if the dare just failed them.
--
-- THE SPANISH IS A DRAFT, never read by a native speaker. Same blocker as the
-- dares, HANDOFF.md.
--
-- Strings are dollar-quoted so apostrophes and accents need no escaping.
-- Idempotent, re-running is safe. Paste in the Supabase SQL editor.

update prompts set
  hint    = $$Alone? Pull the worst one you've got.$$,
  hint_fr = $$Personne ? Fais la pire que tu as.$$,
  hint_es = $$¿Solo? Haz la peor que tengas.$$
where date = '2026-08-29';

update prompts set
  hint    = $$Alone? Show yours.$$,
  hint_fr = $$Personne ? Montre le tien.$$,
  hint_es = $$¿Solo? Enseña el tuyo.$$
where date = '2026-09-05';

update prompts set
  hint    = $$Alone? Let the crew guess.$$,
  hint_fr = $$Personne ? Laisse ton crew deviner.$$,
  hint_es = $$¿Solo? Que adivine tu crew.$$
where date = '2026-09-12';

update prompts set
  hint    = $$Alone? Your own bag counts.$$,
  hint_fr = $$Personne ? Ton sac compte aussi.$$,
  hint_es = $$¿Solo? Tu propio bolso vale.$$
where date = '2026-09-19';

update prompts set
  hint    = $$Alone? Shoot the first thing you touch.$$,
  hint_fr = $$Personne ? Photographie le premier truc que tu touches.$$,
  hint_es = $$¿Solo? Fotografía lo primero que toques.$$
where date = '2026-09-26';

update prompts set
  hint    = $$Alone? Teach the crew something.$$,
  hint_fr = $$Personne ? Apprends un truc à ton crew.$$,
  hint_es = $$¿Solo? Enséñale algo a tu crew.$$
where date = '2026-10-03';

update prompts set
  hint    = $$Alone? Your camera roll works.$$,
  hint_fr = $$Personne ? Ta galerie fait l'affaire.$$,
  hint_es = $$¿Solo? Tu galería vale.$$
where date = '2026-10-10';

-- Expected: 7 rows, one per Saturday, none null.
-- select date, hint from prompts where hint is not null order by date;
