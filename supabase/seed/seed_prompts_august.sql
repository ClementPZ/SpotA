-- SpotA, daily prompts. The previous seeds stopped at 2026-08-03 and left the
-- app with nothing to show from 2026-08-04 onward.
-- One row per date, written by hand (SPEC section 8, no generator in v0).
-- Paste in the Supabase SQL editor. Idempotent, re-running it is safe.
-- These are drafts, rewrite any line you do not like. Prompt design is the
-- product, and today's date is the only indispensable row.
insert into prompts (date, text) values
  ('2026-08-15', 'something older than you'),
  ('2026-08-16', 'the best window in the street'),
  ('2026-08-17', 'a hat doing too much'),
  ('2026-08-18', 'something repaired badly'),
  ('2026-08-19', 'the bluest thing you can find'),
  ('2026-08-20', 'a very serious animal'),
  ('2026-08-21', 'something that smells good'),
  ('2026-08-22', 'the ugliest beautiful thing'),
  ('2026-08-23', 'a plant winning against concrete'),
  ('2026-08-24', 'something with wheels, not a car'),
  ('2026-08-25', 'the smallest thing you can photograph'),
  ('2026-08-26', 'a sign that got it wrong'),
  ('2026-08-27', 'something that makes a sound'),
  ('2026-08-28', 'the best texture around'),
  ('2026-08-29', 'a colour that does not belong'),
  ('2026-08-30', 'something someone left behind'),
  ('2026-08-31', 'the last of the summer light'),
  ('2026-09-01', 'something that says school is back'),
  ('2026-09-02', 'a very confident piece of graffiti'),
  ('2026-09-03', 'the tallest thing you can see'),
  ('2026-09-04', 'something perfectly stacked'),
  ('2026-09-05', 'shoes that have been somewhere'),
  ('2026-09-06', 'something that is holding on'),
  ('2026-09-07', 'a very optimistic price'),
  ('2026-09-08', 'a queue for something'),
  ('2026-09-09', 'something that is exactly one colour'),
  ('2026-09-10', 'the oldest sign in the street'),
  ('2026-09-11', 'something you would not sit on'),
  ('2026-09-12', 'a corner that looks like a film'),
  ('2026-09-13', 'something the rain did'),
  ('2026-09-14', 'the best hiding spot around'),
  ('2026-09-15', 'something you have walked past a hundred times')
on conflict (date) do update set text = excluded.text;
