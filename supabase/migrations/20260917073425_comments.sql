-- Comments, V2 session 9, 17 Sep 2026. One comment per player per spot, the
-- same shape as reactions: a composite primary key on (spot_id, author_id)
-- instead of a surrogate id, so a second post from the same player is an
-- upsert that overwrites the text rather than a new row. The unique pair the
-- brief asks for IS that primary key, same as favorites_pkey below it.
--
-- Full feed moderation stays out of MVP scope (SPEC.md section 11) for cost.
-- What ships instead is a wordlist check, English, French and Spanish, run
-- both client side (lib/comment_filter.dart) and here as a CHECK constraint,
-- so a row inserted or updated outside the app is still refused. The two
-- lists are kept in sync by hand, the same way kReactionEmoji in config.dart
-- and reactions_emoji_check are two copies of one list.

CREATE OR REPLACE FUNCTION "public"."contains_blocked_word"("p_text" "text") RETURNS boolean
    LANGUAGE "sql" IMMUTABLE
    AS $$
  -- translate() strips the same accents lib/comment_filter.dart strips
  -- client side, so "enculé" is caught by the plain "encule" entry below on
  -- both sides. \m is the POSIX ARE word-start escape: a word has to START
  -- with an entry, not merely contain one, so "classy" never trips on "ass"
  -- mid-word while "fucking" still trips on "fuck".
  select translate(lower("p_text"), 'àâäçéèêëîïôöùûüñ', 'aaaceeeiioouuun') ~* ('\m(' || array_to_string(ARRAY[
    -- English
    'fuck', 'shit', 'bitch', 'asshole', 'cunt', 'nigger', 'faggot', 'whore',
    -- French
    'connard', 'connasse', 'pute', 'salope', 'encule', 'enfoire', 'pd',
    -- Spanish
    'puta', 'mierda', 'pendejo', 'maricon', 'gilipollas', 'zorra'
  ], '|') || ')')
$$;

ALTER FUNCTION "public"."contains_blocked_word"("p_text" "text") OWNER TO "postgres";

CREATE TABLE IF NOT EXISTS "public"."comments" (
    "spot_id" "uuid" NOT NULL,
    "author_id" "uuid" NOT NULL,
    "text" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "comments_text_length_check" CHECK ((char_length("text") > 0) AND (char_length("text") <= 120)),
    CONSTRAINT "comments_text_clean_check" CHECK ((NOT "public"."contains_blocked_word"("text")))
);

ALTER TABLE "public"."comments" OWNER TO "postgres";

ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_pkey" PRIMARY KEY ("spot_id", "author_id");

ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_author_id_fkey" FOREIGN KEY ("author_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;

ALTER TABLE "public"."comments" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "comments_select_group" ON "public"."comments" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE ("s"."group_id" = "public"."current_group_id"()))));

CREATE POLICY "comments_insert_own" ON "public"."comments" FOR INSERT TO "authenticated" WITH CHECK (("author_id" = "auth"."uid"()));

-- Needed for the upsert-overwrite behaviour: a second post on conflict runs
-- an actual UPDATE, not a delete-then-insert like the favorites toggle does.
CREATE POLICY "comments_update_own" ON "public"."comments" FOR UPDATE TO "authenticated" USING (("author_id" = "auth"."uid"())) WITH CHECK (("author_id" = "auth"."uid"()));

-- Author-only delete, no crew-wide moderation control: this is a small
-- closed friend circle, SPEC.md section 4.
CREATE POLICY "comments_delete_own" ON "public"."comments" FOR DELETE TO "authenticated" USING (("author_id" = "auth"."uid"()));

GRANT ALL ON TABLE "public"."comments" TO "anon";
GRANT ALL ON TABLE "public"."comments" TO "authenticated";
GRANT ALL ON TABLE "public"."comments" TO "service_role";

GRANT ALL ON FUNCTION "public"."contains_blocked_word"("p_text" "text") TO "anon";
GRANT ALL ON FUNCTION "public"."contains_blocked_word"("p_text" "text") TO "authenticated";
GRANT ALL ON FUNCTION "public"."contains_blocked_word"("p_text" "text") TO "service_role";
