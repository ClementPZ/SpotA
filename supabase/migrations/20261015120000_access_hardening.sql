-- Access hardening, security review of 15 Oct 2026.
--
-- 1. A spot could point at somebody else's file. spots_insert_self only
--    checked player_id, and spots_storage_select opens any object named by a
--    spot of my crew, me included. So a fresh account (anonymous sign-in is on)
--    could insert a spot whose photo_url is another player's path, guessable as
--    <uid>/<prompt_id>/<uid>_spot.jpg, and read that photo and its selfie.
--    Fixed twice: a spot may only name files under its author's own folder,
--    and a file is only served through a spot whose author uploaded it.
--
-- 2. Comments and reactions were accepted on any spot id, crew or not. A
--    blocked or unfriended player who kept a spot id could go on commenting.
--    Blocking deletes the friendship and accept_invite refuses a blocked pair,
--    so "the spot is in my crew and live" also means "nobody blocked anybody".
--
-- 3. players_update_self let a player rewrite every column of their row,
--    streak_count and invite_code included. Writes are narrowed to what the app
--    sends: id and display_name.

-- 1. Spots and their files.
ALTER POLICY "spots_insert_self" ON "public"."spots"
    WITH CHECK (
        "player_id" = "auth"."uid"()
        AND "split_part"("photo_url", '/', 1) = ("auth"."uid"())::"text"
        AND ("selfie_url" IS NULL OR "split_part"("selfie_url", '/', 1) = ("auth"."uid"())::"text")
    );

-- The uploader is the spot's author. Older files sit in a group folder, not
-- the author's, so the owner column is the test that holds for both.
ALTER POLICY "spots_storage_select" ON "storage"."objects"
    USING (
        "bucket_id" = 'spots'::"text"
        AND (
            "owner" = "auth"."uid"()
            OR EXISTS (
                SELECT 1 FROM "public"."spots" "s"
                 WHERE "s"."player_id" IN (SELECT "public"."crew_ids"())
                   AND NOT "s"."archived"
                   AND "s"."player_id" = "objects"."owner"
                   AND ("s"."photo_url" = "objects"."name" OR "s"."selfie_url" = "objects"."name")
            )
        )
    );

-- 2. Comments and reactions, only on a live spot of my crew.
ALTER POLICY "comments_insert_own" ON "public"."comments"
    WITH CHECK (
        "author_id" = "auth"."uid"()
        AND EXISTS (
            SELECT 1 FROM "public"."spots" "s"
             WHERE "s"."id" = "comments"."spot_id"
               AND "s"."player_id" IN (SELECT "public"."crew_ids"())
               AND NOT "s"."archived"
        )
    );

ALTER POLICY "comments_update_own" ON "public"."comments"
    WITH CHECK (
        "author_id" = "auth"."uid"()
        AND EXISTS (
            SELECT 1 FROM "public"."spots" "s"
             WHERE "s"."id" = "comments"."spot_id"
               AND "s"."player_id" IN (SELECT "public"."crew_ids"())
               AND NOT "s"."archived"
        )
    );

ALTER POLICY "reactions_insert_own" ON "public"."reactions"
    WITH CHECK (
        "voter_id" = "auth"."uid"()
        AND EXISTS (
            SELECT 1 FROM "public"."spots" "s"
             WHERE "s"."id" = "reactions"."spot_id"
               AND "s"."player_id" IN (SELECT "public"."crew_ids"())
               AND NOT "s"."archived"
        )
    );

ALTER POLICY "reactions_update_own" ON "public"."reactions"
    WITH CHECK (
        "voter_id" = "auth"."uid"()
        AND EXISTS (
            SELECT 1 FROM "public"."spots" "s"
             WHERE "s"."id" = "reactions"."spot_id"
               AND "s"."player_id" IN (SELECT "public"."crew_ids"())
               AND NOT "s"."archived"
        )
    );

-- 3. Players write their name, nothing else. The register screen upserts
--    {id, display_name}, which PostgREST turns into an insert that updates
--    both columns on conflict, so both stay writable. RLS still pins id.
REVOKE INSERT, UPDATE ON TABLE "public"."players" FROM "anon", "authenticated";
GRANT INSERT ("id", "display_name") ON TABLE "public"."players" TO "authenticated";
GRANT UPDATE ("id", "display_name") ON TABLE "public"."players" TO "authenticated";
