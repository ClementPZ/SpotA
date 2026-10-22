-- Reactions on comments, build 24, Clement's call 21 Oct 2026. Any emoji, one
-- per player per comment: a new pick replaces the old one, so the primary key
-- is the pair and a second reaction is an upsert. Not counted anywhere else,
-- the top spot reads the spot reactions alone (lib/rankings.dart). No push.
--
-- The emoji is free, the picker offers every emoji, so the check only bounds
-- its length: one emoji with its skin tone and joiners fits well inside 32.
--
-- Access mirrors the comments: read on a live spot of my crew, write my own
-- row only, and only on a comment of a live spot of my crew. A comment that
-- goes takes its reactions with it.

CREATE TABLE IF NOT EXISTS "public"."comment_reactions" (
    "comment_id" "uuid" NOT NULL,
    "voter_id" "uuid" NOT NULL,
    "emoji" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "comment_reactions_emoji_check" CHECK ((char_length("emoji") > 0) AND (char_length("emoji") <= 32))
);

ALTER TABLE "public"."comment_reactions" OWNER TO "postgres";

ALTER TABLE ONLY "public"."comment_reactions"
    ADD CONSTRAINT "comment_reactions_pkey" PRIMARY KEY ("comment_id", "voter_id");

ALTER TABLE ONLY "public"."comment_reactions"
    ADD CONSTRAINT "comment_reactions_comment_id_fkey" FOREIGN KEY ("comment_id") REFERENCES "public"."comments"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."comment_reactions"
    ADD CONSTRAINT "comment_reactions_voter_id_fkey" FOREIGN KEY ("voter_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;

ALTER TABLE "public"."comment_reactions" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "comment_reactions_select_crew" ON "public"."comment_reactions" FOR SELECT TO "authenticated" USING ((
    "comment_id" IN (
        SELECT "c"."id"
          FROM "public"."comments" "c"
          JOIN "public"."spots" "s" ON "s"."id" = "c"."spot_id"
         WHERE "s"."player_id" IN (SELECT "public"."crew_ids"())
           AND NOT "s"."archived"
    )
));

CREATE POLICY "comment_reactions_insert_own" ON "public"."comment_reactions" FOR INSERT TO "authenticated" WITH CHECK ((
    "voter_id" = "auth"."uid"()
    AND EXISTS (
        SELECT 1
          FROM "public"."comments" "c"
          JOIN "public"."spots" "s" ON "s"."id" = "c"."spot_id"
         WHERE "c"."id" = "comment_reactions"."comment_id"
           AND "s"."player_id" IN (SELECT "public"."crew_ids"())
           AND NOT "s"."archived"
    )
));

-- The upsert of a new pick runs an UPDATE on conflict.
CREATE POLICY "comment_reactions_update_own" ON "public"."comment_reactions" FOR UPDATE TO "authenticated" USING (("voter_id" = "auth"."uid"())) WITH CHECK ((
    "voter_id" = "auth"."uid"()
    AND EXISTS (
        SELECT 1
          FROM "public"."comments" "c"
          JOIN "public"."spots" "s" ON "s"."id" = "c"."spot_id"
         WHERE "c"."id" = "comment_reactions"."comment_id"
           AND "s"."player_id" IN (SELECT "public"."crew_ids"())
           AND NOT "s"."archived"
    )
));

CREATE POLICY "comment_reactions_delete_own" ON "public"."comment_reactions" FOR DELETE TO "authenticated" USING (("voter_id" = "auth"."uid"()));

GRANT ALL ON TABLE "public"."comment_reactions" TO "authenticated";
GRANT ALL ON TABLE "public"."comment_reactions" TO "service_role";

-- Live like the comments: the spot page hears a reaction as it lands.
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."comment_reactions";
