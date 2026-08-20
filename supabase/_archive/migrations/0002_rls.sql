-- SpotA, Row Level Security et RPCs d'acces
-- Principe: un joueur ne lit que les donnees de son propre groupe.
-- Le gate "ne pas voir les autres avant d'avoir poste" reste gere cote app en MVP.

alter table groups enable row level security;
alter table players enable row level security;
alter table prompts enable row level security;
alter table spots enable row level security;

-- players: lire sa propre ligne et celles de ses coequipiers, ecrire la sienne
create policy players_select_self_or_group on players
  for select to authenticated
  using (
    id = auth.uid()
    or (group_id is not null and group_id = (select p.group_id from players p where p.id = auth.uid()))
  );

create policy players_insert_self on players
  for insert to authenticated
  with check (id = auth.uid());

create policy players_update_self on players
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- groups: lire uniquement son propre groupe (creer/rejoindre passent par les RPCs)
create policy groups_select_member on groups
  for select to authenticated
  using (id = (select p.group_id from players p where p.id = auth.uid()));

-- prompts: tout joueur authentifie lit le prompt du jour
create policy prompts_select_all on prompts
  for select to authenticated
  using (true);

-- spots: lire les spots de son groupe, inserer les siens
create policy spots_select_group on spots
  for select to authenticated
  using (group_id = (select p.group_id from players p where p.id = auth.uid()));

create policy spots_insert_self on spots
  for insert to authenticated
  with check (
    player_id = auth.uid()
    and group_id = (select p.group_id from players p where p.id = auth.uid())
  );

-- RPC: creer un groupe (genere un invite_code) et y rattacher le joueur
create or replace function create_group(p_name text, p_display_name text)
returns groups
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text;
  v_group groups;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  -- invite_code unique, 6 caracteres
  loop
    v_code := upper(substr(translate(encode(gen_random_bytes(6), 'base64'), '+/=', 'xyz'), 1, 6));
    exit when not exists (select 1 from groups where invite_code = v_code);
  end loop;

  insert into groups (name, invite_code) values (p_name, v_code) returning * into v_group;

  insert into players (id, display_name, group_id)
  values (auth.uid(), p_display_name, v_group.id)
  on conflict (id) do update
    set display_name = excluded.display_name, group_id = excluded.group_id;

  return v_group;
end;
$$;

-- RPC: rejoindre un groupe existant via invite_code
create or replace function join_group(p_code text, p_display_name text)
returns groups
language plpgsql
security definer
set search_path = public
as $$
declare
  v_group groups;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  select * into v_group from groups where invite_code = upper(p_code);
  if v_group.id is null then
    raise exception 'invalid invite code';
  end if;

  insert into players (id, display_name, group_id)
  values (auth.uid(), p_display_name, v_group.id)
  on conflict (id) do update
    set display_name = excluded.display_name, group_id = excluded.group_id;

  return v_group;
end;
$$;

grant execute on function create_group(text, text) to authenticated;
grant execute on function join_group(text, text) to authenticated;
