-- SpotA, block and report, V2 block B session B5, 11 Oct 2026.
--
-- Two of the four things Apple wants from an app that creates accounts and
-- shows what people post (V2.md session 1): block a player and report a spot.
-- The other two, leave a crew and delete the account, need no new table:
-- leaving a crew is deleting the friendship (the policy exists since
-- 20261011090000), deleting the account is the delete-account function.
--
-- A block is one-way on paper and two-way in effect. The blocker never sees the
-- blocked player's spots again because the friendship is removed, and the
-- blocked player cannot come back through a link: accept_invite refuses a pair
-- with a block in either direction, with the same message an unknown code gets,
-- so a block does not announce itself.
--
-- A report is a row somebody reads in the dashboard. Nothing reads it back to
-- the app, so there is no select policy: the table is write-only for players.

CREATE TABLE "public"."blocks" (
    "blocker_id" "uuid" NOT NULL,
    "blocked_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "blocks_pkey" PRIMARY KEY ("blocker_id", "blocked_id"),
    CONSTRAINT "blocks_not_self_check" CHECK (("blocker_id" <> "blocked_id")),
    CONSTRAINT "blocks_blocker_id_fkey" FOREIGN KEY ("blocker_id") REFERENCES "public"."players"("id") ON DELETE CASCADE,
    CONSTRAINT "blocks_blocked_id_fkey" FOREIGN KEY ("blocked_id") REFERENCES "public"."players"("id") ON DELETE CASCADE
);

ALTER TABLE "public"."blocks" OWNER TO "postgres";

ALTER TABLE "public"."blocks" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "blocks_select_own" ON "public"."blocks" FOR SELECT TO "authenticated" USING (("blocker_id" = "auth"."uid"()));

-- Unblocking is the blocker's own delete. It does not bring the friendship back.
CREATE POLICY "blocks_delete_own" ON "public"."blocks" FOR DELETE TO "authenticated" USING (("blocker_id" = "auth"."uid"()));

CREATE TABLE "public"."reports" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "reporter_id" "uuid" NOT NULL,
    "reported_id" "uuid" NOT NULL,
    "spot_id" "uuid",
    "reason" "text",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "reports_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "reports_reason_length_check" CHECK ((("reason" IS NULL) OR ("char_length"("reason") <= 300))),
    CONSTRAINT "reports_reporter_id_fkey" FOREIGN KEY ("reporter_id") REFERENCES "public"."players"("id") ON DELETE CASCADE,
    CONSTRAINT "reports_reported_id_fkey" FOREIGN KEY ("reported_id") REFERENCES "public"."players"("id") ON DELETE CASCADE,
    -- A spot the player deletes after being reported must not erase the report.
    CONSTRAINT "reports_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE SET NULL
);

ALTER TABLE "public"."reports" OWNER TO "postgres";

ALTER TABLE "public"."reports" ENABLE ROW LEVEL SECURITY;

-- No select, update or delete policy on purpose.
CREATE POLICY "reports_insert_own" ON "public"."reports" FOR INSERT TO "authenticated" WITH CHECK (("reporter_id" = "auth"."uid"()));

-- Blocking removes the friendship in the same step, so the two cannot drift.
CREATE OR REPLACE FUNCTION "public"."block_player"("p_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'not authenticated';
  end if;
  if p_id is null or p_id = v_me then
    raise exception 'invalid player';
  end if;
  insert into public.blocks (blocker_id, blocked_id) values (v_me, p_id)
    on conflict do nothing;
  delete from public.friendships
   where player_a = least(v_me, p_id) and player_b = greatest(v_me, p_id);
end;
$$;

ALTER FUNCTION "public"."block_player"("p_id" "uuid") OWNER TO "postgres";

-- accept_invite again, with the block check added. Everything else is as it was.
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
  -- A block in either direction ends it, in the words an unknown code gets.
  if exists (
    select 1 from public.blocks
     where (blocker_id = v_me and blocked_id = v_inviter.id)
        or (blocker_id = v_inviter.id and blocked_id = v_me)
  ) then
    raise exception 'invalid invite code';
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

REVOKE ALL ON FUNCTION "public"."block_player"("p_id" "uuid") FROM PUBLIC, "anon";
GRANT EXECUTE ON FUNCTION "public"."block_player"("p_id" "uuid") TO "authenticated", "service_role";

GRANT ALL ON TABLE "public"."blocks" TO "anon";
GRANT ALL ON TABLE "public"."blocks" TO "authenticated";
GRANT ALL ON TABLE "public"."blocks" TO "service_role";

GRANT ALL ON TABLE "public"."reports" TO "anon";
GRANT ALL ON TABLE "public"."reports" TO "authenticated";
GRANT ALL ON TABLE "public"."reports" TO "service_role";
