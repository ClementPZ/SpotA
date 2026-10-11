-- SpotA, push notifications, V2 block B session B6, 11 Oct 2026.
--
-- A phone that allows notifications hands the app an APNs device token. This is
-- where it is kept, so the notify-friends function can tell a player's friends
-- that they posted. The token is an identifier, which is why the App Store
-- privacy label changes with this build (STORE.md).
--
-- The table has no policy at all. Players never read it, and they write to it
-- only through the two functions below, because the same token can move from
-- one account to another: somebody signs out, a friend signs in on the same
-- phone, and the token must follow the new account, which a policy limited to
-- "your own rows" would refuse. The service role, which the function uses, sees
-- past RLS.

CREATE TABLE "public"."device_tokens" (
    "token" "text" NOT NULL,
    "player_id" "uuid" NOT NULL,
    "locale" "text" DEFAULT 'en'::"text" NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "device_tokens_pkey" PRIMARY KEY ("token"),
    CONSTRAINT "device_tokens_locale_check" CHECK (("locale" = ANY (ARRAY['en'::"text", 'fr'::"text", 'es'::"text"]))),
    CONSTRAINT "device_tokens_player_id_fkey" FOREIGN KEY ("player_id") REFERENCES "public"."players"("id") ON DELETE CASCADE
);

ALTER TABLE "public"."device_tokens" OWNER TO "postgres";

CREATE INDEX "device_tokens_player_idx" ON "public"."device_tokens" USING "btree" ("player_id");

ALTER TABLE "public"."device_tokens" ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  insert into public.device_tokens (token, player_id, locale)
  values (p_token, auth.uid(), case when p_locale in ('en', 'fr', 'es') then p_locale else 'en' end)
  on conflict (token) do update
    set player_id = excluded.player_id,
        locale = excluded.locale,
        updated_at = now();
end;
$$;

ALTER FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text") OWNER TO "postgres";

-- Only the token's current owner can drop it, so signing out on one phone never
-- touches another account's notifications.
CREATE OR REPLACE FUNCTION "public"."unregister_device"("p_token" "text") RETURNS "void"
    LANGUAGE "sql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  delete from public.device_tokens
   where token = p_token and player_id = auth.uid();
$$;

ALTER FUNCTION "public"."unregister_device"("p_token" "text") OWNER TO "postgres";

REVOKE ALL ON FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text") FROM PUBLIC, "anon";
REVOKE ALL ON FUNCTION "public"."unregister_device"("p_token" "text") FROM PUBLIC, "anon";
GRANT EXECUTE ON FUNCTION "public"."register_device"("p_token" "text", "p_locale" "text") TO "authenticated", "service_role";
GRANT EXECUTE ON FUNCTION "public"."unregister_device"("p_token" "text") TO "authenticated", "service_role";

GRANT ALL ON TABLE "public"."device_tokens" TO "service_role";
