-- SpotA, FIX de la recursion infinie RLS (42P17)
-- Symptome: tout SELECT authentifie sur players / groups / spots renvoyait
--   {"code":"42P17","message":"infinite recursion detected in policy for relation \"players\""}
--   ce qui cassait Today (le check spots), le feed, et le routage du splash.
-- Cause: les policies SELECT lisaient la table players via un sous-select
--   (select group_id from players where id = auth.uid()), ce qui re-declenchait
--   la policy de players en boucle.
-- Solution: une fonction SECURITY DEFINER lit le group_id du joueur courant
--   SANS passer par la RLS (elle s'execute avec les droits du proprietaire,
--   qui bypasse la RLS), et les policies l'appellent au lieu du sous-select.

create or replace function public.current_group_id()
returns uuid
language sql
security definer
stable
set search_path = public
as $$
  select group_id from public.players where id = auth.uid();
$$;

grant execute on function public.current_group_id() to authenticated;

-- players: lire sa propre ligne, ou une ligne du meme groupe (via la fonction)
drop policy if exists players_select_self_or_group on players;
create policy players_select_self_or_group on players
  for select to authenticated
  using (
    id = auth.uid()
    or (group_id is not null and group_id = public.current_group_id())
  );

-- groups: lire uniquement son propre groupe
drop policy if exists groups_select_member on groups;
create policy groups_select_member on groups
  for select to authenticated
  using (id = public.current_group_id());

-- spots: lire les spots de son groupe
drop policy if exists spots_select_group on spots;
create policy spots_select_group on spots
  for select to authenticated
  using (group_id = public.current_group_id());

-- spots: inserer les siens
drop policy if exists spots_insert_self on spots;
create policy spots_insert_self on spots
  for insert to authenticated
  with check (
    player_id = auth.uid()
    and group_id = public.current_group_id()
  );
