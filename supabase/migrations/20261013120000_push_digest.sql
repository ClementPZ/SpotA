-- Push v2, 13 Oct 2026: the notification plan.
--
--   * device_tokens learns the phone's time zone, so the 19:00 digest fires at
--     19:00 where the player is.
--   * push_log records every server push, which is what the daily cap counts.
--     Written and read by the notify function with the service role only: RLS
--     on, no policy, nobody else sees it.
--   * new_spots_for counts, for a list of players, the spots their friends
--     posted since a moment, for the digest's "3 new spots for you".

ALTER TABLE "public"."device_tokens"
    ADD COLUMN "tz" "text" DEFAULT 'UTC'::"text" NOT NULL;

DROP FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text");

CREATE FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text", "p_tz" "text" DEFAULT 'UTC') RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  insert into public.device_tokens (token, player_id, locale, tz)
  values (
    p_token,
    auth.uid(),
    case when p_locale in ('en', 'fr', 'es') then p_locale else 'en' end,
    coalesce(nullif(p_tz, ''), 'UTC')
  )
  on conflict (token) do update
    set player_id = excluded.player_id,
        locale = excluded.locale,
        tz = excluded.tz,
        updated_at = now();
end;
$$;

ALTER FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text", "p_tz" "text") OWNER TO "postgres";
REVOKE ALL ON FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text", "p_tz" "text") FROM PUBLIC, "anon";
GRANT EXECUTE ON FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text", "p_tz" "text") TO "authenticated", "service_role";

CREATE TABLE "public"."push_log" (
    "id" bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "player_id" "uuid" NOT NULL,
    "kind" "text" NOT NULL,
    "sent_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "push_log_kind_check" CHECK (("kind" = ANY (ARRAY['digest'::"text", 'slay'::"text", 'comment'::"text"]))),
    CONSTRAINT "push_log_player_id_fkey" FOREIGN KEY ("player_id") REFERENCES "public"."players"("id") ON DELETE CASCADE
);

ALTER TABLE "public"."push_log" OWNER TO "postgres";
CREATE INDEX "push_log_player_sent_idx" ON "public"."push_log" USING "btree" ("player_id", "sent_at" DESC);
ALTER TABLE "public"."push_log" ENABLE ROW LEVEL SECURITY;
GRANT ALL ON TABLE "public"."push_log" TO "service_role";

-- Spots posted by a player's friends since `p_since`, live ones only, blocked
-- players left out in both directions. One row per player asked about.
CREATE FUNCTION "public"."new_spots_for"("p_players" "uuid"[], "p_since" timestamp with time zone) RETURNS TABLE("player_id" "uuid", "n" integer)
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select p.id,
         count(s.id)::integer
    from unnest(p_players) as p(id)
    left join public.friendships f on p.id in (f.player_a, f.player_b)
    left join public.spots s
           on s.player_id = case when f.player_a = p.id then f.player_b else f.player_a end
          and s.created_at >= p_since
          and not s.archived
          and not exists (
            select 1 from public.blocks b
             where (b.blocker_id = p.id and b.blocked_id = s.player_id)
                or (b.blocker_id = s.player_id and b.blocked_id = p.id)
          )
   group by p.id;
$$;

ALTER FUNCTION "public"."new_spots_for"("p_players" "uuid"[], "p_since" timestamp with time zone) OWNER TO "postgres";
REVOKE ALL ON FUNCTION "public"."new_spots_for"("p_players" "uuid"[], "p_since" timestamp with time zone) FROM PUBLIC, "anon", "authenticated";
GRANT EXECUTE ON FUNCTION "public"."new_spots_for"("p_players" "uuid"[], "p_since" timestamp with time zone) TO "service_role";
