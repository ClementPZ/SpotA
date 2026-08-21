-- SpotA, scope the spots bucket to the player's own crew, 21 Aug 2026.
--
-- The baseline shipped `spots_storage_select` as `bucket_id = 'spots'` with no
-- path condition, so every authenticated caller could list the bucket and sign
-- a URL for any object in it. Postgres was already sealed, `spots_select_group`
-- and friends all read through `current_group_id()`, so the leak was in the one
-- place the row policies do not reach: the files themselves.
--
-- With a single crew this is not theoretical. Two live cases today:
--   - register.dart signs in anonymously BEFORE calling join_group, so a
--     session that never joined anything could still read every photo.
--   - removing a player is a manual `update players set group_id = null`
--     (TESTFLIGHT.md). That cut their rows and left their files readable.
--
-- The client writes `{group_id}/{prompt_id or freestyle-ts}/{player_id}_spot.jpg`
-- into the bucket (capture.dart, _finish). The first folder is the crew, which
-- is what makes this a one-line condition rather than a join. `foldername()`
-- returns the segments as an array, `[1]` is that first folder.
--
-- current_group_id() returns null for a player in no crew, and null fails the
-- comparison, which is the intended answer: no crew, no files.
--
-- ALTER rather than DROP and CREATE. The policies exist in the baseline, so a
-- rename or a drift makes this migration fail loudly instead of quietly
-- recreating a policy under different assumptions.
--
-- Two policies only. `spots_storage_update` and `spots_storage_delete` already
-- gate on `owner = auth.uid()`, which is correct on its own terms: you may
-- only ever touch your own file, crew or no crew.
--
-- One limit worth knowing: signed URLs already handed out stay valid until
-- they expire, one hour (feed.dart). This closes the door, it does not recall
-- the keys already lent.

alter policy "spots_storage_select" on storage.objects
  using (
    bucket_id = 'spots'
    and (storage.foldername(name))[1] = public.current_group_id()::text
  );

alter policy "spots_storage_insert" on storage.objects
  with check (
    bucket_id = 'spots'
    and owner = auth.uid()
    and (storage.foldername(name))[1] = public.current_group_id()::text
  );
