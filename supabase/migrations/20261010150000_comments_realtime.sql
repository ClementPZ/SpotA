-- Comments appear live, 10 Oct 2026. The comments table joins the realtime
-- publication so a phone showing a spot hears a new, rewritten or deleted
-- comment as it happens, instead of reading the thread once when the page
-- opens. Realtime applies the select policy, so a player only hears the
-- comments of their own crew. Additive, nothing already there changes.

ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."comments";
