-- SpotA, the solo fallback line under a dare.
--
-- Every SOCIAL dare assumed a second person was standing there. A player home
-- alone on a Saturday had nothing to do, and the failure was invisible: the
-- screen looked fine, the dare was simply unplayable. That breaks test 1 of
-- DARES.md, the flat, which the whole set is supposed to respect.
--
-- The fix is not to soften the asking. The asking IS the game, and test 5, the
-- consent rule, never bends: a SOCIAL dare opens on "Ask" or "Get someone to"
-- and the other person chooses. So the dare is unchanged and a second, quieter
-- line carries the way out for whoever is alone.
--
-- A column rather than an inline clause in `text`. Inline was the cheap option
-- and it was rejected: it grows the dare by a fifth on a line already set at
-- 56px, and Spanish runs 20 to 30 percent longer than English before the
-- clause is even added. A separate column lets the client render it small,
-- under the dare, and lets it be absent without leaving a dangling ", or".
--
-- Three columns, same shape and same reasoning as 0012_prompt_locales.sql.
-- All nullable, and null means the dare has no fallback and nothing renders.
-- Unlike text_fr and text_es there is no English fallback here: a hint shown
-- in the wrong language is worse than no hint, since it is the optional half
-- of the screen. The client renders hint_fr or hint_es only when it has one.
--
-- No RLS change needed. prompts_select_all reads `using (true)` at table level
-- with no column list, so the new columns are covered by it already.

alter table prompts add column if not exists hint text;
alter table prompts add column if not exists hint_fr text;
alter table prompts add column if not exists hint_es text;

comment on column prompts.hint is 'Solo fallback, shown small under the dare. Null renders nothing.';
comment on column prompts.hint_fr is 'French solo fallback. Null renders nothing, it does NOT fall back to hint.';
comment on column prompts.hint_es is 'Spanish solo fallback. Null renders nothing, it does NOT fall back to hint.';
