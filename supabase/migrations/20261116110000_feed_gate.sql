-- The gate, on the server, 16 Nov 2026.
--
-- "Nobody sees anyone else's spot until they have posted their own" was held
-- by the app alone (SPEC section 3): the policies let a player read every spot
-- of their friends, so the gate fell to anyone calling the API. From here a
-- friend's spot is readable only while the gate is open for the caller:
--   * they posted the dare of their own day, or
--   * their day has no dare, nothing to answer and nothing to hold back.
-- It is the app's rule of build 24, every spot behind today's dare, yesterday's
-- included. A player's own spots stay readable whatever the gate says.
--
-- "Their own day" needs their time zone, the dare of the day is the player's
-- day and not UTC's (prompt_text.dart). The app sends it with set_tz from the
-- build that carries this migration. A player who never sent one (builds up to
-- 29) is given a day of slack, the dare of yesterday in UTC still opens, so no
-- zone on earth is locked out after posting. Their gate is the app's until
-- they update.
--
-- Reactions, comments and comment reactions follow by themselves: their select
-- policies read spots through a subquery, which runs under this policy. So do
-- the photos, the storage policy finds a file through its spot.
--
-- Before posting, Today drew the friends who already posted as blurred photos,
-- real photos downloaded and blurred on the phone. That read is closed now, so
-- two things replace it:
--   * crew_progress says WHO posted a dare, nothing else.
--   * a teaser, a file a few pixels wide the app uploads beside the photo
--     (`..._teaser.jpg`), readable by the friends of its author with the gate
--     shut. It carries colours, no content. A spot posted before this has
--     none and draws as a plain padlock.
--   * spot_owner names whose spot a notification is about, for the line under
--     the dare (notification_routes.dart), the row itself being out of reach.

ALTER TABLE "public"."players" ADD COLUMN "tz" "text";

-- The caller's time zone, as the phone names it. A name Postgres does not
-- know is refused here, so gate_open never meets one.
CREATE FUNCTION "public"."set_tz"("p_tz" "text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  perform now() at time zone p_tz;
  update public.players set tz = p_tz
   where id = auth.uid() and tz is distinct from p_tz;
end;
$$;

ALTER FUNCTION "public"."set_tz"("p_tz" "text") OWNER TO "postgres";

CREATE FUNCTION "public"."gate_open"() RETURNS boolean
    LANGUAGE "plpgsql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_me uuid := auth.uid();
  v_tz text;
  v_today date;
  v_from date;
begin
  if v_me is null then
    return false;
  end if;
  select tz into v_tz from public.players where id = v_me;
  v_today := (now() at time zone 'UTC')::date;
  v_from := v_today - 1;
  if v_tz is not null then
    begin
      v_today := (now() at time zone v_tz)::date;
      v_from := v_today;
    exception when others then
      null;
    end;
  end if;
  if not exists (select 1 from public.prompts where date = v_today) then
    return true;
  end if;
  return exists (
    select 1
      from public.spots s
      join public.prompts p on p.id = s.prompt_id
     where s.player_id = v_me and not s.archived and p.date >= v_from
  );
end;
$$;

ALTER FUNCTION "public"."gate_open"() OWNER TO "postgres";

-- Wrapped in a select so it is worked out once per query, not once per row.
ALTER POLICY "spots_select_crew" ON "public"."spots"
    USING (
        NOT "archived"
        AND (
            "player_id" = "auth"."uid"()
            OR (
                "player_id" IN (SELECT "public"."crew_ids"())
                AND (SELECT "public"."gate_open"())
            )
        )
    );

-- Who in my crew posted this dare, me left out, and where their teaser is.
CREATE FUNCTION "public"."crew_progress"("p_prompt_id" "uuid") RETURNS TABLE("player_id" "uuid", "teaser" "text")
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select s.player_id,
         case when s.photo_url like '%\_spot.jpg'
              then left(s.photo_url, length(s.photo_url) - 9) || '_teaser.jpg'
         end
    from public.spots s
   where s.prompt_id = p_prompt_id
     and not s.archived
     and s.player_id <> auth.uid()
     and s.player_id in (select public.crew_ids());
$$;

ALTER FUNCTION "public"."crew_progress"("p_prompt_id" "uuid") OWNER TO "postgres";

-- Whose spot this is, for a friend of its author, with the gate shut.
CREATE FUNCTION "public"."spot_owner"("p_spot_id" "uuid") RETURNS TABLE("player_id" "uuid", "display_name" "text")
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select p.id, p.display_name
    from public.spots s
    join public.players p on p.id = s.player_id
   where s.id = p_spot_id
     and not s.archived
     and s.player_id in (select public.crew_ids());
$$;

ALTER FUNCTION "public"."spot_owner"("p_spot_id" "uuid") OWNER TO "postgres";

REVOKE ALL ON FUNCTION "public"."set_tz"("p_tz" "text") FROM PUBLIC, "anon";
REVOKE ALL ON FUNCTION "public"."gate_open"() FROM PUBLIC, "anon";
REVOKE ALL ON FUNCTION "public"."crew_progress"("p_prompt_id" "uuid") FROM PUBLIC, "anon";
REVOKE ALL ON FUNCTION "public"."spot_owner"("p_spot_id" "uuid") FROM PUBLIC, "anon";

GRANT EXECUTE ON FUNCTION "public"."set_tz"("p_tz" "text") TO "authenticated", "service_role";
GRANT EXECUTE ON FUNCTION "public"."gate_open"() TO "authenticated", "service_role";
GRANT EXECUTE ON FUNCTION "public"."crew_progress"("p_prompt_id" "uuid") TO "authenticated", "service_role";
GRANT EXECUTE ON FUNCTION "public"."spot_owner"("p_spot_id" "uuid") TO "authenticated", "service_role";

-- Photos: mine, or a file a live spot of my crew names, which the gate now
-- closes with the spot. A teaser of my crew stays readable with the gate shut.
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
            OR (
                "right"("name", 11) = '_teaser.jpg'
                AND "owner" IN (SELECT "public"."crew_ids"())
            )
        )
    );
