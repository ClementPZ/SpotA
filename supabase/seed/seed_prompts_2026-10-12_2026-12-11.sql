-- SpotA, daily dares in three languages, 2026-10-12 to 2026-12-11.
-- 61 rows, English plus French and Spanish.
--
-- WHY THIS FILE EXISTS. seed_prompts_2026-08-23_2026-10-15.sql ends on 15 Oct
-- and Today shows an unrecoverable empty state the day after. This is the
-- next set, appended rather than edited: the old file stays as the record of
-- what was played. Editorial rules are in DARES.md.
--
-- IT STARTS ON 2026-10-12 ON PURPOSE. Nothing from that date on has been
-- played, so the upsert cannot move a dare under a spot somebody already
-- answered. The old file's rows for 12 to 15 Oct are overwritten by this one,
-- which is intended: they were never played.
--
-- THE ORDER IS A PLAIN RANDOM SHUFFLE, Clement's call of 11 Oct 2026. No
-- weekday rotation, no category on Saturdays. The trailing comment is the
-- category, editorial only, the client never reads it. Counts: 36
-- FIND, 19 DO, 2 SOCIAL, 4 CREATION.
-- The rotation of DARES.md no longer describes this set.
--
-- WHAT THE SET IS. Clement's pass of 11 Oct 2026 cut the dares that need
-- motion, space or a second person, and added personal FIND dares that aim at
-- an emotion (shame, pride, guilt, nostalgia, joy). Five of those are new.
-- "Spot something you bought and regret" is the one that proved the formula.
-- Superlative hunts came back on purpose, Clement kept them.
--
-- TWO ROWS WERE QUESTIONS WITHOUT A VERB in Clement's list and are rewritten
-- so they read under "Today ...": 2026-10-23 ("Show the weirdest thing you
-- have on you") and 2026-12-11 ("Spot a book within reach"). Wording is a
-- first pass, Clement reads it.
--
-- THE ENGLISH AND THE SPANISH ARE FIRST PASSES by Claude for every row whose
-- French changed on 11 Oct. The Spanish has never been read by a native
-- speaker, HANDOFF.md holds that review. "Spot" is invariable in English and
-- French and "Spotea" in Spanish (DARES.md, Form).
--
-- 2026-10-18 and 2026-10-19 are the two SOCIAL dares and need a solo
-- fallback: seed_prompt_hints_2026-10-12_2026-12-11.sql, paste it after this
-- file.
--
-- Strings are dollar-quoted so apostrophes and accents need no escaping.
-- Idempotent on date, re-running is safe. Paste in the Supabase SQL editor.

insert into prompts (date, text, text_fr, text_es) values
  ('2026-10-12', $$Spot what makes you happy ;)$$, $$Spot ce qui te fait plaisir ;)$$, $$Spotea lo que te hace feliz ;)$$), -- FIND
  ('2026-10-13', $$Spot the funniest thing around you$$, $$Spot la chose la plus marrante autour de toi$$, $$Spotea lo más gracioso que tengas alrededor$$), -- FIND
  ('2026-10-14', $$Put something where it shouldn't be$$, $$Mets quelque chose où il ne devrait pas être$$, $$Pon algo donde no debería estar$$), -- DO
  ('2026-10-15', $$Knock something over on purpose$$, $$Fais tomber un truc exprès$$, $$Tira algo a propósito$$), -- DO
  ('2026-10-16', $$Spot something you've never opened$$, $$Spot un truc que tu n'as jamais ouvert$$, $$Spotea algo que nunca has abierto$$), -- FIND
  ('2026-10-17', $$Stack as many things as you can$$, $$Empile le plus d'objets possible$$, $$Apila todas las cosas que puedas$$), -- DO
  ('2026-10-18', $$Get someone to pick what you photograph$$, $$Fais choisir à quelqu'un ce que tu photographies$$, $$Haz que alguien elija lo que fotografías$$), -- SOCIAL
  ('2026-10-19', $$Ask someone to teach you something in 60 seconds$$, $$Demande à quelqu'un de t'apprendre un truc en 60 secondes$$, $$Pide a alguien que te enseñe algo en 60 segundos$$), -- SOCIAL
  ('2026-10-20', $$Show your day with 3 objects$$, $$Raconte ta journée avec 3 objets$$, $$Cuenta tu día con 3 objetos$$), -- CREATION
  ('2026-10-21', $$Spot what's under your bed$$, $$Spot ce qu'il y a sous ton lit$$, $$Spotea lo que hay debajo de tu cama$$), -- FIND
  ('2026-10-22', $$Carry as much as you can in one trip$$, $$Porte le plus possible en un seul voyage$$, $$Carga todo lo que puedas de una vez$$), -- DO
  ('2026-10-23', $$Show the weirdest thing you have on you$$, $$Montre le truc le plus bizarre que tu as sur toi$$, $$Enseña lo más raro que llevas encima$$), -- FIND
  ('2026-10-24', $$Spot the thing that sums up your day$$, $$Spot le truc qui résume ta journée$$, $$Spotea lo que resume tu día$$), -- FIND
  ('2026-10-25', $$Spot something older than you$$, $$Spot quelque chose de plus vieux que toi$$, $$Spotea algo más viejo que tú$$), -- FIND
  ('2026-10-26', $$Fill the whole photo with a single block of colour$$, $$Remplis toute la photo d'un seul bloc de couleur$$, $$Llena toda la foto con un solo bloque de color$$), -- DO
  ('2026-10-27', $$Spot the most worn-out thing around you$$, $$Spot la chose la plus usée autour de toi$$, $$Spotea lo más desgastado que tengas alrededor$$), -- FIND
  ('2026-10-28', $$Put your hand under something$$, $$Mets ta main sous quelque chose$$, $$Pon la mano debajo de algo$$), -- DO
  ('2026-10-29', $$Make something tiny look huge$$, $$Fais passer un truc minuscule pour un géant$$, $$Haz que algo diminuto parezca enorme$$), -- DO
  ('2026-10-30', $$Spot two things that don't go together$$, $$Spot deux trucs qui ne vont pas ensemble$$, $$Spotea dos cosas que no pegan juntas$$), -- FIND
  ('2026-10-31', $$Hide something in your hand$$, $$Cache quelque chose dans ta main$$, $$Esconde algo en la mano$$), -- DO
  ('2026-11-01', $$Spot something that's broken and you still use$$, $$Spot un truc cassé que tu utilises encore$$, $$Spotea algo roto que sigues usando$$), -- FIND
  ('2026-11-02', $$Spot something that looks like a face$$, $$Spot un truc qui ressemble à un visage$$, $$Spotea algo que parece una cara$$), -- FIND
  ('2026-11-03', $$Spot something you're proud of that nobody notices$$, $$Spot un truc dont tu es fier et que personne ne remarque$$, $$Spotea algo que te enorgullece y que nadie nota$$), -- FIND
  ('2026-11-04', $$Spot two things that go weirdly well together$$, $$Spot deux trucs qui vont trop bien ensemble$$, $$Spotea dos cosas que pegan demasiado bien$$), -- FIND
  ('2026-11-05', $$Spot something you've walked past 100 times without seeing$$, $$Spot un truc devant lequel tu es passé 100 fois sans le voir$$, $$Spotea algo por lo que has pasado 100 veces sin verlo$$), -- FIND
  ('2026-11-06', $$Spot something you like to touch$$, $$Spot un truc que tu aimes toucher$$, $$Spotea algo que te gusta tocar$$), -- FIND
  ('2026-11-07', $$Put on something that isn't clothing$$, $$Enfile quelque chose qui n'est pas un vêtement$$, $$Ponte algo que no sea ropa$$), -- DO
  ('2026-11-08', $$Spot the biggest thing around you$$, $$Spot la chose la plus grande autour de toi$$, $$Spotea lo más grande que tengas alrededor$$), -- FIND
  ('2026-11-09', $$Turn something into a hat$$, $$Transforme un truc en chapeau$$, $$Convierte algo en un gorro$$), -- DO
  ('2026-11-10', $$Spot the ugliest thing you have on you$$, $$Spot le truc le plus moche que tu as sur toi$$, $$Spotea lo más feo que llevas encima$$), -- FIND
  ('2026-11-11', $$Spot what's directly above your head$$, $$Spot ce qu'il y a juste au-dessus de ta tête$$, $$Spotea lo que hay justo encima de tu cabeza$$), -- FIND
  ('2026-11-12', $$Show your favourite thing within reach$$, $$Montre l'objet que tu préfères à portée de main$$, $$Enseña tu cosa favorita que tengas a mano$$), -- FIND
  ('2026-11-13', $$Spot something that takes you back to your childhood$$, $$Spot un truc qui te ramène à ton enfance$$, $$Spotea algo que te lleva de vuelta a tu infancia$$), -- FIND
  ('2026-11-14', $$Spot something someone in your crew would steal$$, $$Spot un truc que quelqu'un de ton crew te piquerait$$, $$Spotea algo que alguien de tu crew te robaría$$), -- FIND
  ('2026-11-15', $$Spot something around you that you'd rather hide if someone walked in$$, $$Spot un truc autour de toi que tu préférerais cacher si quelqu'un arrivait$$, $$Spotea algo a tu alrededor que preferirías esconder si alguien entrara$$), -- FIND
  ('2026-11-16', $$Spot the only red thing around you$$, $$Spot le seul truc rouge autour de toi$$, $$Spotea lo único rojo a tu alrededor$$), -- FIND
  ('2026-11-17', $$Stand somewhere you've never stood$$, $$Monte quelque part où tu n'es jamais monté$$, $$Súbete a donde nunca te has subido$$), -- DO
  ('2026-11-18', $$Spot something younger than you$$, $$Spot quelque chose de plus jeune que toi$$, $$Spotea algo más joven que tú$$), -- FIND
  ('2026-11-19', $$Spot something you were given and love$$, $$Spot un truc qu'on t'a offert et que tu adores$$, $$Spotea algo que te regalaron y que adoras$$), -- FIND
  ('2026-11-20', $$Build the tallest stack you can$$, $$Construis l'empilement le plus haut possible$$, $$Construye la pila más alta que puedas$$), -- DO
  ('2026-11-21', $$Spot something nobody else in your crew will find$$, $$Spot un truc que personne d'autre de ton crew ne trouvera$$, $$Spotea algo que nadie más de tu crew va a encontrar$$), -- FIND
  ('2026-11-22', $$Turn three objects into a face$$, $$Transforme trois objets en visage$$, $$Convierte tres objetos en una cara$$), -- CREATION
  ('2026-11-23', $$Make something around you look beautiful$$, $$Embellis quelque chose autour de toi$$, $$Embellece algo a tu alrededor$$), -- DO
  ('2026-11-24', $$Make a flag for your crew$$, $$Fabrique un drapeau pour ton crew$$, $$Haz una bandera para tu crew$$), -- CREATION
  ('2026-11-25', $$Spot yourself in something that isn't a mirror$$, $$Spot ton reflet ailleurs que dans un miroir$$, $$Spotea tu reflejo en algo que no sea un espejo$$), -- FIND
  ('2026-11-26', $$Fit as many things as you can in one hand$$, $$Tiens le plus de trucs possible dans une main$$, $$Aguanta todo lo que puedas en una mano$$), -- DO
  ('2026-11-27', $$Put on everything you can in 60 seconds$$, $$Enfile tout ce que tu peux en 60 secondes$$, $$Ponte todo lo que puedas en 60 segundos$$), -- DO
  ('2026-11-28', $$Spot the smallest thing you can$$, $$Spot le truc le plus petit possible$$, $$Spotea lo más pequeño que puedas$$), -- FIND
  ('2026-11-29', $$Pick something up with your feet$$, $$Ramasse un truc avec tes pieds$$, $$Recoge algo con los pies$$), -- DO
  ('2026-11-30', $$Spot something that shouldn't be where it is$$, $$Spot un truc qui ne devrait pas être là où il est$$, $$Spotea algo que no debería estar donde está$$), -- FIND
  ('2026-12-01', $$Spot what's been in your bag the longest$$, $$Spot ce qui traîne dans ton sac depuis toujours$$, $$Spotea lo que lleva más tiempo en tu bolso$$), -- FIND
  ('2026-12-02', $$Spot something you could hide behind$$, $$Spot un truc derrière lequel tu pourrais te cacher$$, $$Spotea algo detrás de lo que podrías esconderte$$), -- FIND
  ('2026-12-03', $$Build something that holds your phone up$$, $$Construis un support pour ton téléphone$$, $$Construye un soporte para tu móvil$$), -- DO
  ('2026-12-04', $$Show what you're drinking$$, $$Montre ce que tu bois$$, $$Enseña lo que estás bebiendo$$), -- FIND
  ('2026-12-05', $$Make a weird sign with your hand$$, $$Fais un signe bizarre avec ta main$$, $$Haz una seña rara con la mano$$), -- DO
  ('2026-12-06', $$Spot something you bought and regret$$, $$Spot un truc que tu as acheté et que tu regrettes$$, $$Spotea algo que compraste y de lo que te arrepientes$$), -- FIND
  ('2026-12-07', $$Invent a new use for a spoon$$, $$Invente un nouvel usage à une cuillère$$, $$Inventa un nuevo uso para una cuchara$$), -- CREATION
  ('2026-12-08', $$Spot something you've been putting off for too long$$, $$Spot un truc que tu remets à plus tard depuis trop longtemps$$, $$Spotea algo que llevas demasiado tiempo posponiendo$$), -- FIND
  ('2026-12-09', $$Spot the highest thing you can touch$$, $$Spot le truc le plus haut que tu peux toucher$$, $$Spotea lo más alto que puedas tocar$$), -- FIND
  ('2026-12-10', $$Balance something on one finger$$, $$Tiens un truc en équilibre sur un doigt$$, $$Mantén algo en equilibrio sobre un dedo$$), -- DO
  ('2026-12-11', $$Spot a book within reach$$, $$Spot un livre à portée de main$$, $$Spotea un libro que tengas a mano$$) -- FIND
on conflict (date) do update set
  text    = excluded.text,
  text_fr = excluded.text_fr,
  text_es = excluded.text_es;

-- Expected: 61 rows touched.
-- select count(*) from prompts where date between '2026-10-12' and '2026-12-11';
