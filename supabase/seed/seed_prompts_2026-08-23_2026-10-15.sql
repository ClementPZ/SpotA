-- SpotA, daily dares in three languages, 2026-08-23 to 2026-10-15.
-- 54 rows, English plus French and Spanish, for the closed test opening on
-- all three at once (I18N.md).
--
-- Needs the text_fr and text_es columns, added by the prompt_locales
-- migration (20260820144305) and applied on the remote. Nothing to run
-- first. If a row ever fails on an unknown column, that migration is missing.
--
-- IT STARTS ON 2026-08-23, TODAY, AND THAT IS THE POINT. The full set runs from
-- 2026-08-15 in seed_prompts_2026-08-15_2026-10-15.sql, which is now stale and
-- carries a warning header. The first 8 dates are cut here because they have
-- been played: rewriting the text on a prompt somebody already answered moves
-- the dare under their spot.
--
-- THE EDITORIAL PASS OF 23 AUG REWROTE ALMOST EVERY LINE. What changed, and
-- why, in one place so the next pass does not undo it:
--
--   THE FACE, test 4, was the failure the old set never saw. It was a gallery
--   of objects: on 39 weekday dares, 3 put the player's body in the rear photo
--   and the rest were still lifes. FIND now aims at a verdict or a small
--   reveal rather than a hunt, and DO now aims at the body. The phrase
--   "the -est thing you can find" is gone.
--
--   THE VIOLET WORD was the same word every other day. The old set opened 45
--   of 62 dares on four words, Spot, Make, Ask and Draw. Draw alone took 6 of
--   9 Sundays, which is also the highest cringe verb there is for somebody who
--   thinks they cannot draw. No dare in this file asks anybody to draw.
--
--   THE CHORES are gone. Sorting by colour, lining things up by size and
--   tidying a shelf are tasks, not games, and none of them produces a face.
--   One survives on purpose, see the 7 Sept row.
--
--   A SECOND PERSON WAS ASSUMED. Every Saturday died if the player was home
--   alone, which breaks test 1 without ever looking broken. Each SOCIAL row
--   now carries a solo fallback in the hint columns, and the asking stays the
--   game, so test 5 is untouched. Fallbacks live in
--   seed_prompt_hints_2026-08-23_2026-10-15.sql.
--
--   SUNDAY IS NO LONGER LOCKED TO CREATION. The category survives, the
--   calendar rule does not: 13 Sept is a FIND. What matters is that CREATION
--   exists in the test, not which weekday carries it.
--
-- EACH DARE CARRIES ITS OWN VERB AND OPENS ON A CAPITAL. The screen header
-- reads "Today ..." and no longer supplies "spot", so the dare is a standalone
-- imperative sentence: FIND rows open on "Spot", the others on their own verb.
-- That first word is what renders in violet at 56px, so it has to be the verb
-- and nothing else.
--
-- "SPOT" IS INVARIABLE IN ENGLISH AND FRENCH, CONJUGATED IN SPANISH. The
-- French FIND rows read "Spot un truc ...", the word treated like "crew",
-- product vocabulary rather than a verb to translate. The 20 Spanish FIND rows
-- open on "Spotea", the tu imperative of spotear.
--
-- Decided 23 Aug 2026, and it REVERSES what this file and DARES.md said the
-- day before, when the rule was invariable in all three. It is written out
-- here rather than left to be rediscovered: the three languages diverge on
-- this one word on purpose, and a later pass "fixing" the Spanish back to
-- "Spot algo" would be undoing a decision, not a typo.
--
-- THE SPANISH IS A DRAFT. It has never been read by a native speaker, and
-- HANDOFF.md holds that review as a blocker before the test opens.
--
-- Form, rotation, the five tests and the consent rule are in DARES.md, not
-- repeated here. The category in the trailing comment is editorial only:
-- there is no column for it and the client never reads it.
--
-- Strings are dollar-quoted so apostrophes and accents need no escaping.
-- Idempotent on date, re-running is safe. Paste in the Supabase SQL editor.

insert into prompts (date, text, text_fr, text_es) values
  ('2026-08-23', $$Turn three objects into a monster$$, $$Transforme trois objets en monstre$$, $$Convierte tres objetos en un monstruo$$),                                            -- CREATION
  ('2026-08-24', $$Balance something where it shouldn't stay$$, $$Fais tenir un truc là où ça ne devrait pas$$, $$Sostén algo donde no debería aguantar$$),                            -- DO
  ('2026-08-25', $$Spot something that looks like a face$$, $$Spot un truc qui ressemble à un visage$$, $$Spotea algo que parece una cara$$),                                            -- FIND
  ('2026-08-26', $$Stack five things. Don't let them fall.$$, $$Empile cinq objets. Qu'ils ne tombent pas.$$, $$Apila cinco cosas. Que no se caigan.$$),                               -- DO
  ('2026-08-27', $$Spot what's under your bed$$, $$Spot ce qu'il y a sous ton lit$$, $$Spotea lo que hay debajo de tu cama$$),                                                           -- FIND
  ('2026-08-28', $$Build the tallest thing you can in 60 seconds$$, $$Construis le plus haut possible en 60 secondes$$, $$Construye lo más alto que puedas en 60 segundos$$),           -- DO
  ('2026-08-29', $$Ask someone to pull a face with you$$, $$Demande à quelqu'un de faire une grimace avec toi$$, $$Pide a alguien que haga una mueca contigo$$),                       -- SOCIAL
  ('2026-08-30', $$Build the worst possible chair$$, $$Construis la pire chaise possible$$, $$Construye la peor silla posible$$),                                                      -- CREATION
  ('2026-08-31', $$Spot the ugliest thing you own$$, $$Spot le truc le plus moche que tu possèdes$$, $$Spotea lo más feo que tienes$$),                                                  -- FIND
  ('2026-09-01', $$Jump and get both feet off the ground$$, $$Saute avec les deux pieds en l'air$$, $$Salta con los dos pies en el aire$$),                                            -- DO
  ('2026-09-02', $$Spot something that's broken and still in use$$, $$Spot un truc cassé qui sert encore$$, $$Spotea algo roto que sigues usando$$),                                     -- FIND
  ('2026-09-03', $$Turn something into a hat$$, $$Transforme un truc en chapeau$$, $$Convierte algo en un gorro$$),                                                                    -- DO
  ('2026-09-04', $$Spot what's directly above your head$$, $$Spot ce qu'il y a juste au-dessus de ta tête$$, $$Spotea lo que hay justo encima de tu cabeza$$),                           -- FIND
  ('2026-09-05', $$Ask someone for their favourite thing within reach$$, $$Demande à quelqu'un son objet préféré à portée de main$$, $$Pide a alguien su cosa favorita que tenga a mano$$), -- SOCIAL
  ('2026-09-06', $$Dress an object like a person$$, $$Habille un objet comme une personne$$, $$Viste un objeto como a una persona$$),                                                  -- CREATION
  ('2026-09-07', $$Rearrange something so it looks better$$, $$Réorganise un truc pour que ce soit plus beau$$, $$Reorganiza algo para que se vea mejor$$),                            -- DO
  ('2026-09-08', $$Spot two things that go weirdly well together$$, $$Spot deux trucs qui vont trop bien ensemble$$, $$Spotea dos cosas que pegan demasiado bien$$),                     -- FIND
  ('2026-09-09', $$Reach something without touching the floor$$, $$Attrape un truc sans toucher le sol$$, $$Alcanza algo sin tocar el suelo$$),                                        -- DO
  ('2026-09-10', $$Spot something older than you$$, $$Spot un truc plus vieux que toi$$, $$Spotea algo más viejo que tú$$),                                                              -- FIND
  ('2026-09-11', $$Hold something up with one finger$$, $$Tiens un truc en équilibre sur un doigt$$, $$Sostén algo con un solo dedo$$),                                                -- DO
  ('2026-09-12', $$Get someone to guess what's in your hand$$, $$Fais deviner à quelqu'un ce que tu as dans la main$$, $$Haz que alguien adivine qué tienes en la mano$$),             -- SOCIAL
  ('2026-09-13', $$Spot the thing that sums up your day$$, $$Spot le truc qui résume ta journée$$, $$Spotea lo que resume tu día$$),                                                     -- FIND
  ('2026-09-14', $$Spot something you've walked past a hundred times$$, $$Spot un truc devant lequel tu passes cent fois$$, $$Spotea algo por lo que has pasado cien veces$$),           -- FIND
  ('2026-09-15', $$Throw something and catch it in the photo$$, $$Lance un truc et attrape-le sur la photo$$, $$Lanza algo y atrápalo en la foto$$),                                   -- DO
  ('2026-09-16', $$Spot the most worn-out thing near you$$, $$Spot la chose la plus usée autour de toi$$, $$Spotea lo más desgastado que tengas cerca$$),                                -- FIND
  ('2026-09-17', $$Wear something that isn't clothing$$, $$Porte quelque chose qui n'est pas un vêtement$$, $$Ponte algo que no sea ropa$$),                                           -- DO
  ('2026-09-18', $$Spot something that doesn't belong where it is$$, $$Spot un truc qui jure avec son décor$$, $$Spotea algo que no pega con lo que tiene alrededor$$),                  -- FIND
  ('2026-09-19', $$Ask for the strangest thing in someone's bag$$, $$Demande le truc le plus bizarre dans le sac de quelqu'un$$, $$Pide lo más raro que alguien lleve en el bolso$$),  -- SOCIAL
  ('2026-09-20', $$Make a flag for your crew$$, $$Fabrique un drapeau pour ton crew$$, $$Haz una bandera para tu crew$$),                                                              -- CREATION
  ('2026-09-21', $$Knock something over on purpose$$, $$Fais tomber un truc exprès$$, $$Tira algo a propósito$$),                                                                      -- DO
  ('2026-09-22', $$Spot something you like to touch$$, $$Spot un truc que tu aimes toucher$$, $$Spotea algo que te gusta tocar$$),                                                       -- FIND
  ('2026-09-23', $$Fit as many things as you can in one hand$$, $$Tiens le plus de trucs possible dans une main$$, $$Aguanta todo lo que puedas en una mano$$),                        -- DO
  ('2026-09-24', $$Spot the highest thing you can touch$$, $$Spot le truc le plus haut que tu peux toucher$$, $$Spotea lo más alto que puedas tocar$$),                                  -- FIND
  ('2026-09-25', $$Walk 5 steps with something on your head$$, $$Fais 5 pas avec un truc sur la tête$$, $$Da 5 pasos con algo en la cabeza$$),                                         -- DO
  ('2026-09-26', $$Get someone to pick what you photograph$$, $$Fais choisir à quelqu'un ce que tu photographies$$, $$Haz que alguien elija lo que fotografías$$),                     -- SOCIAL
  ('2026-09-27', $$Show your day with 3 objects$$, $$Raconte ta journée avec 3 objets$$, $$Cuenta tu día con 3 objetos$$),                                                             -- CREATION
  ('2026-09-28', $$Spot what's been in your bag the longest$$, $$Spot ce qui traîne dans ton sac depuis toujours$$, $$Spotea lo que lleva más tiempo en tu bolso$$),                     -- FIND
  ('2026-09-29', $$Pick something up with your feet$$, $$Ramasse un truc avec tes pieds$$, $$Recoge algo con los pies$$),                                                              -- DO
  ('2026-09-30', $$Spot yourself in something that isn't a mirror$$, $$Spot ton reflet ailleurs que dans un miroir$$, $$Spotea tu reflejo en algo que no sea un espejo$$),               -- FIND
  ('2026-10-01', $$Build something that holds your phone up$$, $$Construis un support pour ton téléphone$$, $$Construye un soporte para tu móvil$$),                                   -- DO
  ('2026-10-02', $$Spot something you can hide behind$$, $$Spot un truc derrière lequel te cacher$$, $$Spotea algo detrás de lo que esconderte$$),                                       -- FIND
  ('2026-10-03', $$Ask someone to teach you something in 60 seconds$$, $$Demande à quelqu'un de t'apprendre un truc en 60 secondes$$, $$Pide a alguien que te enseñe algo en 60 segundos$$), -- SOCIAL
  ('2026-10-04', $$Invent a new use for a spoon$$, $$Invente un nouvel usage à une cuillère$$, $$Inventa un nuevo uso para una cuchara$$),                                             -- CREATION
  ('2026-10-05', $$Carry as much as you can in one trip$$, $$Porte le plus possible en un seul voyage$$, $$Carga todo lo que puedas de una vez$$),                                     -- DO
  ('2026-10-06', $$Spot the only red thing around you$$, $$Spot le seul truc rouge autour de toi$$, $$Spotea lo único rojo a tu alrededor$$),                                            -- FIND
  ('2026-10-07', $$Make something tiny look huge$$, $$Fais passer un truc minuscule pour un géant$$, $$Haz que algo diminuto parezca enorme$$),                                        -- DO
  ('2026-10-08', $$Spot something someone in your crew would steal$$, $$Spot un truc que quelqu'un de ton crew te piquerait$$, $$Spotea algo que alguien de tu crew te robaría$$),       -- FIND
  ('2026-10-09', $$Put on everything you can in 60 seconds$$, $$Enfile tout ce que tu peux en 60 secondes$$, $$Ponte todo lo que puedas en 60 segundos$$),                             -- DO
  ('2026-10-10', $$Ask someone to show you the last photo they took$$, $$Demande à quelqu'un sa dernière photo$$, $$Pide a alguien su última foto$$),                                  -- SOCIAL
  ('2026-10-11', $$Make the tiniest thing you can$$, $$Fabrique le plus petit truc possible$$, $$Haz la cosa más pequeña que puedas$$),                                                -- CREATION
  ('2026-10-12', $$Spot something nobody else in your crew will find$$, $$Spot un truc que personne d'autre de ton crew ne trouvera$$, $$Spotea algo que nadie más de tu crew va a encontrar$$), -- FIND
  ('2026-10-13', $$Fill the frame with a single colour$$, $$Remplis tout le cadre d'une seule couleur$$, $$Llena todo el encuadre con un solo color$$),                                -- DO
  ('2026-10-14', $$Spot something you've never opened$$, $$Spot un truc que tu n'as jamais ouvert$$, $$Spotea algo que nunca has abierto$$),                                             -- FIND
  ('2026-10-15', $$Stand somewhere you've never stood$$, $$Monte quelque part où tu n'es jamais monté$$, $$Súbete a donde nunca te has subido$$)                                       -- DO
on conflict (date) do update set
  text    = excluded.text,
  text_fr = excluded.text_fr,
  text_es = excluded.text_es;

-- Expected: 54 rows touched.
-- select count(*) from prompts where date between '2026-08-23' and '2026-10-15';
