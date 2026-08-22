-- SpotA, prompts du jour (le seed initial s'arretait au 2026-07-20)
-- Une ligne par jour, remplie a la main (convention SPEC). Idempotent.
-- Adapte les textes a ta demo si tu veux, la date d'aujourd'hui est la seule
-- indispensable.
-- Editorial rules for any new dare: DARES.md.
insert into prompts (date, text) values
  ('2026-07-28', 'your best reflection'),
  ('2026-07-29', 'something that should not be there'),
  ('2026-07-30', 'a perfect circle'),
  ('2026-07-31', 'the reddest thing around'),
  ('2026-08-01', 'a face hiding in an object'),
  ('2026-08-02', 'your shadow doing something'),
  ('2026-08-03', 'the tiniest door in town')
on conflict (date) do update set text = excluded.text;
