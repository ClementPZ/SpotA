-- Push v3, 19 Oct 2026: the player picks what reaches the phone.
--
-- Five switches on the profile, Clement's call 19 Oct 2026:
--   crew_post     somebody in my crew posted today's dare        on by default
--   comment_mine  somebody commented my spot                     on by default
--   reaction_mine somebody reacted to my spot                    off by default
--   comment_any   somebody commented a spot of my crew           off by default
--   reaction_any  somebody reacted to a spot of my crew          off by default
-- The slay stays on for everybody, it is rare and it is the moment.
--
-- A player with no row gets the defaults: the notify function reads the
-- missing row as the column defaults below, so nobody has to be backfilled
-- and the app writes the row the first time a switch moves.
--
-- push_log learns the new kinds and the spot a push was about, so a burst of
-- reactions on one spot can be held to one push an hour per player.

CREATE TABLE "public"."notification_prefs" (
    "player_id" "uuid" NOT NULL,
    "crew_post" boolean DEFAULT true NOT NULL,
    "comment_mine" boolean DEFAULT true NOT NULL,
    "reaction_mine" boolean DEFAULT false NOT NULL,
    "comment_any" boolean DEFAULT false NOT NULL,
    "reaction_any" boolean DEFAULT false NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "notification_prefs_pkey" PRIMARY KEY ("player_id"),
    CONSTRAINT "notification_prefs_player_id_fkey" FOREIGN KEY ("player_id") REFERENCES "public"."players"("id") ON DELETE CASCADE
);

ALTER TABLE "public"."notification_prefs" OWNER TO "postgres";
ALTER TABLE "public"."notification_prefs" ENABLE ROW LEVEL SECURITY;

-- My own row only. Friends never read it: players is readable by the crew,
-- which is why the switches do not live there.
CREATE POLICY "notification_prefs_select_own" ON "public"."notification_prefs" FOR SELECT TO "authenticated" USING (("player_id" = "auth"."uid"()));
CREATE POLICY "notification_prefs_insert_own" ON "public"."notification_prefs" FOR INSERT TO "authenticated" WITH CHECK (("player_id" = "auth"."uid"()));
CREATE POLICY "notification_prefs_update_own" ON "public"."notification_prefs" FOR UPDATE TO "authenticated" USING (("player_id" = "auth"."uid"())) WITH CHECK (("player_id" = "auth"."uid"()));

GRANT SELECT, INSERT, UPDATE ON TABLE "public"."notification_prefs" TO "authenticated";
GRANT ALL ON TABLE "public"."notification_prefs" TO "service_role";

ALTER TABLE "public"."push_log" DROP CONSTRAINT "push_log_kind_check";
ALTER TABLE "public"."push_log"
    ADD CONSTRAINT "push_log_kind_check" CHECK (("kind" = ANY (ARRAY['digest'::"text", 'slay'::"text", 'comment'::"text", 'post'::"text", 'reaction'::"text"])));

ALTER TABLE "public"."push_log" ADD COLUMN "spot_id" "uuid";
CREATE INDEX "push_log_player_spot_idx" ON "public"."push_log" USING "btree" ("player_id", "spot_id", "sent_at" DESC);
