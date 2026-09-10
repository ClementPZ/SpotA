-- Reactions replace both the upvote (best spot of the day) and peer
-- validation (does this match the prompt). Emoji session, 10 Sep 2026:
-- a player can react with any number of the three emoji on the same spot,
-- one row per (spot, voter, emoji), and the top spot is the one with the
-- most DISTINCT people reacting, not the most reactions.

DROP FUNCTION IF EXISTS "public"."set_upvote"("p_spot_id" "uuid");

DROP TABLE IF EXISTS "public"."upvotes";

DROP TABLE IF EXISTS "public"."validations";

CREATE TABLE IF NOT EXISTS "public"."reactions" (
    "spot_id" "uuid" NOT NULL,
    "voter_id" "uuid" NOT NULL,
    "emoji" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "reactions_emoji_check" CHECK (("emoji" = ANY (ARRAY['🔥'::"text", '😍'::"text", '😂'::"text"])))
);

ALTER TABLE "public"."reactions" OWNER TO "postgres";

ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_pkey" PRIMARY KEY ("spot_id", "voter_id", "emoji");

ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."reactions"
    ADD CONSTRAINT "reactions_voter_id_fkey" FOREIGN KEY ("voter_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;

ALTER TABLE "public"."reactions" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "reactions_delete_own" ON "public"."reactions" FOR DELETE TO "authenticated" USING (("voter_id" = "auth"."uid"()));

CREATE POLICY "reactions_insert_own" ON "public"."reactions" FOR INSERT TO "authenticated" WITH CHECK (("voter_id" = "auth"."uid"()));

CREATE POLICY "reactions_select_group" ON "public"."reactions" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE ("s"."group_id" = "public"."current_group_id"()))));

GRANT ALL ON TABLE "public"."reactions" TO "anon";
GRANT ALL ON TABLE "public"."reactions" TO "authenticated";
GRANT ALL ON TABLE "public"."reactions" TO "service_role";
