-- Report a comment, 16 Nov 2026.
--
-- A report named a player and a spot, never a comment, and comments are what
-- people write to each other here. The App Store asks for a way to report
-- every kind of content players post (STORE.md). A report can now name the
-- comment, and it keeps the words as they were when reported: the author can
-- rewrite or delete a comment, and a report that pointed at an empty row would
-- say nothing to whoever reads it.
--
-- Still a row somebody reads in the dashboard, still write-only for players:
-- the insert policy of 20261011150000 (reporter is the caller) covers it.

ALTER TABLE "public"."reports"
    ADD COLUMN "comment_id" "uuid",
    ADD COLUMN "comment_text" "text",
    ADD CONSTRAINT "reports_comment_text_length_check" CHECK ((("comment_text" IS NULL) OR ("char_length"("comment_text") <= 300))),
    -- A comment deleted after being reported must not erase the report.
    ADD CONSTRAINT "reports_comment_id_fkey" FOREIGN KEY ("comment_id") REFERENCES "public"."comments"("id") ON DELETE SET NULL;
