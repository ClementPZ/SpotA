-- Fix: create_group utilisait gen_random_bytes() (extension pgcrypto),
-- non activee sur la base -> erreur 42883 au Create account.
-- On genere le code d'invitation depuis gen_random_uuid() (natif Postgres),
-- plus aucune dependance a une extension.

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

  -- invite_code unique, 6 caracteres (hex majuscule issu d'un uuid aleatoire)
  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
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

grant execute on function create_group(text, text) to authenticated;
