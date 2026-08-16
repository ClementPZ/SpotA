-- SpotA, daily prompts, 2026-09-16 to 2026-10-15.
-- Picks up exactly where seed_prompts_august.sql stops, so the closed test
-- cannot run out of dares mid-flight. An empty Today reads like a feed bug,
-- which is the worst thing a tester can meet on day one.
-- One row per date, written by hand (SPEC section 8, no generator in v0).
-- Paste in the Supabase SQL editor. Idempotent, re-running it is safe.
--
-- Same rotation as the August file, continued without a break:
--   weekdays  alternate FIND (spot a thing) and DO (make it happen), the
--             alternation running across weekends rather than resetting
--   Saturday  SOCIAL, and consent is the dare itself, never "shoot someone"
--   Sunday    CREATION, the longer one
-- 15 Sept was a DO, so 16 Sept picks up on FIND.
-- SOCIAL prompts always start with "ask" or "get someone to". That is
-- deliberate: the privacy policy promises no photographing anyone who does
-- not want it, so the asking has to be the game rather than a footnote.
-- Rule for the closed test: a prompt must be findable by anyone, anywhere,
-- in any weather. Nothing that needs a shop, a queue, an animal, graffiti,
-- rain or a school run. A player stuck at home must still be able to play.
insert into prompts (date, text) values
  ('2026-09-16', 'the most worn-out thing near you'),
  ('2026-09-17', 'line up five things by size'),
  ('2026-09-18', 'something that does not match its surroundings'),
  ('2026-09-19', 'ask someone to hand you the strangest thing in their bag'),
  ('2026-09-20', 'draw the last thing that made you laugh'),
  ('2026-09-21', 'write a word using objects only'),
  ('2026-09-22', 'the best texture within arm''s reach'),
  ('2026-09-23', 'make a straight line out of ten things'),
  ('2026-09-24', 'something round that is not a wheel'),
  ('2026-09-25', 'make two objects look like they are talking'),
  ('2026-09-26', 'ask someone to draw you in ten seconds'),
  ('2026-09-27', 'make a tiny sculpture from what is in your pocket'),
  ('2026-09-28', 'something with a number on it'),
  ('2026-09-29', 'make a pattern and photograph it from above'),
  ('2026-09-30', 'something that has been repaired'),
  ('2026-10-01', 'put something where it has never been'),
  ('2026-10-02', 'the softest thing you can find'),
  ('2026-10-03', 'get someone to swap one object with you'),
  ('2026-10-04', 'draw your morning as one shape'),
  ('2026-10-05', 'turn something upside down and make it look right'),
  ('2026-10-06', 'a handwritten word somewhere'),
  ('2026-10-07', 'make a bridge between two chairs'),
  ('2026-10-08', 'the tallest thing you can see from where you stand'),
  ('2026-10-09', 'wear something that is not clothing'),
  ('2026-10-10', 'ask someone to show you the oldest thing they carry'),
  ('2026-10-11', 'make a paper hat and wear it'),
  ('2026-10-12', 'something nobody else in your crew will find'),
  ('2026-10-13', 'fill the frame with one colour'),
  ('2026-10-14', 'a door you have never opened'),
  ('2026-10-15', 'make something look bigger than it is')
on conflict (date) do update set text = excluded.text;
