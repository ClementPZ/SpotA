-- SpotA, daily prompts. The previous seeds stopped at 2026-08-03 and left the
-- app with nothing to show from 2026-08-04 onward.
-- One row per date, written by hand (SPEC section 8, no generator in v0).
-- Paste in the Supabase SQL editor. Idempotent, re-running it is safe.
-- These are drafts, rewrite any line you do not like. Prompt design is the
-- product, and today's date is the only indispensable row.
-- Rule for the closed test: a prompt must be findable by anyone, anywhere,
-- in any weather. Nothing that needs a shop, a queue, an animal, graffiti,
-- rain or a school run. A player stuck at home must still be able to play.
--
-- Rotation, so the closed test can compare four kinds of dare:
--   weekdays  alternate FIND (spot a thing) and DO (make it happen)
--   Saturday  SOCIAL, and consent is the dare itself, never "shoot someone"
--   Sunday    CREATION, the longer one
-- SOCIAL prompts always start with "ask" or "get someone to". That is
-- deliberate: the privacy policy promises no photographing anyone who does
-- not want it, so the asking has to be the game rather than a footnote.
insert into prompts (date, text) values
  ('2026-08-15', 'ask someone to pull their best face with you'),
  ('2026-08-16', 'draw what is in front of you, badly is fine'),
  ('2026-08-17', 'something perfectly symmetrical'),
  ('2026-08-18', 'stack five things and do not let them fall'),
  ('2026-08-19', 'the bluest thing you can find'),
  ('2026-08-20', 'make a face out of what is on your table'),
  ('2026-08-21', 'your best reflection today'),
  ('2026-08-22', 'get someone to teach you something in one minute'),
  ('2026-08-23', 'draw the view from your window'),
  ('2026-08-24', 'balance something where it should not stay'),
  ('2026-08-25', 'the smallest thing you can photograph'),
  ('2026-08-26', 'sort something by colour'),
  ('2026-08-27', 'something that makes a sound'),
  ('2026-08-28', 'build the tallest thing you can in one minute'),
  ('2026-08-29', 'ask someone to pick the object you have to shoot'),
  ('2026-08-30', 'draw someone in your crew from memory'),
  ('2026-08-31', 'something that has been used a lot'),
  ('2026-09-01', 'hide something, then photograph its hiding place'),
  ('2026-09-02', 'the best shadow you can find'),
  ('2026-09-03', 'make a shadow puppet on a wall'),
  ('2026-09-04', 'something perfectly stacked'),
  ('2026-09-05', 'ask someone to show you their favourite thing nearby'),
  ('2026-09-06', 'make a small thing out of paper'),
  ('2026-09-07', 'rearrange one shelf so it looks better'),
  ('2026-09-08', 'two things that match by accident'),
  ('2026-09-09', 'fold a piece of paper into something useful'),
  ('2026-09-10', 'the oldest sign in the street'),
  ('2026-09-11', 'wrap something so nobody can tell what it is'),
  ('2026-09-12', 'get someone to copy your pose'),
  ('2026-09-13', 'draw today as one object'),
  ('2026-09-14', 'something you have walked past a hundred times'),
  ('2026-09-15', 'make something float')
on conflict (date) do update set text = excluded.text;
