-- Fix: recursion infinie (Postgres 42P17) dans la policy SELECT de players.
-- players_select_self_or_group sous-requetait players DANS sa propre condition,
-- donc lire players / groups / spots (dont Today et le routage du splash)
-- declenchait une recursion et renvoyait un 500. Les RPC marchaient car
-- SECURITY DEFINER (bypass RLS).
-- Correctif standard Supabase: une fonction SECURITY DEFINER qui lit le group_id
-- du joueur courant en contournant la RLS, ce qui casse la recursion. On remplace
-- toutes les sous-requetes `(select group_id from players where id = auth.uid())`
-- par un appel a cette fonction.

create or replace function current_group_id()
returns uuid
language sql
security definer
stable
set search_path = public
as $$
  select group_id from players where id = auth.uid()
$$;

grant execute on function current_group_id() to authenticated;

-- players: se lire soi + ses coequipiers (plus de sous-requete recursive)
drop policy if exists players_select_self_or_group on players;
create policy players_select_self_or_group on players
  for select to authenticated
  using (
    id = auth.uid()
    or (group_id is not null and group_id = current_group_id())
  );

-- groups: lire uniquement son propre groupe
drop policy if exists groups_select_member on groups;
create policy groups_select_member on groups
  for select to authenticated
  using (id = current_group_id());

-- spots: lire les spots de son groupe
drop policy if exists spots_select_group on spots;
create policy spots_select_group on spots
  for select to authenticated
  using (group_id = current_group_id());

-- spots: inserer les siens (dans son groupe)
drop policy if exists spots_insert_self on spots;
create policy spots_insert_self on spots
  for insert to authenticated
  with check (
    player_id = auth.uid()
    and group_id = current_group_id()
  );
