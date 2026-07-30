-- SpotA, localisation d'un spot + favoris
-- location: libelle libre optionnel saisi a la review ("Add location").
-- favorites: marque-page PERSONNEL (chaque joueur voit ses propres favoris),
-- d'ou la table dediee (player_id, spot_id) et la RLS "own only".
alter table spots add column if not exists location text;

create table if not exists favorites (
  player_id uuid not null references players(id) on delete cascade,
  spot_id uuid not null references spots(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (player_id, spot_id)
);

alter table favorites enable row level security;

create policy favorites_select_own on favorites
  for select to authenticated
  using (player_id = auth.uid());

create policy favorites_insert_own on favorites
  for insert to authenticated
  with check (player_id = auth.uid());

create policy favorites_delete_own on favorites
  for delete to authenticated
  using (player_id = auth.uid());
