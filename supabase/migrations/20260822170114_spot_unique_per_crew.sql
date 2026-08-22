-- SpotA, one spot per player per dare per CREW, 22 Aug 2026.
--
-- The baseline carries `spots_player_id_prompt_id_key unique (player_id,
-- prompt_id)`, written when there was one crew and that pair was the whole
-- truth. With a second crew it is wrong: a player answering today's dare in
-- crew B collides with the row they already posted in crew A.
--
-- The failure is expensive and late. capture.dart uploads both photos first
-- and inserts last (_finish), so the player shoots the target, shoots
-- themselves, waits out two uploads, and only then reads a duplicate key
-- error. Both files stay in the bucket, orphaned.
--
-- Widening can never fail on existing data: a pair that was unique stays
-- unique once a third column is added.
--
-- Free spots are untouched. They carry a null prompt_id, and Postgres counts
-- nulls as distinct in a unique constraint, so neither the old shape nor the
-- new one ever bit them. That is the same reason the free spot already
-- crosses crews with nothing to build.
--
-- DROP then ADD, because Postgres cannot widen a unique constraint in place.
-- The drop carries no `if exists` on purpose: a base where this was already
-- renamed fails loudly here rather than quietly keeping only the new one.
--
-- The name changes with the shape. A constraint called
-- spots_player_id_prompt_id_key holding three columns would lie in every
-- error it ever raises.

alter table public.spots
  drop constraint spots_player_id_prompt_id_key;

alter table public.spots
  add constraint spots_player_id_prompt_id_group_id_key
    unique (player_id, prompt_id, group_id);
