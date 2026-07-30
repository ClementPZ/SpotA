# SpotA, spécification MVP

## 1. Concept
Jeu social quotidien. Chaque jour, un défi unique: "Aujourd'hui: repère un ___". Le joueur trouve la cible dans le monde réel, capture une preuve photo, la poste dans son groupe de potes. Mécanique de révélation: il ne voit les spots des autres qu'après avoir posté le sien.

Audience: ados et jeunes adultes, âge minimum 13+.
Principe directeur: extrêmement lean. 3 écrans + un onboarding minimal.

## 2. La boucle
Ouvrir l'app, voir le prompt du jour, aller trouver la cible, capturer (arrière = cible, avant = selfie), submit, le feed du groupe se débloque, voir les spots des potes, streak +1.

## 3. Mécanique clé: feed gated
Le joueur ne voit les spots des autres qu'après avoir posté le sien pour le prompt du jour. C'est le moteur d'engagement quotidien (levier BeReal). Gratuit à coder, appliqué côté app.

## 4. Écrans

### Onboarding (one-time)
- Auth anonyme Supabase, pas de compte, pas d'email.
- Saisie d'un pseudo (display_name).
- Age gate auto-déclaré: confirmation 13+.
- Créer un groupe (génère un invite_code) OU rejoindre via un invite_code.

### Écran 1, Aujourd'hui
- Affiche le prompt du jour en grand.
- Deux états:
  - Pas encore fait: CTA "Spotter".
  - Fait: affiche ton spot et débloque l'accès au feed.

### Écran 2, Capture (flow)
- Étape 1: caméra arrière, photo de la cible (obligatoire).
- Étape 2: bascule caméra avant, selfie.
- Composite des deux en une seule image côté client.
- Preview, puis submit.
- Capture in-session uniquement, pas d'import galerie.
- Géotag optionnel.

### Écran 3, Feed du jour
- Grille des spots du groupe pour le prompt du jour.
- Streak affiché ici.
- Pas de commentaires ni réactions en v0.

## 5. Modèle de données (Supabase Postgres)

Schéma esquissé, à affiner (notamment les politiques RLS).

```sql
-- groups
create table groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique,
  created_at timestamptz not null default now()
);

-- players, 1 par device via auth anonyme
create table players (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  group_id uuid references groups(id) on delete set null,
  streak_count int not null default 0,
  created_at timestamptz not null default now()
);

-- prompts, 1 ligne par jour, remplie a la main
create table prompts (
  id uuid primary key default gen_random_uuid(),
  date date not null unique,
  text text not null
);

-- spots
create table spots (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references players(id) on delete cascade,
  group_id uuid not null references groups(id) on delete cascade,
  prompt_id uuid not null references prompts(id) on delete cascade,
  photo_url text not null,
  created_at timestamptz not null default now(),
  unique (player_id, prompt_id) -- un seul spot par joueur par jour
);
```

Notes:
- `unique (player_id, prompt_id)`: un seul spot par joueur par jour.
- Storage: bucket privé `spots`, URLs signées. Pas de bucket public (contexte mineurs).
- RLS à écrire avec soin: un joueur lit uniquement les spots de son propre groupe. Le gate (ne pas voir les autres avant d'avoir posté) est géré côté app en MVP, idéalement renforcé côté serveur ensuite.

## 6. Prompts
- Une ligne par date dans la table `prompts`, remplie à la main.
- Pas de moteur de génération en v0.
- Le design des prompts est le vrai produit. Un bon prompt n'est ni trivial ni impossible: "repère une porte jaune", "repère quelqu'un qui lit un livre papier". À traiter comme un thread à part.

## 7. Distribution

### Cible
App Store + Google Play à terme.

### Phase de démarrage = test, pas publication publique
- Android: `flutter build apk`, APK sideload pour test interne. Gratuit, immédiat.
- iOS: TestFlight. Compte Apple Developer 99$/an. Test interne sans review, test externe avec beta review légère. Build IPA nécessite un Mac.
- Google Play, compte perso neuf (créé après le 13/11/2023): test fermé obligatoire, minimum 12 testeurs opt-in, 14 jours consécutifs, avant de pouvoir demander l'accès production. Donc pas de publication production immédiate sur ce type de compte.

### Gate "store-ready" avant toute soumission publique
Modèle groupe fermé = tier UGC léger (interaction 1:1 ou privée), pas la modération d'un feed public. Minimum requis:
- Bloquer un utilisateur.
- Signaler un contenu ou un utilisateur.
- Politique de confidentialité publiée.
- CGU publiées.
- Age gate (13+).

Point sérieux non négociable, la dimension mineurs. App photo visant des 13+, le contenu d'endangerment n'est jamais permis. Vérifier le texte courant des deux stores avant soumission. En France, pas de vérification d'âge dure requise en l'état (déclaratif + contrôle parental côté store), mais le duty of care reste entier.

## 8. Go-live checklist (publication stores)
Étapes pour passer de l'app qui tourne à l'app publiée sur App Store + Google Play. Le build ne change pas, c'est du non-code. Coût: Apple Developer 99$/an, Google Play 25$ une fois.

Ordre conseillé:

1. Comptes développeur
   - Compte Apple Developer (99$/an). Build et upload de l'IPA nécessitent un Mac.
   - Compte Google Play Developer (25$ une fois). Compte perso: prévoir le test fermé obligatoire (étape 4).

2. Safety minimum dans l'app (requis pour passer la review d'une app photo sociale 13+)
   - Bloquer un utilisateur.
   - Signaler un contenu ou un utilisateur.
   - Age gate auto-déclaré 13+ (déjà dans l'onboarding).
   - Liens vers privacy policy et CGU accessibles depuis l'app.

3. Documents légaux hébergés
   - Politique de confidentialité publiée à une URL publique (par exemple sur la landing).
   - CGU publiées à une URL publique.
   - Générables avec un outil, à relire avant publication.

4. Test fermé Google (compte perso neuf)
   - Test fermé, minimum 12 testeurs opt-in, 14 jours consécutifs, avant de pouvoir demander l'accès production.
   - À lancer tôt, c'est le chemin critique le plus long.

5. Assets de listing
   - Icône, captures d'écran par format, description, catégorie, classification 13+.
   - Apple: privacy nutrition labels. Google: formulaire Data Safety.

6. Soumission et review
   - iOS: TestFlight d'abord (test interne sans review), puis soumission App Store (full review, peut être rejetée, prévoir des allers-retours).
   - Android: promotion du test fermé vers production une fois les 14 jours faits.

Rappel sérieux: dimension mineurs (13+), le contenu d'endangerment n'est jamais permis, vérifier le texte courant des deux stores avant soumission.

## 9. Hors scope MVP (explicite)
Push, prompts sponsorisés et partenariats, commune et feed local, niveaux et difficulté progressive, communauté globale, matching, commentaires et réactions, modération complète de feed public.

## 10. Ordre de build suggéré (démarrage)
1. Scaffold projet Flutter.
2. Projet Supabase: tables, bucket Storage privé, auth anonyme activée, RLS de base.
3. Onboarding: auth anonyme, pseudo, age gate 13+, créer ou rejoindre un groupe via invite_code.
4. Écran Aujourd'hui: fetch du prompt du jour, deux états.
5. Flow Capture: séquentiel arrière puis avant, composite, upload Storage, insert spot.
6. Feed du jour: gated, spots du groupe pour le prompt, streak.

## 11. Risques connus
- Rétention: les apps photo quotidien social ont un mode d'échec connu, la nouveauté s'épuise et ça devient une corvée. À valider, ce n'est pas le build.
- Cold start: sans communauté jour 1, le groupe de potes EST la boucle. Tout dépend de l'invite.
- Le design des prompts porte plus de valeur que le build lui-même.
