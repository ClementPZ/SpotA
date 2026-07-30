-- SpotA, autoriser un joueur a supprimer SON spot
-- Utilise par le bouton "Reset my spot (demo)" de la crew page: permet de
-- rejouer la capture du jour pendant une demo (le fichier storage est deja
-- couvert par la policy spots_storage_delete de 0003).
create policy spots_delete_self on spots
  for delete to authenticated
  using (player_id = auth.uid());
