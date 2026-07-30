// Config Supabase, SpotA
// La publishable key est safe cote client (elle ship dans le binaire de l'app).
// Ne jamais mettre ici la service_role key ni le mot de passe DB.

const String supabaseUrl = 'https://drirmimfzehlmsgeryys.supabase.co';
const String supabasePublishableKey =
    'sb_publishable_QvyRspSOsRZWpYSGI-U5Zw_8Nz-W9HP';

// Demo: la crew de Clement est seedee (supabase/seed/seed_crew.sql).
// L'ecran d'accueil propose de la rejoindre en un tap, sans saisie de code
// (on simule l'arrivee depuis le lien d'invitation de Clement).
// Ces deux valeurs doivent rester alignees avec le seed.
const String demoCrewName = "Clément's crew";
const String demoCrewInviteCode = 'C7B9C6';

// Validation par les pairs: nombre de votes necessaires pour qu'un spot soit
// considere valide par la communaute. A 1 pour demarrer (communaute petite,
// il faut que ca puisse arriver), a monter a la main quand il y aura du monde.
const int kValidationThreshold = 1;
