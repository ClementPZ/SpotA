-- Two more reactions, nail polish and finger heart, with the Mix 3 redesign,
-- 9 Oct 2026. The list is the one in kReactionEmoji, lib/config.dart, copied
-- by hand, skin tone modifiers included. Additive: every row already in the
-- table still passes, and a build that only knows the first three keeps
-- working, it simply never draws the two new ones.

ALTER TABLE "public"."reactions" DROP CONSTRAINT "reactions_emoji_check";

ALTER TABLE "public"."reactions"
    ADD CONSTRAINT "reactions_emoji_check" CHECK (("emoji" = ANY (ARRAY['🔥'::"text", '😍'::"text", '😂'::"text", '💅🏼'::"text", '🫰🏼'::"text"])));
