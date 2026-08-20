-- SpotA, schema baseline, 20 Aug 2026.
--
-- Dumped from the live database with `supabase db dump --linked`, not
-- rewritten by hand. It is the structure as it actually is, which is the
-- point: the twelve migrations before it were pasted into the SQL editor one
-- by one with nothing verifying that the paste matched the file.
--
-- It was verified. The dump and the twelve files agreed on every object,
-- 7 tables, 4 functions, 21 policies, 3 indexes, no drift. Those files now
-- live in supabase/_archive/migrations/ and are worth reading: they carry
-- the reasoning behind each fix, which a dump cannot express. In particular
-- 0005 explains the RLS recursion (Postgres 42P17) that current_group_id()
-- exists to break, and 0009 explains why spots.prompt_id is nullable.
--
-- Two of them shared the number 0005, which the CLI cannot index. Both were
-- the same fix written twice, so collapsing everything into this baseline
-- settles it. From here migrations are timestamped and applied with
-- `supabase db push`, never pasted.
--
-- The storage section at the bottom is hand-picked from the storage schema
-- dump: the bucket and its four policies only. The rest of that schema is
-- managed by Supabase and must not be recreated.




SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;


COMMENT ON SCHEMA "public" IS 'standard public schema';



CREATE EXTENSION IF NOT EXISTS "pg_stat_statements" WITH SCHEMA "extensions";






CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA "extensions";






CREATE EXTENSION IF NOT EXISTS "supabase_vault" WITH SCHEMA "vault";






CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA "extensions";





SET default_tablespace = '';

SET default_table_access_method = "heap";


CREATE TABLE IF NOT EXISTS "public"."groups" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "name" "text" NOT NULL,
    "invite_code" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."groups" OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."create_group"("p_name" "text", "p_display_name" "text") RETURNS "public"."groups"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_code text;
  v_group groups;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from groups where invite_code = v_code);
  end loop;

  insert into groups (name, invite_code) values (p_name, v_code) returning * into v_group;

  insert into players (id, display_name, group_id)
  values (auth.uid(), p_display_name, v_group.id)
  on conflict (id) do update
    set display_name = excluded.display_name, group_id = excluded.group_id;

  return v_group;
end;
$$;


ALTER FUNCTION "public"."create_group"("p_name" "text", "p_display_name" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."current_group_id"() RETURNS "uuid"
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select group_id from public.players where id = auth.uid();
$$;


ALTER FUNCTION "public"."current_group_id"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."join_group"("p_code" "text", "p_display_name" "text") RETURNS "public"."groups"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_group groups;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  select * into v_group from groups where invite_code = upper(p_code);
  if v_group.id is null then
    raise exception 'invalid invite code';
  end if;

  insert into players (id, display_name, group_id)
  values (auth.uid(), p_display_name, v_group.id)
  on conflict (id) do update
    set display_name = excluded.display_name, group_id = excluded.group_id;

  return v_group;
end;
$$;


ALTER FUNCTION "public"."join_group"("p_code" "text", "p_display_name" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_upvote"("p_spot_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql"
    AS $$
declare
  v_prompt_id uuid;
begin
  select prompt_id into v_prompt_id from spots where id = p_spot_id;
  if v_prompt_id is null then
    raise exception 'This spot has no prompt and cannot be upvoted.';
  end if;

  delete from upvotes
   where voter_id = auth.uid()
     and prompt_id = v_prompt_id;

  insert into upvotes (spot_id, voter_id, prompt_id)
  values (p_spot_id, auth.uid(), v_prompt_id);
end;
$$;


ALTER FUNCTION "public"."set_upvote"("p_spot_id" "uuid") OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."favorites" (
    "player_id" "uuid" NOT NULL,
    "spot_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."favorites" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."players" (
    "id" "uuid" NOT NULL,
    "display_name" "text" NOT NULL,
    "group_id" "uuid",
    "streak_count" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."players" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."prompts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "date" "date" NOT NULL,
    "text" "text" NOT NULL
);


ALTER TABLE "public"."prompts" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."spots" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "player_id" "uuid" NOT NULL,
    "group_id" "uuid" NOT NULL,
    "prompt_id" "uuid",
    "photo_url" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "selfie_url" "text",
    "location" "text"
);


ALTER TABLE "public"."spots" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."upvotes" (
    "spot_id" "uuid" NOT NULL,
    "voter_id" "uuid" NOT NULL,
    "prompt_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."upvotes" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."validations" (
    "spot_id" "uuid" NOT NULL,
    "voter_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."validations" OWNER TO "postgres";


ALTER TABLE ONLY "public"."favorites"
    ADD CONSTRAINT "favorites_pkey" PRIMARY KEY ("player_id", "spot_id");



ALTER TABLE ONLY "public"."groups"
    ADD CONSTRAINT "groups_invite_code_key" UNIQUE ("invite_code");



ALTER TABLE ONLY "public"."groups"
    ADD CONSTRAINT "groups_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."players"
    ADD CONSTRAINT "players_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."prompts"
    ADD CONSTRAINT "prompts_date_key" UNIQUE ("date");



ALTER TABLE ONLY "public"."prompts"
    ADD CONSTRAINT "prompts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."spots"
    ADD CONSTRAINT "spots_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."spots"
    ADD CONSTRAINT "spots_player_id_prompt_id_key" UNIQUE ("player_id", "prompt_id");



ALTER TABLE ONLY "public"."upvotes"
    ADD CONSTRAINT "upvotes_pkey" PRIMARY KEY ("spot_id", "voter_id");



ALTER TABLE ONLY "public"."upvotes"
    ADD CONSTRAINT "upvotes_voter_id_prompt_id_key" UNIQUE ("voter_id", "prompt_id");



ALTER TABLE ONLY "public"."validations"
    ADD CONSTRAINT "validations_pkey" PRIMARY KEY ("spot_id", "voter_id");



CREATE INDEX "spots_group_created_idx" ON "public"."spots" USING "btree" ("group_id", "created_at" DESC);



CREATE INDEX "spots_group_prompt_idx" ON "public"."spots" USING "btree" ("group_id", "prompt_id");



CREATE INDEX "spots_prompt_created_idx" ON "public"."spots" USING "btree" ("prompt_id", "created_at") WHERE ("prompt_id" IS NOT NULL);



ALTER TABLE ONLY "public"."favorites"
    ADD CONSTRAINT "favorites_player_id_fkey" FOREIGN KEY ("player_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."favorites"
    ADD CONSTRAINT "favorites_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."players"
    ADD CONSTRAINT "players_group_id_fkey" FOREIGN KEY ("group_id") REFERENCES "public"."groups"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."players"
    ADD CONSTRAINT "players_id_fkey" FOREIGN KEY ("id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."spots"
    ADD CONSTRAINT "spots_group_id_fkey" FOREIGN KEY ("group_id") REFERENCES "public"."groups"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."spots"
    ADD CONSTRAINT "spots_player_id_fkey" FOREIGN KEY ("player_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."spots"
    ADD CONSTRAINT "spots_prompt_id_fkey" FOREIGN KEY ("prompt_id") REFERENCES "public"."prompts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."upvotes"
    ADD CONSTRAINT "upvotes_prompt_id_fkey" FOREIGN KEY ("prompt_id") REFERENCES "public"."prompts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."upvotes"
    ADD CONSTRAINT "upvotes_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."upvotes"
    ADD CONSTRAINT "upvotes_voter_id_fkey" FOREIGN KEY ("voter_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."validations"
    ADD CONSTRAINT "validations_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."validations"
    ADD CONSTRAINT "validations_voter_id_fkey" FOREIGN KEY ("voter_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;



ALTER TABLE "public"."favorites" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "favorites_delete_own" ON "public"."favorites" FOR DELETE TO "authenticated" USING (("player_id" = "auth"."uid"()));



CREATE POLICY "favorites_insert_own" ON "public"."favorites" FOR INSERT TO "authenticated" WITH CHECK (("player_id" = "auth"."uid"()));



CREATE POLICY "favorites_select_own" ON "public"."favorites" FOR SELECT TO "authenticated" USING (("player_id" = "auth"."uid"()));



ALTER TABLE "public"."groups" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "groups_select_member" ON "public"."groups" FOR SELECT TO "authenticated" USING (("id" = "public"."current_group_id"()));



ALTER TABLE "public"."players" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "players_insert_self" ON "public"."players" FOR INSERT TO "authenticated" WITH CHECK (("id" = "auth"."uid"()));



CREATE POLICY "players_select_self_or_group" ON "public"."players" FOR SELECT TO "authenticated" USING ((("id" = "auth"."uid"()) OR (("group_id" IS NOT NULL) AND ("group_id" = "public"."current_group_id"()))));



CREATE POLICY "players_update_self" ON "public"."players" FOR UPDATE TO "authenticated" USING (("id" = "auth"."uid"())) WITH CHECK (("id" = "auth"."uid"()));



ALTER TABLE "public"."prompts" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "prompts_select_all" ON "public"."prompts" FOR SELECT TO "authenticated" USING (true);



ALTER TABLE "public"."spots" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "spots_delete_self" ON "public"."spots" FOR DELETE TO "authenticated" USING (("player_id" = "auth"."uid"()));



CREATE POLICY "spots_insert_self" ON "public"."spots" FOR INSERT TO "authenticated" WITH CHECK ((("player_id" = "auth"."uid"()) AND ("group_id" = "public"."current_group_id"())));



CREATE POLICY "spots_select_group" ON "public"."spots" FOR SELECT TO "authenticated" USING (("group_id" = "public"."current_group_id"()));



ALTER TABLE "public"."upvotes" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "upvotes_delete_own" ON "public"."upvotes" FOR DELETE TO "authenticated" USING (("voter_id" = "auth"."uid"()));



CREATE POLICY "upvotes_insert_own" ON "public"."upvotes" FOR INSERT TO "authenticated" WITH CHECK (("voter_id" = "auth"."uid"()));



CREATE POLICY "upvotes_select_group" ON "public"."upvotes" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE ("s"."group_id" = "public"."current_group_id"()))));



ALTER TABLE "public"."validations" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "validations_delete_own" ON "public"."validations" FOR DELETE TO "authenticated" USING (("voter_id" = "auth"."uid"()));



CREATE POLICY "validations_insert_own" ON "public"."validations" FOR INSERT TO "authenticated" WITH CHECK (("voter_id" = "auth"."uid"()));



CREATE POLICY "validations_select_group" ON "public"."validations" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE ("s"."group_id" = "public"."current_group_id"()))));





ALTER PUBLICATION "supabase_realtime" OWNER TO "postgres";


GRANT USAGE ON SCHEMA "public" TO "postgres";
GRANT USAGE ON SCHEMA "public" TO "anon";
GRANT USAGE ON SCHEMA "public" TO "authenticated";
GRANT USAGE ON SCHEMA "public" TO "service_role";






















































































































































GRANT ALL ON TABLE "public"."groups" TO "anon";
GRANT ALL ON TABLE "public"."groups" TO "authenticated";
GRANT ALL ON TABLE "public"."groups" TO "service_role";



GRANT ALL ON FUNCTION "public"."create_group"("p_name" "text", "p_display_name" "text") TO "anon";
GRANT ALL ON FUNCTION "public"."create_group"("p_name" "text", "p_display_name" "text") TO "authenticated";
GRANT ALL ON FUNCTION "public"."create_group"("p_name" "text", "p_display_name" "text") TO "service_role";



GRANT ALL ON FUNCTION "public"."current_group_id"() TO "anon";
GRANT ALL ON FUNCTION "public"."current_group_id"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."current_group_id"() TO "service_role";



GRANT ALL ON FUNCTION "public"."join_group"("p_code" "text", "p_display_name" "text") TO "anon";
GRANT ALL ON FUNCTION "public"."join_group"("p_code" "text", "p_display_name" "text") TO "authenticated";
GRANT ALL ON FUNCTION "public"."join_group"("p_code" "text", "p_display_name" "text") TO "service_role";



GRANT ALL ON FUNCTION "public"."set_upvote"("p_spot_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."set_upvote"("p_spot_id" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."set_upvote"("p_spot_id" "uuid") TO "service_role";


















GRANT ALL ON TABLE "public"."favorites" TO "anon";
GRANT ALL ON TABLE "public"."favorites" TO "authenticated";
GRANT ALL ON TABLE "public"."favorites" TO "service_role";



GRANT ALL ON TABLE "public"."players" TO "anon";
GRANT ALL ON TABLE "public"."players" TO "authenticated";
GRANT ALL ON TABLE "public"."players" TO "service_role";



GRANT ALL ON TABLE "public"."prompts" TO "anon";
GRANT ALL ON TABLE "public"."prompts" TO "authenticated";
GRANT ALL ON TABLE "public"."prompts" TO "service_role";



GRANT ALL ON TABLE "public"."spots" TO "anon";
GRANT ALL ON TABLE "public"."spots" TO "authenticated";
GRANT ALL ON TABLE "public"."spots" TO "service_role";



GRANT ALL ON TABLE "public"."upvotes" TO "anon";
GRANT ALL ON TABLE "public"."upvotes" TO "authenticated";
GRANT ALL ON TABLE "public"."upvotes" TO "service_role";



GRANT ALL ON TABLE "public"."validations" TO "anon";
GRANT ALL ON TABLE "public"."validations" TO "authenticated";
GRANT ALL ON TABLE "public"."validations" TO "service_role";









ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "service_role";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "service_role";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "service_role";
































--
-- STORAGE. Private bucket, read through signed URLs only, because the
-- audience includes minors. Client path convention:
--   spots/{group_id}/{prompt_id}/{player_id}.jpg
--

INSERT INTO "storage"."buckets" ("id", "name", "public")
VALUES ('spots', 'spots', false)
ON CONFLICT ("id") DO NOTHING;

CREATE POLICY "spots_storage_insert" ON "storage"."objects" FOR INSERT TO "authenticated" WITH CHECK ((("bucket_id" = 'spots'::"text") AND ("owner" = "auth"."uid"())));

CREATE POLICY "spots_storage_select" ON "storage"."objects" FOR SELECT TO "authenticated" USING (("bucket_id" = 'spots'::"text"));

CREATE POLICY "spots_storage_update" ON "storage"."objects" FOR UPDATE TO "authenticated" USING ((("bucket_id" = 'spots'::"text") AND ("owner" = "auth"."uid"())));

CREATE POLICY "spots_storage_delete" ON "storage"."objects" FOR DELETE TO "authenticated" USING ((("bucket_id" = 'spots'::"text") AND ("owner" = "auth"."uid"())));
