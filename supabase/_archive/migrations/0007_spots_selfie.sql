-- SpotA, stocker le selfie separement de la photo du spot
-- La member page (maquettes "Sammy's spot" / "Sammy's selfy") permute les deux
-- photos au tap: il faut donc les garder separees, et non fusionnees en une
-- seule image comme avant.
-- photo_url = la cible ({group}/{prompt}/{player}_spot.jpg)
-- selfie_url = le selfie, optionnel ({group}/{prompt}/{player}_selfie.jpg)
alter table spots add column if not exists selfie_url text;
