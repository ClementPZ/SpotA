-- Push v3 follow up, 19 Oct 2026: a sixth switch, "Today's dare is in".
--
-- One line for two notifications, Clement's call: the dare at 11:55 (local, the
-- phone arms it) and the 19:00 reminder to a player who has not posted (the
-- notify function sends it). On by default, like the dare was before the
-- switches existed, so nobody loses a reminder they already had.

ALTER TABLE "public"."notification_prefs"
    ADD COLUMN "dare_reminder" boolean DEFAULT true NOT NULL;
