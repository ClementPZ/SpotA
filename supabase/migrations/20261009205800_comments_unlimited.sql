-- Comments become unlimited, with the Mix 3 redesign, 9 Oct 2026, Clement's
-- call: a spot now carries a real thread, so a player can answer more than
-- once. The primary key moves from (spot_id, author_id), which is what made a
-- second post overwrite the first, to a surrogate id. Every existing row
-- keeps its text and gets an id.
--
-- The 120 character cap and the wordlist check are untouched, and so are the
-- four policies: insert, update and delete are still the author's alone.
-- The index serves the one read there is, a spot's thread in the order it
-- was written.

ALTER TABLE "public"."comments"
    ADD COLUMN "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL;

ALTER TABLE ONLY "public"."comments" DROP CONSTRAINT "comments_pkey";

ALTER TABLE ONLY "public"."comments"
    ADD CONSTRAINT "comments_pkey" PRIMARY KEY ("id");

CREATE INDEX "comments_spot_id_created_at_idx" ON "public"."comments" USING "btree" ("spot_id", "created_at");
