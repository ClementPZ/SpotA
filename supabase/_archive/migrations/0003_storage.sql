-- SpotA, stockage des photos de spots
-- Bucket prive, acces via URLs signees uniquement (contexte mineurs).
-- Convention de chemin cote client: spots/{group_id}/{prompt_id}/{player_id}.jpg

insert into storage.buckets (id, name, public)
values ('spots', 'spots', false)
on conflict (id) do nothing;

-- upload: un joueur authentifie ecrit ses propres fichiers
create policy spots_storage_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'spots' and owner = auth.uid());

-- lecture: authentifie uniquement (bucket prive, on sert des URLs signees)
create policy spots_storage_select on storage.objects
  for select to authenticated
  using (bucket_id = 'spots');

-- gestion de ses propres fichiers
create policy spots_storage_update on storage.objects
  for update to authenticated
  using (bucket_id = 'spots' and owner = auth.uid());

create policy spots_storage_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'spots' and owner = auth.uid());
