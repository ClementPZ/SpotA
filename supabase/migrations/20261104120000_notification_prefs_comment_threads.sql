-- Two more push switches, Clement's call 4 Nov 2026, both off by default:
--   comment_after    somebody commented a spot after me, on a spot I commented
--   comment_reaction somebody reacted to my comment
-- The second one lifts the 21 Oct call that reactions on comments send no push.
-- Comments have no replies, so "after me" means a later comment on the same
-- spot.
--
-- A player with no row still reads the column defaults, nobody is backfilled.
-- push_log learns the two kinds, so each one can be held to one push an hour
-- per player and per spot, like the reactions.

ALTER TABLE "public"."notification_prefs"
    ADD COLUMN "comment_after" boolean DEFAULT false NOT NULL,
    ADD COLUMN "comment_reaction" boolean DEFAULT false NOT NULL;

ALTER TABLE "public"."push_log" DROP CONSTRAINT "push_log_kind_check";
ALTER TABLE "public"."push_log"
    ADD CONSTRAINT "push_log_kind_check" CHECK (("kind" = ANY (ARRAY['digest'::"text", 'slay'::"text", 'comment'::"text", 'post'::"text", 'reaction'::"text", 'comment_after'::"text", 'comment_reaction'::"text"])));
