-- SpotA, the friend graph replaces the crew, V2 block B session B2, 11 Oct 2026.
--
-- The crew was a group object a player belonged to, read by six policies
-- through current_group_id(). It goes. A player now has friends, one row per
-- accepted pair, and a player's crew is themselves plus those friends. Nothing
-- is a group any more, so there is nothing to choose, to browse or to leave.
-- The reasoning is in V2.md, "The social model".
--
-- What this keeps, read off the live base on 10 Oct before writing it:
--   * Every player, spot, reaction and comment. Nothing is deleted.
--   * The two live crews become friendships, every member with every other
--     member of their own crew (12 and 2 people, far under the cap of 15).
--   * Every file in the `spots` bucket stays where it is. Files are NOT moved
--     to a new folder. The storage policy used to be a one line condition on
--     the first folder being the crew, it becomes a join on the spots table,
--     which reads the old `{group_id}/...` paths and the new `{player_id}/...`
--     ones with the same rule. New uploads go under the player's own folder.
--
-- What it does to the data:
--   * 18 player and dare pairs exist twice, all of them the author's, posted
--     when he tested two crews on the same day. The single `(player_id,
--     prompt_id)` key the model needs cannot hold both, so the copy outside the
--     player's current crew is flagged `archived` and hidden by the policies.
--     The row, its photos, its reactions and its comments all stay on disk.
--   * A spot posted in a crew the player has since left becomes visible to
--     their current friends, because the audience is recomputed on read
--     (V2.md arbitration 8).
--
-- Builds up to 10 call join_group and write `{group_id}/...` paths, and stop
-- working the moment this is applied. Testers must install build 11.
--
-- Every new function is SECURITY DEFINER with a pinned search_path, for the
-- reason 0005 in the archive spells out: a policy that reads the table it
-- guards recurses (42P17), so the reads go through a function that does not.

-- 1. The edges. One row per pair, stored once, the smaller id first, so the
--    pair (a, b) and the pair (b, a) can never both exist.

CREATE TABLE "public"."friendships" (
    "player_a" "uuid" NOT NULL,
    "player_b" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "friendships_pkey" PRIMARY KEY ("player_a", "player_b"),
    CONSTRAINT "friendships_ordered_check" CHECK (("player_a" < "player_b")),
    CONSTRAINT "friendships_player_a_fkey" FOREIGN KEY ("player_a") REFERENCES "public"."players"("id") ON DELETE CASCADE,
    CONSTRAINT "friendships_player_b_fkey" FOREIGN KEY ("player_b") REFERENCES "public"."players"("id") ON DELETE CASCADE
);

ALTER TABLE "public"."friendships" OWNER TO "postgres";

CREATE INDEX "friendships_player_b_idx" ON "public"."friendships" USING "btree" ("player_b");

-- 2. Each player's own invite code. The link a player shares carries it, and
--    whoever opens it becomes that player's friend. The default is volatile, so
--    Postgres evaluates it once per existing row and every current player gets
--    a distinct code.

ALTER TABLE "public"."players"
    ADD COLUMN "invite_code" "text"
        DEFAULT "upper"("substr"("replace"(("gen_random_uuid"())::"text", '-'::"text", ''::"text"), 1, 8)) NOT NULL;

ALTER TABLE ONLY "public"."players"
    ADD CONSTRAINT "players_invite_code_key" UNIQUE ("invite_code");

-- 3. The crew of the caller: themselves and everyone they are friends with.

CREATE OR REPLACE FUNCTION "public"."crew_ids"() RETURNS SETOF "uuid"
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select auth.uid() where auth.uid() is not null
  union
  select player_b from public.friendships where player_a = auth.uid()
  union
  select player_a from public.friendships where player_b = auth.uid();
$$;

ALTER FUNCTION "public"."crew_ids"() OWNER TO "postgres";

-- 4. The two live crews become friendships.

INSERT INTO "public"."friendships" ("player_a", "player_b")
SELECT "a"."id", "b"."id"
  FROM "public"."players" "a"
  JOIN "public"."players" "b"
    ON "a"."group_id" = "b"."group_id" AND "a"."id" < "b"."id"
ON CONFLICT DO NOTHING;

-- The cap is fifteen friends (V2.md arbitration 6). A crew of sixteen or more
-- would breach it on day one, so refuse loudly rather than convert half.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM (
      SELECT "player_a" AS "p" FROM "public"."friendships"
      UNION ALL
      SELECT "player_b" FROM "public"."friendships"
    ) "e" GROUP BY "p" HAVING count(*) > 15
  ) THEN
    RAISE EXCEPTION 'a converted crew is larger than the friend cap of 15';
  END IF;
END $$;

-- 5. One spot per player per dare. Two copies cannot both stay live, so the one
--    outside the player's current crew is archived: kept, hidden. Where no copy
--    sits in the current crew, the most recent one stays live.

ALTER TABLE "public"."spots"
    ADD COLUMN "archived" boolean DEFAULT false NOT NULL;

WITH "ranked" AS (
  SELECT "s"."id",
         row_number() OVER (
           PARTITION BY "s"."player_id", "s"."prompt_id"
           ORDER BY ("s"."group_id" = "p"."group_id") DESC NULLS LAST,
                    "s"."created_at" DESC
         ) AS "rn"
    FROM "public"."spots" "s"
    JOIN "public"."players" "p" ON "p"."id" = "s"."player_id"
   WHERE "s"."prompt_id" IS NOT NULL
)
UPDATE "public"."spots" SET "archived" = true
  FROM "ranked"
 WHERE "spots"."id" = "ranked"."id" AND "ranked"."rn" > 1;

-- 6. Drop everything that reads the crew, policies first, then the columns,
--    then the table and the three functions.

-- The red flag of 11 Oct (20261011120000, 20261011130000) goes with the crew:
-- its policies read current_group_id(), and the report of the next migration
-- replaces it. Clement's call, 11 Oct.
DROP TABLE "public"."spot_flags";

DROP POLICY "players_select_self_or_group" ON "public"."players";
DROP POLICY "spots_insert_self" ON "public"."spots";
DROP POLICY "spots_select_group" ON "public"."spots";
DROP POLICY "reactions_select_group" ON "public"."reactions";
DROP POLICY "comments_select_group" ON "public"."comments";
DROP POLICY "spots_storage_select" ON "storage"."objects";
DROP POLICY "spots_storage_insert" ON "storage"."objects";

ALTER TABLE "public"."spots" DROP COLUMN "group_id";
ALTER TABLE "public"."players" DROP COLUMN "group_id";

DROP FUNCTION "public"."create_group"("p_name" "text", "p_display_name" "text");
DROP FUNCTION "public"."join_group"("p_code" "text", "p_display_name" "text");

DROP TABLE "public"."groups";

DROP FUNCTION "public"."current_group_id"();

-- The key the crew had widened to three columns narrows back to two, and only
-- bites on live rows so the archived copies can sit beside the kept one. Free
-- spots carry a null prompt_id and Postgres counts nulls as distinct, so they
-- were never held by it, as before.
CREATE UNIQUE INDEX "spots_player_prompt_live_key" ON "public"."spots" USING "btree" ("player_id", "prompt_id") WHERE (NOT "archived");

CREATE INDEX "spots_player_created_idx" ON "public"."spots" USING "btree" ("player_id", "created_at" DESC);

-- 7. The policies again, reading the friend graph.

CREATE POLICY "players_select_crew" ON "public"."players" FOR SELECT TO "authenticated" USING (("id" IN ( SELECT "public"."crew_ids"() AS "crew_ids")));

CREATE POLICY "spots_select_crew" ON "public"."spots" FOR SELECT TO "authenticated" USING ((("player_id" IN ( SELECT "public"."crew_ids"() AS "crew_ids")) AND (NOT "archived")));

CREATE POLICY "spots_insert_self" ON "public"."spots" FOR INSERT TO "authenticated" WITH CHECK (("player_id" = "auth"."uid"()));

CREATE POLICY "reactions_select_crew" ON "public"."reactions" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE (("s"."player_id" IN ( SELECT "public"."crew_ids"() AS "crew_ids")) AND (NOT "s"."archived")))));

CREATE POLICY "comments_select_crew" ON "public"."comments" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE (("s"."player_id" IN ( SELECT "public"."crew_ids"() AS "crew_ids")) AND (NOT "s"."archived")))));

ALTER TABLE "public"."friendships" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "friendships_select_own" ON "public"."friendships" FOR SELECT TO "authenticated" USING (("auth"."uid"() IN ("player_a", "player_b")));

-- Removing a friend is a delete of the edge by either side. There is no insert
-- or update policy on purpose: an edge only comes from accept_invite, which
-- enforces the cap on both sides.
CREATE POLICY "friendships_delete_own" ON "public"."friendships" FOR DELETE TO "authenticated" USING (("auth"."uid"() IN ("player_a", "player_b")));

-- Storage. A file is readable when it is the caller's own, or when it is a
-- photo of a live spot posted by somebody in the caller's crew. This reads the
-- old crew folders and the new player folders alike. Writing is the caller's
-- own folder only.
CREATE POLICY "spots_storage_select" ON "storage"."objects" FOR SELECT TO "authenticated" USING ((("bucket_id" = 'spots'::"text") AND (("owner" = "auth"."uid"()) OR (EXISTS ( SELECT 1
   FROM "public"."spots" "s"
  WHERE (("s"."player_id" IN ( SELECT "public"."crew_ids"() AS "crew_ids")) AND (NOT "s"."archived") AND (("s"."photo_url" = "objects"."name") OR ("s"."selfie_url" = "objects"."name"))))))));

CREATE POLICY "spots_storage_insert" ON "storage"."objects" FOR INSERT TO "authenticated" WITH CHECK ((("bucket_id" = 'spots'::"text") AND ("owner" = "auth"."uid"()) AND (("storage"."foldername"("name"))[1] = ("auth"."uid"())::"text")));

-- 8. Invites. The player's code is the link. peek_invite lets the screen say who
--    is asking before the caller agrees, accept_invite adds exactly one edge.

CREATE OR REPLACE FUNCTION "public"."peek_invite"("p_code" "text") RETURNS "text"
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select display_name from public.players
   where invite_code = upper(trim(p_code)) and auth.uid() is not null;
$$;

ALTER FUNCTION "public"."peek_invite"("p_code" "text") OWNER TO "postgres";

CREATE OR REPLACE FUNCTION "public"."accept_invite"("p_code" "text") RETURNS TABLE("id" "uuid", "display_name" "text")
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_me uuid := auth.uid();
  v_inviter public.players;
  v_mine int;
  v_theirs int;
begin
  if v_me is null then
    raise exception 'not authenticated';
  end if;
  if not exists (select 1 from public.players where players.id = v_me) then
    raise exception 'no player';
  end if;

  select * into v_inviter from public.players where invite_code = upper(trim(p_code));
  if v_inviter.id is null then
    raise exception 'invalid invite code';
  end if;
  if v_inviter.id = v_me then
    raise exception 'own invite code';
  end if;

  -- Already friends: the same link twice changes nothing.
  if not exists (
    select 1 from public.friendships
     where player_a = least(v_me, v_inviter.id) and player_b = greatest(v_me, v_inviter.id)
  ) then
    select count(*) into v_mine from public.friendships
     where v_me in (player_a, player_b);
    select count(*) into v_theirs from public.friendships
     where v_inviter.id in (player_a, player_b);
    if v_mine >= 15 then
      raise exception 'your crew is full';
    end if;
    if v_theirs >= 15 then
      raise exception 'their crew is full';
    end if;
    insert into public.friendships (player_a, player_b)
    values (least(v_me, v_inviter.id), greatest(v_me, v_inviter.id));
  end if;

  return query select v_inviter.id, v_inviter.display_name;
end;
$$;

ALTER FUNCTION "public"."accept_invite"("p_code" "text") OWNER TO "postgres";

REVOKE ALL ON FUNCTION "public"."crew_ids"() FROM PUBLIC, "anon";
REVOKE ALL ON FUNCTION "public"."peek_invite"("p_code" "text") FROM PUBLIC, "anon";
REVOKE ALL ON FUNCTION "public"."accept_invite"("p_code" "text") FROM PUBLIC, "anon";

GRANT EXECUTE ON FUNCTION "public"."crew_ids"() TO "authenticated", "service_role";
GRANT EXECUTE ON FUNCTION "public"."peek_invite"("p_code" "text") TO "authenticated", "service_role";
GRANT EXECUTE ON FUNCTION "public"."accept_invite"("p_code" "text") TO "authenticated", "service_role";

GRANT ALL ON TABLE "public"."friendships" TO "anon";
GRANT ALL ON TABLE "public"."friendships" TO "authenticated";
GRANT ALL ON TABLE "public"."friendships" TO "service_role";
