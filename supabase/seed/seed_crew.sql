-- SpotA, seed de la crew de demo
-- Cree (ou renomme) "Clément's crew" avec un invite_code deterministe, pour que
-- l'ecran d'accueil puisse proposer de la rejoindre en un tap, sans saisie de
-- code (on simule l'arrivee depuis le lien d'invitation de Clement).
-- Le code doit rester aligne avec demoCrewInviteCode dans lib/config.dart.
insert into groups (name, invite_code)
values ('Clément''s crew', 'C7B9C6')
on conflict (invite_code) do update set name = excluded.name;
