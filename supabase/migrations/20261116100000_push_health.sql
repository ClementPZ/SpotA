-- Push health, 16 Nov 2026. A daily check that says when pushes stopped going.
--
-- notify version 10 went out on 22 Oct with the gateway login check on, every
-- webhook was refused and no push left until 4 Nov. Nothing said so: a refused
-- call writes nothing in push_log and nothing in the app. The check cannot
-- live in notify, the gateway that refuses the webhooks refuses it too, so it
-- lives here, in the base, and reads what the base already holds:
--   * expected: dare spots of the last 24 hours whose author has a friend with
--     a phone registered and the "team member posts" switch on, each should
--     have left one `post` row in push_log. The last five minutes are left
--     out, a webhook takes a moment.
--   * sent: how many of those spots did.
--   * http_refused: calls the base made in the last six hours (webhooks and
--     the cron, pg_net keeps them six hours) that were refused, timed out or
--     failed. Null where pg_net is not there, a local stack.
-- ok is false when spots should have pushed and none did, or when a call was
-- refused. One row a day, written by pg_cron at 20:30 UTC where pg_cron is
-- installed, read with scripts/push_health.py, which also runs it on demand.

CREATE TABLE "public"."push_health" (
    "id" bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "checked_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "expected" integer NOT NULL,
    "sent" integer NOT NULL,
    "http_refused" integer,
    "ok" boolean NOT NULL
);

ALTER TABLE "public"."push_health" OWNER TO "postgres";

-- No policy on purpose: only the service role reads it.
ALTER TABLE "public"."push_health" ENABLE ROW LEVEL SECURITY;

GRANT ALL ON TABLE "public"."push_health" TO "service_role";

CREATE FUNCTION "public"."check_push_health"() RETURNS "public"."push_health"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_expected int;
  v_sent int;
  v_refused int;
  v_row public.push_health;
begin
  with due as (
    select s.id
      from public.spots s
     where s.prompt_id is not null
       and not s.archived
       and s.created_at > now() - interval '24 hours'
       and s.created_at < now() - interval '5 minutes'
       and exists (
         select 1
           from public.friendships f
           join public.device_tokens t
             on t.player_id = case when f.player_a = s.player_id then f.player_b else f.player_a end
           left join public.notification_prefs np on np.player_id = t.player_id
          where s.player_id in (f.player_a, f.player_b)
            and coalesce(np.crew_post, true)
       )
  )
  select count(*),
         count(*) filter (where exists (
           select 1 from public.push_log l where l.kind = 'post' and l.spot_id = due.id
         ))
    into v_expected, v_sent
    from due;

  begin
    if to_regclass('net._http_response') is not null then
      execute 'select count(*) from net._http_response
                where created > now() - interval ''6 hours''
                  and (status_code >= 400 or timed_out or error_msg is not null)'
         into v_refused;
    end if;
  exception when others then
    v_refused := null;
  end;

  insert into public.push_health (expected, sent, http_refused, ok)
  values (
    v_expected,
    v_sent,
    v_refused,
    not ((v_expected > 0 and v_sent = 0) or coalesce(v_refused, 0) > 0)
  )
  returning * into v_row;
  return v_row;
end;
$$;

ALTER FUNCTION "public"."check_push_health"() OWNER TO "postgres";

REVOKE ALL ON FUNCTION "public"."check_push_health"() FROM PUBLIC, "anon", "authenticated";
GRANT EXECUTE ON FUNCTION "public"."check_push_health"() TO "service_role";

-- Once a day, where pg_cron is installed (the live project, the hourly
-- reminder already runs on it). A local stack without it skips this.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('push_health_daily', '30 20 * * *', 'select public.check_push_health()');
  END IF;
END $$;
