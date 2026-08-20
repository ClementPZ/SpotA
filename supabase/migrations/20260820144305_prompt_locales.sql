-- SpotA, French and Spanish for the daily dares.
--
-- The closed test opens on English, French and Spanish at once, so the dares
-- have to exist in three languages before it does (I18N.md).
--
-- Two columns rather than a prompt_translations table. The textbook answer is
-- the table, and it is the wrong one here: three fixed languages, an extra
-- join on the hottest query in the app, and one more RLS policy to write and
-- get right. Columns cost this migration and no policy, and a bad dare stays
-- fixable from the SQL editor mid-test without a rebuild.
--
-- Both nullable, English `text` stays the fallback. That is deliberate: a
-- missing translation must degrade to English rather than to an empty screen,
-- and it lets the rows be filled language by language.
--
-- No RLS change needed. prompts_select_all reads `using (true)` at table
-- level, with no column list, so the new columns are covered by it already.

alter table prompts add column if not exists text_fr text;
alter table prompts add column if not exists text_es text;

comment on column prompts.text_fr is 'French dare. Null falls back to text.';
comment on column prompts.text_es is 'Spanish dare. Null falls back to text.';
