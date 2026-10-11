-- Red flags, 11 Oct 2026. A player who finds something awkward on a crewmate's
-- spot can call it out: one flag per player per spot, shown to the whole crew
-- as a red flag beside the reactions. Nothing is hidden or removed, the flag
-- is a signal for the crew and for Clement to read in the table.
-- Additive: no existing table is touched. A player flags only a spot of their
-- own crew and never their own, and sees the flags of their crew's spots.

CREATE TABLE IF NOT EXISTS "public"."spot_flags" (
    "spot_id" "uuid" NOT NULL,
    "flagger_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);

ALTER TABLE "public"."spot_flags" OWNER TO "postgres";

ALTER TABLE ONLY "public"."spot_flags"
    ADD CONSTRAINT "spot_flags_pkey" PRIMARY KEY ("spot_id", "flagger_id");

ALTER TABLE ONLY "public"."spot_flags"
    ADD CONSTRAINT "spot_flags_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "public"."spots"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."spot_flags"
    ADD CONSTRAINT "spot_flags_flagger_id_fkey" FOREIGN KEY ("flagger_id") REFERENCES "public"."players"("id") ON DELETE CASCADE;

ALTER TABLE "public"."spot_flags" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "spot_flags_select_group" ON "public"."spot_flags" FOR SELECT TO "authenticated" USING (("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE ("s"."group_id" = "public"."current_group_id"()))));

CREATE POLICY "spot_flags_insert_own" ON "public"."spot_flags" FOR INSERT TO "authenticated" WITH CHECK ((("flagger_id" = "auth"."uid"()) AND ("spot_id" IN ( SELECT "s"."id"
   FROM "public"."spots" "s"
  WHERE (("s"."group_id" = "public"."current_group_id"()) AND ("s"."player_id" <> "auth"."uid"()))))));

GRANT ALL ON TABLE "public"."spot_flags" TO "anon";
GRANT ALL ON TABLE "public"."spot_flags" TO "authenticated";
GRANT ALL ON TABLE "public"."spot_flags" TO "service_role";
