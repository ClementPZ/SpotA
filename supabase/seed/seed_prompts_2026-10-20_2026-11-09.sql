-- SpotA, the week of 20 Oct 2026 and the four dares it displaced.
-- 17 rows, English plus French and Spanish.
--
-- WHY THIS FILE EXISTS. Clement's pass of 19 Oct 2026 found that 38 of the 61
-- rows of seed_prompts_2026-10-12_2026-12-11.sql repeat dares already played
-- between 23 Aug and 11 Oct, word for word or nearly. He wrote 13 new dares,
-- one a day from Tuesday 20 Oct to Sunday 1 Nov, which replace those dates.
--
-- THE FOUR DISPLACED DARES. 23, 26, 28 and 31 Oct held dares that were NOT
-- repeats. They move onto 2, 4, 6 and 9 Nov, which held exact repeats (a face,
-- two things that go well together, something you like to touch, a hat).
-- The other repeats of November and December are still in the base and wait
-- for the next writing pass.
--
-- 20 Oct to 1 Nov have not been played, 19 Oct is today and is left alone, so
-- the upsert moves no dare under a spot somebody already answered.
--
-- Wording: French is Clement's, lightly fixed (21 Oct opens on its verb,
-- "fermé" on 28 Oct). English is Clement's, corrected. Spanish is a first pass
-- by Claude, never read by a native speaker (HANDOFF.md).
--
-- 23 Oct (a song), 25 Oct (the weekend) and 1 Nov (yesterday) need the camera
-- roll on the spot step, which ships in the build after build 21.
--
-- Paste AFTER the 12 Oct file, never before it. Idempotent on date.

insert into prompts (date, text, text_fr, text_es) values
  ('2026-10-20', $$Spot your index finger hidden somewhere$$, $$Spot ton index caché quelque part$$, $$Spotea tu índice escondido en algún sitio$$),
  ('2026-10-21', $$Spot the thing you use most in a day$$, $$Spot l'objet que tu utilises le plus dans ta journée$$, $$Spotea el objeto que más usas en el día$$),
  ('2026-10-22', $$Spot today's weather in one picture$$, $$Spot la météo du jour en une photo$$, $$Spotea el tiempo de hoy en una foto$$),
  ('2026-10-23', $$Spot the song you've had on repeat this week$$, $$Spot le morceau que tu écoutes en boucle cette semaine$$, $$Spotea la canción que llevas toda la semana escuchando en bucle$$),
  ('2026-10-24', $$Spot at least 3 of the clothes you're wearing today$$, $$Spot au moins 3 des vêtements que tu portes aujourd'hui$$, $$Spotea al menos 3 prendas que llevas hoy$$),
  ('2026-10-25', $$Share a photo that sums up your weekend$$, $$Partage une photo qui résume ton weekend$$, $$Comparte una foto que resuma tu finde$$),
  ('2026-10-26', $$Spot what you're reading right now$$, $$Spot ce que tu lis en ce moment$$, $$Spotea lo que estás leyendo ahora mismo$$),
  ('2026-10-27', $$Spot the socks you're wearing today$$, $$Spot les chaussettes que tu portes aujourd'hui$$, $$Spotea los calcetines que llevas hoy$$),
  ('2026-10-28', $$Spot something closed$$, $$Spot quelque chose de fermé$$, $$Spotea algo cerrado$$),
  ('2026-10-29', $$Spot something that makes no sense$$, $$Spot un truc qui n'a pas de sens$$, $$Spotea algo que no tenga sentido$$),
  ('2026-10-30', $$Spot your main work tool$$, $$Spot ton outil de travail$$, $$Spotea tu herramienta de trabajo$$),
  ('2026-10-31', $$Spot something that represents today$$, $$Spot un objet qui représente cette journée$$, $$Spotea algo que represente el día de hoy$$),
  ('2026-11-01', $$Share a photo that sums up yesterday$$, $$Partage une photo qui résume la journée d'hier$$, $$Comparte una foto que resuma el día de ayer$$),
  ('2026-11-02', $$Show the weirdest thing you have on you$$, $$Montre le truc le plus bizarre que tu as sur toi$$, $$Enseña lo más raro que llevas encima$$),
  ('2026-11-04', $$Fill the whole photo with a single block of colour$$, $$Remplis toute la photo d'un seul bloc de couleur$$, $$Llena toda la foto con un solo bloque de color$$),
  ('2026-11-06', $$Put your hand under something$$, $$Mets ta main sous quelque chose$$, $$Pon la mano debajo de algo$$),
  ('2026-11-09', $$Hide something in your hand$$, $$Cache quelque chose dans ta main$$, $$Esconde algo en la mano$$)
on conflict (date) do update set
  text    = excluded.text,
  text_fr = excluded.text_fr,
  text_es = excluded.text_es;

-- Expected: 17 rows touched.
-- select date, text_fr from prompts where date between '2026-10-20' and '2026-11-09' order by date;
