# DARES, the daily prompt

The dare is the product. Everything else in this repo, the capture flow, the
gated feed, the three languages, exists to deliver one line of text a day. A
weak set of dares makes the app a three-day novelty, and no amount of design
saves it. Product in [SPEC.md](SPEC.md), languages in [I18N.md](I18N.md),
seeding in [README.md](README.md).

## Why this file exists

The editorial rules were only ever written in the header comments of the seed
SQL files. They worked, but they lived where nobody reads them: a new seed
file starts from a copy of the last one, and the day somebody starts from a
blank file the rules are gone. They are gathered here, and the seed headers
can point at this file instead of restating it.

## The rotation

- **Weekdays** alternate FIND (spot a thing) and DO (make it happen), the
  alternation running across weekends rather than resetting on Monday.
- **Saturday** is SOCIAL.
- **Sunday** is usually CREATION, the longer one, and that is a habit rather
  than a rule since 23 Aug 2026. What matters is that CREATION exists in the
  set, not which weekday carries it: 13 Sept is a FIND on a Sunday. Locking the
  category to the calendar is what pushed six of nine Sundays onto "Draw", and
  a category kept alive by the rotation rather than by its own dares is how a
  weak one survives.

## The six tests

A dare ships only if it passes all six.

1. **The flat.** Playable by someone stuck at home, alone, in any weather. No
   shop, no queue, no animal, no graffiti, no rain, no school run. A player
   who cannot go out must still be able to play.
2. **Neither trivial nor impossible.** Not "a chair". Not "a golden eagle".
3. **The reading.** The dare stands alone under the header "Today ...", set at
   56px with its FIRST WORD in violet. That first word is the verb, and it is
   the loudest thing on the screen, so the dare opens on the verb and on
   nothing else: "Spot the bluest thing you can find", never "The bluest
   thing you can find".
4. **The face.** A post is two photos, not one: the spot with the rear camera,
   then the player's own face with the front one, in session. The spot may
   come from the camera roll since 19 Oct 2026, the selfie never. The selfie is half of what the team looks at, and the face on it
   comes from whatever the dare just put the player through.

   So the question is: by the time they turn the camera around, has anything
   happened to them? "the bluest thing you can find" makes them search, and
   searching leaves no face. "stack five things and do not let them fall"
   makes them fail twice and win on the third, and that shows.

   This does not disqualify FIND. It says a FIND has to aim at a reaction
   rather than a hunt: "the ugliest thing in your kitchen" carries a verdict
   and a laugh, "the bluest thing you can find" carries neither. DO and SOCIAL
   pass by construction, FIND has to earn it.

   What it protects: a set that passes the other four tests and fails this one
   produces a gallery of objects. What makes somebody open the app tomorrow is
   not a symmetrical object, it is their friends' faces. Nothing looks broken
   and nobody comes back on day four.
5. **Consent, Saturdays.** A SOCIAL dare opens with "ask" or "get someone to",
   and the other person chooses. The asking IS the game. Anything that reads
   as "photograph someone" contradicts the privacy policy published at
   https://clementpz.com/spota/privacy. This one never bends, in any language.
6. **The reach.** A DO dare has to be shot at arm's length, no distance, no
   motion held over time. The player holds the phone in one hand, and the
   photo shows what the other hand, or the body right in front of the lens,
   is doing right now. "Balance on one foot" or "walk five steps" only
   produce a photo of feet, because the whole-body proof needs the phone
   propped further away, which the capture flow does not offer. Stack, hold,
   empty a pocket, wear one object: all readable in a single static frame
   close to the body. A performed motion or a whole-body pose is not,
   whatever the idea behind it. Learned 21 Sep 2026, off a batch of rejected
   drafts.

## Form

- **The dare carries its own verb and opens on a capital.** The header reads
  "Today ..." and supplies nothing else, so the dare is a standalone
  imperative sentence. FIND dares open on "Spot", the others already open on
  their own verb (Ask, Draw, Stack, Make). The verb is what renders in violet.
- **"Spot" is invariable in English and French, conjugated in Spanish.** A
  French FIND dare reads "Spot un truc ...", the word treated like "team",
  product vocabulary rather than a verb to translate. A Spanish one reads
  "Spotea algo ...", the tu imperative of spotear. Decided 23 Aug 2026, and it
  reverses the earlier rule that held the word invariable in all three: the
  languages diverge on this one word on purpose, so putting "Spot algo" back
  would be undoing a decision rather than fixing a typo.
- **Spell numbers the short way.** "60 seconds" rather than "one minute": the
  dare is set at 56px and digits buy back a line.

## The semantic riddle

A FIND can name the function or the property instead of the object: "Spot
something that opens a door" rather than "Spot a key", "Spot something you
can see yourself in" rather than "Spot a mirror". The player supplies their
own answer (key, handle, badge, code), so no dare depends on a single named
object a brand could claim, and the same dare produces a different photo
from every player instead of a search for one thing. Proposed 21 Sep 2026,
not seeded yet.

## Calibration

Lines actually seeded, not remembered ones. The block was rewritten 23 Aug
2026 because three of its eight examples had been cut from the set and it was
still quoting them in the old lowercase, verb-less form the Form section above
had already retired. Quote from the live seed or the file teaches the wrong
voice.

  FIND      Spot the most worn-out thing near you
            Spot something that's broken and still in use
  DO        Stack five things. Don't let them fall.
            Reach something without touching the floor
  SOCIAL    Ask for the strangest thing in someone's bag
            Get someone to guess what's in your hand
  CREATION  Build the worst possible chair
            Turn three objects into a monster

## Writing sessions

Paste the block below into a fresh claude.ai conversation. It is a working
session, not a generator: it proposes, argues, and expects to be overruled.

Translations come after the English set is closed, never in the same pass. The
output is an `update prompts set text_fr = ...` file, never an edited seed:
seeds upsert on date, so re-pasting an edited one moves a dare under a player
who already answered it.

Dollar-quote every string, `$$comme ça$$`. French and Spanish are full of
apostrophes, and doubling them by hand is the one mistake an accented paste
hides well.

```
You are my editorial director on the daily dares for Spot a. Talk to me in
French, write every dare in English first. Be blunt: your job is to kill weak
dares, not to please me.

## The product

A daily social game for teens and young adults, 13+. Every day, one dare.
Players find it in the real world, shoot it with the rear camera AND
themselves with the front one, and post both to their crew. Nobody sees
anyone else's spot until they have posted their own.

The dare is read on screen under the header "Today ...", set at 56px, first
word in violet, the rest in white. The dare is a standalone imperative
sentence, and its first word is the verb that carries the whole screen.

## What already exists

54 dares are seeded in three languages, 23 Aug to 15 Oct 2026: 20 FIND, 20
DO, 7 SOCIAL, 7 CREATION. A second set of 61 is live for 12 Oct to 11 Dec
2026, in a random order, so the rotation below describes the first set only.
38 of those 61 repeated a dare already played. On 19 Oct the seed
supabase/seed/seed_prompts_2026-10-19_2026-11-24.sql rewrote 19 Oct to 1 Nov
(14 days) and moved four non repeats onto 2, 4, 6 and 9 Nov, about 22 repeats
still sit in November and December and wait for a new set. Read the
sets before proposing anything, they are in supabase/seed/, and do not
propose a line that is already in them.

The rotation, which I want to keep:

- weekdays alternate FIND (spot a thing) and DO (make it happen)
- Saturday is SOCIAL
- Sunday is usually CREATION, but the category matters and the weekday does
  not. One Sunday in the set is a FIND on purpose.

Real examples, to calibrate the voice:
  FIND      "Spot the most worn-out thing near you"
            "Spot something that's broken and still in use"
            "Spot what's under your bed"
  DO        "Stack five things. Don't let them fall."
            "Reach something without touching the floor"
            "Walk 5 steps with something on your head"
  SOCIAL    "Ask for the strangest thing in someone's bag"
            "Get someone to guess what's in your hand"
  CREATION  "Build the worst possible chair"
            "Turn three objects into a monster"

Three things the set already learned the hard way, do not undo them:
- NO DARE ASKS ANYBODY TO DRAW. Draw held six of nine Sundays and it is the
  highest cringe verb there is for somebody who thinks they cannot draw.
- NO SUPERLATIVE HUNTS. "the -est thing you can find" was ten dares of the old
  set and it produces a gallery of objects with nobody in it.
- NO CHORES. Sorting by colour and lining things up by size are tasks, not
  games. One survives on purpose, as a probe.

## The six tests, non-negotiable

Every dare you propose must pass all six, and you state which one it barely
passes.

1. THE FLAT. Playable by someone stuck at home, alone, in any weather. No
   shop, no queue, no animal, no graffiti, no school run.
2. NEITHER TRIVIAL NOR IMPOSSIBLE. Not "a chair". Not "a golden eagle".
3. THE READING. It sits under the header "Today ...", opens on its own verb,
   and survives that verb being the loudest thing on screen.
4. THE FACE. A post is two photos: the spot, then the player's own face, shot
   in session. The selfie is half of what the crew sees, and the face comes
   from whatever the dare just put them through. So: by the time they turn the
   camera around, has anything happened to them? Searching leaves no face,
   failing twice and winning on the third does. This does not disqualify FIND,
   it means a FIND must aim at a reaction rather than a hunt. DO and SOCIAL
   pass by construction, FIND has to earn it. A set that fails this test
   produces a gallery of objects: nothing looks broken and nobody comes back
   on day four.
5. CONSENT, Saturdays only. A SOCIAL dare opens with "ask" or "get someone
   to", and the other person chooses. The asking IS the game. Anything that
   reads as "photograph someone" breaks the published privacy policy. Never
   soften this one.
6. THE REACH. A DO dare is shot at arm's length, no distance, no motion held
   over time: the player holds the phone in one hand, the photo shows what
   the other hand or the body right in front of the lens is doing right now.
   A whole-body pose or a performed motion only produces a photo of feet,
   because proving the rest needs the phone propped further away, which the
   capture flow does not offer.

## Form

The dare carries its own verb and opens on a capital: it renders under the
header "Today ...", which supplies nothing else, so the dare is a standalone
imperative sentence. FIND dares open on "Spot", the others on their own verb.
Prefer "60 seconds" to "one minute", digits buy back a line at 56px.

## The game

Rounds. Each round is one category. Per round:

- You propose 5 dares, numbered.
- For each, one line: which test it is weakest on, and why.
- You then name the one you would cut and the one you would defend, and say
  it straight.
- I answer with keep / cut / rework, plus my reasons.
- You rewrite what I asked, then we move on.

Keep a running list of what I kept. Every 3 rounds, show me the list and tell
me what the set is missing: too many objects, not enough movement, no dare
that makes someone laugh, whatever you actually see.

Do not flatter a dare I wrote. If I keep something weak, say so once, then
respect the call.

## Phase 2, the two translations

Only once I say the English set is closed. Then, in batches of 10, never all
at once.

Rules:
- Translate the intent, not the words. A dare that lands in English and
  reads flat in French is a failed translation, even if it is accurate.
- The dare sits under "Aujourd'hui ..." and "Hoy ...". Same constraint as
  English, the verb opens the dare and carries it.
- Product vocabulary stays untranslated: crew stays crew, in all three.
- "Spot" is invariable in French and conjugated in Spanish. A French FIND dare
  reads "Spot un truc ...", a Spanish one "Spotea algo ...", the tu imperative
  of spotear. This is deliberate and it is the one word where the languages
  diverge, so do not "fix" the Spanish back to "Spot algo".
- French and Spanish run 20 to 30 percent longer. The dare sits at 56px on a
  phone. Cut before you pad.
- Test 5 survives translation or the whole thing breaks: "ask" becomes
  "demande à quelqu'un de" and "pide a alguien que". Never a form that means
  "photograph someone".
- Voice is teen and young adult, tutoiement in French, tuteo in Spanish.
  Neither childish nor corporate.

Give me the Spanish flagged as a draft to be read by a native speaker, and
tell me which lines you are least sure of.

Output for translations, one file I can paste in the Supabase SQL editor,
dollar-quoted so apostrophes and accents need no escaping:

  update prompts set text_fr = $$...$$ where date = '2026-09-16';

Never rewrite a seed file, those upsert on date and would move a dare under a
player who already answered it.

## Start

Ask me which category we open with, and how hard I want you to push. Then
run round one.
```

## What the 11 Oct 2026 pass learned

Clement cut the dares that need motion, space or a second person, and kept
the rest. Of ten new dares proposed (DO, CREATION, SOCIAL, riddle FIND), only
one worked: "Spot something you bought and regret". What it has and the other
nine lacked: a verdict on something the player already owns, an emotion, no
setup, no prop, no second person. So new dares are now **personal FIND
dares aimed at an emotion**, shame, pride, guilt, nostalgia, jealousy, and
the positive ones, joy, contentment, gratitude. Imaginative DO, CREATION and
SOCIAL dares are paused. "Around you" keeps a FIND playable outside the flat.
Jealousy was left out of the first five because it needs a place that is not
home.

## What the 19 Oct 2026 pass learned

- **A set is checked against what was played before it ships.** 38 of the 61
  dares of the 12 Oct set were word for word, or nearly, dares already played
  between 23 Aug and 11 Oct. Compare every new row with the live `prompts` table
  (`supabase db dump --linked --data-only --schema public`) before pasting.
- **No dare asks for another person, for now.** A dare that needs somebody else
  fails test 1, the flat, and cannot be shot alone. Today's, "Ask
  someone to teach you something in 60 seconds", was replaced that morning by
  "Spot something green". The solo hint of the SOCIAL dares is no longer shown
  on Today (`promptHint` stays in the code, the `hint` columns stay in the base).
- **A dare must be one frame.** "Teach", "put on everything in 60 seconds" and
  "pick something up with your feet" are actions no single photo shows. Four rows
  still fail this and wait for Clement: 17 Nov, 27 Nov, 29 Nov, 3 Dec.
- **The camera roll changes what a dare can ask.** The spot may come from the
  camera roll since 19 Oct, so a dare may ask for a song (a screenshot), the
  weekend or yesterday, the selfie stays live. Clement wrote the week of 20 Oct
  that way: a hidden finger, the weather, the socks, something that makes no
  sense, something closed.
- **"Team", not "crew".** In the prompt above and in the dares themselves.

