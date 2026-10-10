-- The hidden slay sweep, 10 Oct 2026. A thumb dragged over the five reaction
-- choices from the lowest to the top one drops the slay reaction and unlocks a
-- big SLAY stamp on the spot, for the whole crew, like TOP SPOT and 1ST SPOT.
-- The flag rides on the reaction row of the player who made the move, so the
-- stamp goes if they take their slay back. Additive: every row already there
-- reads false, and a build that does not know the column never touches it.
-- An upsert over an existing slay row is an UPDATE, which no policy allowed,
-- so a player may now update their own reactions.

ALTER TABLE "public"."reactions"
    ADD COLUMN "swept" boolean NOT NULL DEFAULT false;

CREATE POLICY "reactions_update_own" ON "public"."reactions" FOR UPDATE TO "authenticated" USING (("voter_id" = "auth"."uid"())) WITH CHECK (("voter_id" = "auth"."uid"()));
