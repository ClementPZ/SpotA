-- A player may take their own red flag back, 11 Oct 2026. Same rule as
-- reactions: delete is the flagger's alone.

CREATE POLICY "spot_flags_delete_own" ON "public"."spot_flags" FOR DELETE TO "authenticated" USING (("flagger_id" = "auth"."uid"()));
