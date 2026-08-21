-- SpotA, daily dares in three languages, 2026-08-15 to 2026-10-15.
-- 62 rows, English plus French and Spanish, for the closed test opening on
-- all three at once (I18N.md).
--
-- REQUIRES migration 0012_prompt_locales.sql. This file writes text_fr and
-- text_es, which do not exist on prompts yet. Run the migration first or
-- every row fails on an unknown column.
--
-- THIS OVERWRITES EXISTING ENGLISH. The range covers the rows already seeded
-- by seed_prompts_august.sql and seed_prompts_september.sql, and the English
-- here is a rewrite of them, not a copy: capitalisation is normalised, "one
-- minute" became "60 seconds". The upsert replaces text on all 62 dates.
--
-- Written lowercase with no leading article beyond what the dare needs,
-- because Today renders it straight under the fixed header "Today, spot ..."
-- with the first word in lime (today.dart). A capital reads as a second
-- sentence starting mid-title.
--
-- The category in the trailing comment is editorial only, there is no column
-- for it and the client never reads it. Weekdays alternate FIND and DO,
-- Saturday is SOCIAL, Sunday is CREATION.
--
-- SOCIAL dares always ask rather than instruct: the privacy policy promises
-- nobody is photographed against their will, so the asking is the game.
--
-- Strings are dollar-quoted so apostrophes and accents need no escaping.
-- Idempotent on date, re-running is safe. Paste in the Supabase SQL editor.

insert into prompts (date, text, text_fr, text_es) values
  ('2026-08-15', $$ask someone to pull a face with you$$, $$demande à quelqu'un de faire une grimace avec toi$$, $$pide a alguien que haga una mueca contigo$$),                       -- SOCIAL
  ('2026-08-16', $$draw what's in front of you. Badly is fine.$$, $$dessine ce que tu as devant toi. Moche, ça marche.$$, $$dibuja lo que tienes delante. Mal vale.$$),                -- CREATION
  ('2026-08-17', $$something perfectly symmetrical$$, $$quelque chose de parfaitement symétrique$$, $$algo perfectamente simétrico$$),                                                 -- FIND
  ('2026-08-18', $$stack five things. Don't let them fall.$$, $$empile cinq objets. Qu'ils ne tombent pas.$$, $$apila cinco cosas. Que no se caigan.$$),                               -- DO
  ('2026-08-19', $$the bluest thing you can find$$, $$la chose la plus bleue que tu trouves$$, $$lo más azul que encuentres$$),                                                        -- FIND
  ('2026-08-20', $$make a face out of what's on your table$$, $$fais un visage avec ce qui traîne sur ta table$$, $$haz una cara con lo que hay en tu mesa$$),                         -- DO
  ('2026-08-21', $$your best reflection today$$, $$ton plus beau reflet du jour$$, $$tu mejor reflejo del día$$),                                                                      -- FIND
  ('2026-08-22', $$ask someone to teach you something in 60 seconds$$, $$demande à quelqu'un de t'apprendre un truc en 60 secondes$$, $$pide a alguien que te enseñe algo en 60 segundos$$), -- SOCIAL
  ('2026-08-23', $$draw the view from your window$$, $$dessine la vue depuis ta fenêtre$$, $$dibuja la vista desde tu ventana$$),                                                      -- CREATION
  ('2026-08-24', $$balance something where it shouldn't stay$$, $$fais tenir un truc là où ça ne devrait pas$$, $$sostén algo donde no debería aguantar$$),                            -- DO
  ('2026-08-25', $$the smallest thing you can photograph$$, $$la plus petite chose que tu peux photographier$$, $$la cosa más pequeña que puedas fotografiar$$),                       -- FIND
  ('2026-08-26', $$sort something by colour$$, $$range quelque chose par couleur$$, $$ordena algo por color$$),                                                                        -- DO
  ('2026-08-27', $$something that makes a sound$$, $$quelque chose qui fait du bruit$$, $$algo que hace ruido$$),                                                                      -- FIND
  ('2026-08-28', $$build the tallest thing you can in 60 seconds$$, $$construis le plus haut possible en 60 secondes$$, $$construye lo más alto que puedas en 60 segundos$$),           -- DO
  ('2026-08-29', $$let someone pick what you have to shoot$$, $$laisse quelqu'un choisir ce que tu dois photographier$$, $$que alguien elija el objeto que tienes que fotografiar$$),   -- SOCIAL
  ('2026-08-30', $$draw someone in your crew from memory$$, $$dessine quelqu'un de ton crew de mémoire$$, $$dibuja de memoria a alguien de tu crew$$),                                 -- CREATION
  ('2026-08-31', $$something that's been used a lot$$, $$quelque chose de bien usé$$, $$algo muy usado$$),                                                                             -- FIND
  ('2026-09-01', $$hide something, then shoot the hiding place$$, $$cache un objet, puis photographie la cachette$$, $$esconde algo y fotografía el escondite$$),                      -- DO
  ('2026-09-02', $$the best shadow you can find$$, $$la plus belle ombre que tu trouves$$, $$la mejor sombra que encuentres$$),                                                        -- FIND
  ('2026-09-03', $$make a shadow puppet on a wall$$, $$fais une ombre chinoise sur un mur$$, $$haz una sombra chinesca en la pared$$),                                                 -- DO
  ('2026-09-04', $$something perfectly stacked$$, $$quelque chose de parfaitement empilé$$, $$algo perfectamente apilado$$),                                                           -- FIND
  ('2026-09-05', $$ask someone for their favourite thing nearby$$, $$demande à quelqu'un son objet préféré dans le coin$$, $$pide a alguien su cosa favorita de por aquí$$),           -- SOCIAL
  ('2026-09-06', $$make something small out of paper$$, $$fabrique un petit truc en papier$$, $$haz algo pequeño con papel$$),                                                         -- CREATION
  ('2026-09-07', $$rearrange one shelf so it looks better$$, $$réorganise une étagère pour qu'elle soit plus belle$$, $$reorganiza una estantería para que se vea mejor$$),            -- DO
  ('2026-09-08', $$two things that match by accident$$, $$deux choses assorties par hasard$$, $$dos cosas que combinan sin querer$$),                                                  -- FIND
  ('2026-09-09', $$fold paper into something useful$$, $$plie une feuille en quelque chose d'utile$$, $$dobla un papel hasta que sirva para algo$$),                                   -- DO
  ('2026-09-10', $$the oldest sign on your street$$, $$l'enseigne la plus vieille de ta rue$$, $$el cartel más viejo de tu calle$$),                                                   -- FIND
  ('2026-09-11', $$wrap something so nobody can tell what it is$$, $$emballe un objet pour que personne ne devine$$, $$envuelve algo para que nadie sepa qué es$$),                    -- DO
  ('2026-09-12', $$ask someone to copy your pose$$, $$demande à quelqu'un de copier ta pose$$, $$pide a alguien que copie tu pose$$),                                                  -- SOCIAL
  ('2026-09-13', $$draw today as a single object$$, $$dessine ta journée en un seul objet$$, $$dibuja tu día como un solo objeto$$),                                                   -- CREATION
  ('2026-09-14', $$something you've walked past a hundred times$$, $$un truc devant lequel tu passes cent fois$$, $$algo por lo que has pasado cien veces$$),                          -- FIND
  ('2026-09-15', $$make something float$$, $$fais flotter quelque chose$$, $$haz que algo flote$$),                                                                                    -- DO
  ('2026-09-16', $$the most worn-out thing near you$$, $$la chose la plus usée autour de toi$$, $$lo más desgastado que tengas cerca$$),                                               -- FIND
  ('2026-09-17', $$line up five things by size$$, $$aligne cinq objets par taille$$, $$alinea cinco cosas por tamaño$$),                                                               -- DO
  ('2026-09-18', $$something that doesn't belong where it is$$, $$quelque chose qui jure avec son décor$$, $$algo que no pega con lo que tiene alrededor$$),                           -- FIND
  ('2026-09-19', $$ask for the strangest thing in someone's bag$$, $$demande le truc le plus bizarre dans le sac de quelqu'un$$, $$pide lo más raro que alguien lleve en el bolso$$),  -- SOCIAL
  ('2026-09-20', $$draw the last thing that made you laugh$$, $$dessine la dernière chose qui t'a fait rire$$, $$dibuja lo último que te hizo reír$$),                                 -- CREATION
  ('2026-09-21', $$spell a word using objects only$$, $$écris un mot uniquement avec des objets$$, $$escribe una palabra solo con objetos$$),                                          -- DO
  ('2026-09-22', $$the best texture within arm's reach$$, $$la plus belle matière à portée de main$$, $$la mejor textura a tu alcance$$),                                              -- FIND
  ('2026-09-23', $$make a straight line out of ten things$$, $$fais une ligne droite avec dix objets$$, $$haz una línea recta con diez cosas$$),                                       -- DO
  ('2026-09-24', $$something round that isn't a wheel$$, $$quelque chose de rond qui n'est pas une roue$$, $$algo redondo que no sea una rueda$$),                                     -- FIND
  ('2026-09-25', $$make two objects look like they're talking$$, $$fais parler deux objets$$, $$haz que dos objetos parezcan hablar$$),                                                -- DO
  ('2026-09-26', $$ask someone to draw you in ten seconds$$, $$demande à quelqu'un de te dessiner en dix secondes$$, $$pide a alguien que te dibuje en diez segundos$$),               -- SOCIAL
  ('2026-09-27', $$sculpt something tiny from what's in your pocket$$, $$fais une mini sculpture avec ce qu'il y a dans ta poche$$, $$haz una escultura mínima con lo que llevas en el bolsillo$$), -- CREATION
  ('2026-09-28', $$something with a number on it$$, $$quelque chose avec un chiffre dessus$$, $$algo que lleve un número$$),                                                           -- FIND
  ('2026-09-29', $$make a pattern and shoot it from above$$, $$crée un motif et photographie-le d'en haut$$, $$crea un patrón y fotografíalo desde arriba$$),                          -- DO
  ('2026-09-30', $$something that's been repaired$$, $$quelque chose qui a été réparé$$, $$algo que ha sido reparado$$),                                                               -- FIND
  ('2026-10-01', $$put something where it's never been$$, $$mets un objet là où il n'a jamais été$$, $$pon algo donde nunca ha estado$$),                                              -- DO
  ('2026-10-02', $$the softest thing you can find$$, $$la chose la plus douce que tu trouves$$, $$lo más suave que encuentres$$),                                                      -- FIND
  ('2026-10-03', $$ask someone to swap objects$$, $$demande à quelqu'un d'échanger un objet$$, $$pide a alguien intercambiar un objeto$$),                                             -- SOCIAL
  ('2026-10-04', $$draw your morning as a single shape$$, $$dessine ta matinée en une seule forme$$, $$dibuja tu mañana como una sola forma$$),                                        -- CREATION
  ('2026-10-05', $$turn something upside down and make it look right$$, $$retourne un objet et fais comme si c'était normal$$, $$pon algo del revés y que parezca correcto$$),         -- DO
  ('2026-10-06', $$a handwritten word out in the wild$$, $$un mot écrit à la main quelque part$$, $$una palabra escrita a mano por ahí$$),                                             -- FIND
  ('2026-10-07', $$build a bridge between two chairs$$, $$construis un pont entre deux chaises$$, $$construye un puente entre dos sillas$$),                                           -- DO
  ('2026-10-08', $$the tallest thing you can see from where you stand$$, $$la chose la plus haute visible d'où tu es$$, $$lo más alto que ves desde donde estás$$),                    -- FIND
  ('2026-10-09', $$wear something that isn't clothing$$, $$porte quelque chose qui n'est pas un vêtement$$, $$ponte algo que no sea ropa$$),                                           -- DO
  ('2026-10-10', $$ask for the oldest thing someone carries$$, $$demande le plus vieux truc que quelqu'un a sur lui$$, $$pide lo más viejo que alguien lleve encima$$),                -- SOCIAL
  ('2026-10-11', $$make a paper hat and wear it$$, $$fais un chapeau en papier et porte-le$$, $$haz un gorro de papel y póntelo$$),                                                    -- CREATION
  ('2026-10-12', $$something nobody else in your crew will find$$, $$un truc que personne d'autre de ton crew ne trouvera$$, $$algo que nadie más de tu crew va a encontrar$$),        -- FIND
  ('2026-10-13', $$fill the frame with one colour$$, $$remplis le cadre d'une seule couleur$$, $$llena el encuadre con un solo color$$),                                               -- DO
  ('2026-10-14', $$a door you've never opened$$, $$une porte que tu n'as jamais ouverte$$, $$una puerta que nunca has abierto$$),                                                       -- FIND
  ('2026-10-15', $$make something look bigger than it is$$, $$fais paraître un objet plus grand qu'il n'est$$, $$haz que algo parezca más grande de lo que es$$)                       -- DO
on conflict (date) do update set
  text    = excluded.text,
  text_fr = excluded.text_fr,
  text_es = excluded.text_es;

-- Expected: 62 rows touched.
-- select count(*) from prompts where date between '2026-08-15' and '2026-10-15';
