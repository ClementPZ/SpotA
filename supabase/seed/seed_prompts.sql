-- Seed des prompts (un par jour, rempli a la main, cf. SPEC section prompts).
-- A coller dans le SQL Editor Supabase. Rejouable: upsert par date.
-- Le prompt du 13 juillet reprend la maquette Figma (a happy dog...).
-- Editorial rules for any new dare: DARES.md.

insert into prompts (date, text) values
  ('2026-07-13', 'a happy dog doing his thing'),
  ('2026-07-14', 'something bright yellow'),
  ('2026-07-15', 'the coolest sneakers around'),
  ('2026-07-16', 'a cloud that looks like something'),
  ('2026-07-17', 'someone reading a real book'),
  ('2026-07-18', 'the weirdest door in town'),
  ('2026-07-19', 'a green car'),
  ('2026-07-20', 'your best reflection')
on conflict (date) do update set text = excluded.text;
