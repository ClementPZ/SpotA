-- ============================================================================
-- STALE. DO NOT PASTE THIS FILE. Superseded 23 Aug 2026 by
-- seed_prompts_2026-08-23_2026-10-15.sql.
--
-- It is kept only as the record of what the dares were before the editorial
-- pass of 23 Aug, and of the 8 dates from 15 to 22 Aug that were actually
-- played. Every other line in it was rewritten.
--
-- Pasting it upserts on date over the same window, so it would silently put
-- the 62 old dares back, including the ones that failed the five tests. If a
-- player has already answered one of those dates, it also moves the dare under
-- their spot. There is no undo.
-- ============================================================================
--
-- SpotA, daily dares in three languages, 2026-08-15 to 2026-10-15.
-- 62 rows, English plus French and Spanish, for the closed test opening on
-- all three at once (I18N.md).
--
-- Needs the text_fr and text_es columns, added by the prompt_locales
-- migration (20260820144305) and applied on the remote. Nothing to run
-- first. If a row ever fails on an unknown column, that migration is missing.
--
-- THIS OVERWRITES EXISTING ENGLISH. The range covers the rows already seeded
-- by seed_prompts_august.sql and seed_prompts_september.sql, and the English
-- here is a rewrite of them, not a copy: capitalisation is normalised, "one
-- minute" became "60 seconds". The upsert replaces text on all 62 dates.
--
-- EACH DARE CARRIES ITS OWN VERB AND OPENS ON A CAPITAL. The screen header
-- reads "Today ..." and no longer supplies "spot", so the dare is a standalone
-- imperative sentence: FIND rows open on "Spot", the others already open on
-- their own verb (Ask, Draw, Stack, Make). That first word is what renders in
-- violet at 56px, so it has to be the verb and nothing else.
--
-- "Spot" is invariable across the three languages, like "crew": the French and
-- Spanish FIND rows read "Spot quelque chose ..." and "Spot algo ...", not
-- "Spotte" or "Spotea". It is product vocabulary, not a translated verb.
--
-- Form, rotation, the five tests and the consent rule are in DARES.md, not
-- repeated here. The category in the trailing comment is editorial only:
-- there is no column for it and the client never reads it.
--
-- Strings are dollar-quoted so apostrophes and accents need no escaping.
-- Idempotent on date, re-running is safe. Paste in the Supabase SQL editor.

insert into prompts (date, text, text_fr, text_es) values
  ('2026-08-15', $$Ask someone to pull a face with you$$, $$Demande à quelqu'un de faire une grimace avec toi$$, $$Pide a alguien que haga una mueca contigo$$),                                     -- SOCIAL
  ('2026-08-16', $$Draw what's in front of you. Badly is fine.$$, $$Dessine ce que tu as devant toi. Moche, ça marche.$$, $$Dibuja lo que tienes delante. Mal vale.$$),                              -- CREATION
  ('2026-08-17', $$Spot something perfectly symmetrical$$, $$Spot quelque chose de parfaitement symétrique$$, $$Spot algo perfectamente simétrico$$),                                                -- FIND
  ('2026-08-18', $$Stack five things. Don't let them fall.$$, $$Empile cinq objets. Qu'ils ne tombent pas.$$, $$Apila cinco cosas. Que no se caigan.$$),                                             -- DO
  ('2026-08-19', $$Spot the bluest thing you can find$$, $$Spot la chose la plus bleue que tu trouves$$, $$Spot lo más azul que encuentres$$),                                                       -- FIND
  ('2026-08-20', $$Make a face out of what's on your table$$, $$Fais un visage avec ce qui traîne sur ta table$$, $$Haz una cara con lo que hay en tu mesa$$),                                       -- DO
  ('2026-08-21', $$Spot your best reflection today$$, $$Spot ton plus beau reflet du jour$$, $$Spot tu mejor reflejo del día$$),                                                                     -- FIND
  ('2026-08-22', $$Ask someone to teach you something in 60 seconds$$, $$Demande à quelqu'un de t'apprendre un truc en 60 secondes$$, $$Pide a alguien que te enseñe algo en 60 segundos$$),         -- SOCIAL
  ('2026-08-23', $$Draw the view from your window$$, $$Dessine la vue depuis ta fenêtre$$, $$Dibuja la vista desde tu ventana$$),                                                                    -- CREATION
  ('2026-08-24', $$Balance something where it shouldn't stay$$, $$Fais tenir un truc là où ça ne devrait pas$$, $$Sostén algo donde no debería aguantar$$),                                          -- DO
  ('2026-08-25', $$Spot the smallest thing you can photograph$$, $$Spot la plus petite chose que tu peux photographier$$, $$Spot la cosa más pequeña que puedas fotografiar$$),                      -- FIND
  ('2026-08-26', $$Sort something by colour$$, $$Range quelque chose par couleur$$, $$Ordena algo por color$$),                                                                                      -- DO
  ('2026-08-27', $$Spot something that makes a sound$$, $$Spot quelque chose qui fait du bruit$$, $$Spot algo que hace ruido$$),                                                                     -- FIND
  ('2026-08-28', $$Build the tallest thing you can in 60 seconds$$, $$Construis le plus haut possible en 60 secondes$$, $$Construye lo más alto que puedas en 60 segundos$$),                        -- DO
  ('2026-08-29', $$Let someone pick what you have to shoot$$, $$Laisse quelqu'un choisir ce que tu dois photographier$$, $$Que alguien elija el objeto que tienes que fotografiar$$),                -- SOCIAL
  ('2026-08-30', $$Draw someone in your crew from memory$$, $$Dessine quelqu'un de ton crew de mémoire$$, $$Dibuja de memoria a alguien de tu crew$$),                                               -- CREATION
  ('2026-08-31', $$Spot something that's been used a lot$$, $$Spot quelque chose de bien usé$$, $$Spot algo muy usado$$),                                                                            -- FIND
  ('2026-09-01', $$Hide something, then shoot the hiding place$$, $$Cache un objet, puis photographie la cachette$$, $$Esconde algo y fotografía el escondite$$),                                    -- DO
  ('2026-09-02', $$Spot the best shadow you can find$$, $$Spot la plus belle ombre que tu trouves$$, $$Spot la mejor sombra que encuentres$$),                                                       -- FIND
  ('2026-09-03', $$Make a shadow puppet on a wall$$, $$Fais une ombre chinoise sur un mur$$, $$Haz una sombra chinesca en la pared$$),                                                               -- DO
  ('2026-09-04', $$Spot something perfectly stacked$$, $$Spot quelque chose de parfaitement empilé$$, $$Spot algo perfectamente apilado$$),                                                          -- FIND
  ('2026-09-05', $$Ask someone for their favourite thing nearby$$, $$Demande à quelqu'un son objet préféré dans le coin$$, $$Pide a alguien su cosa favorita de por aquí$$),                         -- SOCIAL
  ('2026-09-06', $$Make something small out of paper$$, $$Fabrique un petit truc en papier$$, $$Haz algo pequeño con papel$$),                                                                       -- CREATION
  ('2026-09-07', $$Rearrange one shelf so it looks better$$, $$Réorganise une étagère pour qu'elle soit plus belle$$, $$Reorganiza una estantería para que se vea mejor$$),                          -- DO
  ('2026-09-08', $$Spot two things that match by accident$$, $$Spot deux choses assorties par hasard$$, $$Spot dos cosas que combinan sin querer$$),                                                 -- FIND
  ('2026-09-09', $$Fold paper into something useful$$, $$Plie une feuille en quelque chose d'utile$$, $$Dobla un papel hasta que sirva para algo$$),                                                 -- DO
  ('2026-09-10', $$Spot the oldest sign on your street$$, $$Spot l'enseigne la plus vieille de ta rue$$, $$Spot el cartel más viejo de tu calle$$),                                                  -- FIND
  ('2026-09-11', $$Wrap something so nobody can tell what it is$$, $$Emballe un objet pour que personne ne devine$$, $$Envuelve algo para que nadie sepa qué es$$),                                  -- DO
  ('2026-09-12', $$Ask someone to copy your pose$$, $$Demande à quelqu'un de copier ta pose$$, $$Pide a alguien que copie tu pose$$),                                                                -- SOCIAL
  ('2026-09-13', $$Draw today as a single object$$, $$Dessine ta journée en un seul objet$$, $$Dibuja tu día como un solo objeto$$),                                                                 -- CREATION
  ('2026-09-14', $$Spot something you've walked past a hundred times$$, $$Spot un truc devant lequel tu passes cent fois$$, $$Spot algo por lo que has pasado cien veces$$),                         -- FIND
  ('2026-09-15', $$Make something float$$, $$Fais flotter quelque chose$$, $$Haz que algo flote$$),                                                                                                  -- DO
  ('2026-09-16', $$Spot the most worn-out thing near you$$, $$Spot la chose la plus usée autour de toi$$, $$Spot lo más desgastado que tengas cerca$$),                                              -- FIND
  ('2026-09-17', $$Line up five things by size$$, $$Aligne cinq objets par taille$$, $$Alinea cinco cosas por tamaño$$),                                                                             -- DO
  ('2026-09-18', $$Spot something that doesn't belong where it is$$, $$Spot quelque chose qui jure avec son décor$$, $$Spot algo que no pega con lo que tiene alrededor$$),                          -- FIND
  ('2026-09-19', $$Ask for the strangest thing in someone's bag$$, $$Demande le truc le plus bizarre dans le sac de quelqu'un$$, $$Pide lo más raro que alguien lleve en el bolso$$),                -- SOCIAL
  ('2026-09-20', $$Draw the last thing that made you laugh$$, $$Dessine la dernière chose qui t'a fait rire$$, $$Dibuja lo último que te hizo reír$$),                                               -- CREATION
  ('2026-09-21', $$Spell a word using objects only$$, $$Écris un mot uniquement avec des objets$$, $$Escribe una palabra solo con objetos$$),                                                        -- DO
  ('2026-09-22', $$Spot the best texture within arm's reach$$, $$Spot la plus belle matière à portée de main$$, $$Spot la mejor textura a tu alcance$$),                                             -- FIND
  ('2026-09-23', $$Make a straight line out of ten things$$, $$Fais une ligne droite avec dix objets$$, $$Haz una línea recta con diez cosas$$),                                                     -- DO
  ('2026-09-24', $$Spot something round that isn't a wheel$$, $$Spot quelque chose de rond qui n'est pas une roue$$, $$Spot algo redondo que no sea una rueda$$),                                    -- FIND
  ('2026-09-25', $$Make two objects look like they're talking$$, $$Fais parler deux objets$$, $$Haz que dos objetos parezcan hablar$$),                                                              -- DO
  ('2026-09-26', $$Ask someone to draw you in ten seconds$$, $$Demande à quelqu'un de te dessiner en dix secondes$$, $$Pide a alguien que te dibuje en diez segundos$$),                             -- SOCIAL
  ('2026-09-27', $$Sculpt something tiny from what's in your pocket$$, $$Fais une mini sculpture avec ce qu'il y a dans ta poche$$, $$Haz una escultura mínima con lo que llevas en el bolsillo$$),  -- CREATION
  ('2026-09-28', $$Spot something with a number on it$$, $$Spot quelque chose avec un chiffre dessus$$, $$Spot algo que lleve un número$$),                                                          -- FIND
  ('2026-09-29', $$Make a pattern and shoot it from above$$, $$Crée un motif et photographie-le d'en haut$$, $$Crea un patrón y fotografíalo desde arriba$$),                                        -- DO
  ('2026-09-30', $$Spot something that's been repaired$$, $$Spot quelque chose qui a été réparé$$, $$Spot algo que ha sido reparado$$),                                                              -- FIND
  ('2026-10-01', $$Put something where it's never been$$, $$Mets un objet là où il n'a jamais été$$, $$Pon algo donde nunca ha estado$$),                                                            -- DO
  ('2026-10-02', $$Spot the softest thing you can find$$, $$Spot la chose la plus douce que tu trouves$$, $$Spot lo más suave que encuentres$$),                                                     -- FIND
  ('2026-10-03', $$Ask someone to swap objects$$, $$Demande à quelqu'un d'échanger un objet$$, $$Pide a alguien intercambiar un objeto$$),                                                           -- SOCIAL
  ('2026-10-04', $$Draw your morning as a single shape$$, $$Dessine ta matinée en une seule forme$$, $$Dibuja tu mañana como una sola forma$$),                                                      -- CREATION
  ('2026-10-05', $$Turn something upside down and make it look right$$, $$Retourne un objet et fais comme si c'était normal$$, $$Pon algo del revés y que parezca correcto$$),                       -- DO
  ('2026-10-06', $$Spot a handwritten word out in the wild$$, $$Spot un mot écrit à la main quelque part$$, $$Spot una palabra escrita a mano por ahí$$),                                            -- FIND
  ('2026-10-07', $$Build a bridge between two chairs$$, $$Construis un pont entre deux chaises$$, $$Construye un puente entre dos sillas$$),                                                         -- DO
  ('2026-10-08', $$Spot the tallest thing you can see from where you stand$$, $$Spot la chose la plus haute visible d'où tu es$$, $$Spot lo más alto que ves desde donde estás$$),                   -- FIND
  ('2026-10-09', $$Wear something that isn't clothing$$, $$Porte quelque chose qui n'est pas un vêtement$$, $$Ponte algo que no sea ropa$$),                                                         -- DO
  ('2026-10-10', $$Ask for the oldest thing someone carries$$, $$Demande le plus vieux truc que quelqu'un a sur lui$$, $$Pide lo más viejo que alguien lleve encima$$),                              -- SOCIAL
  ('2026-10-11', $$Make a paper hat and wear it$$, $$Fais un chapeau en papier et porte-le$$, $$Haz un gorro de papel y póntelo$$),                                                                  -- CREATION
  ('2026-10-12', $$Spot something nobody else in your crew will find$$, $$Spot un truc que personne d'autre de ton crew ne trouvera$$, $$Spot algo que nadie más de tu crew va a encontrar$$),       -- FIND
  ('2026-10-13', $$Fill the frame with one colour$$, $$Remplis le cadre d'une seule couleur$$, $$Llena el encuadre con un solo color$$),                                                             -- DO
  ('2026-10-14', $$Spot a door you've never opened$$, $$Spot une porte que tu n'as jamais ouverte$$, $$Spot una puerta que nunca has abierto$$),                                                     -- FIND
  ('2026-10-15', $$Make something look bigger than it is$$, $$Fais paraître un objet plus grand qu'il n'est$$, $$Haz que algo parezca más grande de lo que es$$)                                   -- DO
on conflict (date) do update set
  text    = excluded.text,
  text_fr = excluded.text_fr,
  text_es = excluded.text_es;

-- Expected: 62 rows touched.
-- select count(*) from prompts where date between '2026-08-15' and '2026-10-15';
