# SpotA, product spec

What the product is and the rules that do not move. Current state lives in
[HANDOFF.md](HANDOFF.md), working rules in [CLAUDE.md](CLAUDE.md), the visual
system in [DESIGN.md](DESIGN.md), the language plan in [I18N.md](I18N.md).

## 1. Concept

A daily social game. Every day one dare, "spot a ___". Players find the
target in the real world, photograph it, and post to their crew. Nobody sees
anyone else's spot until they have posted their own.

Teens and young adults, 13+. The guiding constraint is leanness.

## 2. The loop

Open the app, read today's prompt, go find the thing, shoot it (rear camera
on the target, front camera on yourself), post, and the crew feed unlocks.

## 3. The core mechanic: a gated feed

You do not see anyone else's spot until yours is in. That withholding is the
engine of daily engagement, the BeReal lever.

It is enforced **client-side only**. RLS lets any member read every spot in
their group, so the gate falls to anyone hitting the API directly. This needs
a decision before the app reaches external testers.

## 4. Locked decisions

- **Identity** is anonymous auth. No account, no email.
- **Joining is a typed invite code**, and the code is the only routing there
  is: `join_group` resolves it to a row in `groups` and that row becomes the
  player's crew. Stored uppercase, because the function matches on
  `upper(p_code)`, so the case a tester types has never mattered.
- **One crew per player at a time.** `players.group_id` is a single column and
  every policy reads `current_group_id()`, so belonging to two at once is not
  a state the schema can hold. The switcher re-joins with the other code,
  which MOVES the player and puts the spots they left behind out of reach
  until they come back.
- **No global community.** It would put minors in front of strangers, dilute
  the BeReal lever that makes the crew feed worth unlocking, and hand
  anonymous accounts a votable leaderboard.
- **No kick in v0.** Removing a player is a manual SQL update. A real kick
  would also need a banned-players table read by `join_group`, otherwise the
  player just types the code again.
- **In-session capture only.** No gallery import, the point is that you went.
- **Two separate images, not a composite.** `spot_url` and `selfie_url`, and
  a tap swaps which one is full screen.
- **The selfie is mandatory**, decided 19 Aug 2026. Two images is the concept,
  and the review screen used to offer "Add selfy" as a choice, so half of it
  was skippable. The rear shot now chains straight into the front camera and
  Share is guarded on the pair. The cost is real and worth watching over a
  14 day test: a player too shy to shoot themselves used to post anyway, and
  now does not.
- **The app is in English, French and Spanish.** The player picks on Today and
  the choice is kept on the device, the phone's language being the default.
  The dares follow the same choice, English standing in wherever a translation
  is missing. This reverses the original English-only call, I18N.md.

## 5. Screens

- **Onboarding**: the invite code typed in, anonymous auth, display name,
  self-declared 13+ age gate, join crew. A wrong code is never judged on the
  client, `join_group` is the one place that can answer it.
- **Today**: the prompt, large. Either not done yet, with a "Go spot it" CTA,
  or done, which unlocks the feed.
- **Capture**: rear camera on the target first and it is mandatory, then the
  front camera flips to you, then review and share. Geotag optional.
- **Crew page**: the feed, grouped by day. A long press on the crew name opens
  the switcher, behind a one-time unlock code. It lists what THIS DEVICE has
  joined, the base carrying no join history, and it masks an interface rather
  than granting anything, `kCrewSwitchUnlockCode` in config.dart.
- **Member page**: one photo full screen, the other inset, a tap swaps them.
  The selfy view turns the whole screen lime while the spot view stays violet,
  so the screen takes the colour of whatever it is showing.
- **Rules**, between Joined and Today, and again from the profile. The game
  used to be explained only in the invite message, which nobody re-reads once
  they are in.
- **Profile**, off Today: pseudo, crew, daily nudge, rules. A mistyped pseudo
  used to be carried for the whole test with no way to fix it.

## 6. Game mechanics

Each one rewards a fact about play at community scale, never a private
preference. That last one is what favourites are for.

- **Peer validation** answers "is this really today's prompt?". One vote per
  player per spot, never on your own. My vote and the crew's verdict are
  deliberately separate, a threshold turns the second one on. **The threshold
  is 2**: 10 testers at half participation leave 4 possible voters, so 2 is
  reachable without being automatic.
- **`1ST SPOT`**: first in the community to spot a given prompt.
- **`TOP SPOT`**: most upvoted on a prompt. One upvote per player per prompt,
  and casting it elsewhere moves it rather than adding a second.
- A spot can earn both badges but wears a single frame, `TOP SPOT` winning.
- **Favourite**: a private bookmark, invisible to everyone else.
- **Free spot**: a capture outside today's prompt. Excluded from every
  distinction, since without a prompt there is no contest to win. **One a
  day.** The button carries the allowance, "Free spot (0/1)", then a real
  countdown once spent. The reset is local midnight, so a flat "24 hours"
  would be wrong for anyone who did not spend their last one at midnight.
- **The crew counter on Today**: how many crew members are already in on
  today's prompt, hidden at zero. It reads BEFORE you post, which is the
  point, and it is the lever the whole test is meant to measure. It does make
  the client-side-only gate visible, which is accepted.

Every implementation call lives as a comment next to the code it explains, the
one place it cannot go stale: the ranking queries and the tie break in
[rankings.dart](lib/rankings.dart), the atomic `set_upvote` RPC in
[member.dart](lib/screens/member.dart), the threshold and the two caps in
[config.dart](lib/config.dart), and the two-stage permission dance in
[notifications.dart](lib/notifications.dart). **None of it has been tested
with real players.**

## 7. Data

`supabase/migrations/` is the source of truth, not this document. The
invariants:

- One spot per player per prompt, per crew.
- One upvote per player per prompt.
- A **private** Storage bucket served through signed URLs. Never a public
  bucket, the audience includes minors.
- A player reads only the spots of their own group (RLS), and only the photos
  of their own group (Storage path scoping). Both, or two crews are not sealed.

## 8. Prompts

One row per date, written by hand. No generator in v0.

Prompt design is the actual product. A good prompt is neither trivial nor
impossible: "a yellow door", "someone reading a paper book".

## 9. Distribution

App Store and Google Play eventually. The starting phase is testing, not
public release.

- **Android**: `flutter build apk` and sideload for internal testing. Free
  and immediate.
- **iOS**: TestFlight. Apple Developer account at 99$/year, and building the
  IPA needs a Mac.
- **Google Play**, on an account created after 13 Nov 2023: a closed test is
  mandatory before production access, minimum 12 opted-in testers for 14
  consecutive days. Start it early, it is the longest path.

**Store-ready gate**, required before any public submission. A closed-crew
model counts as light UGC, not public-feed moderation, but the floor is still
block a user, report content or a user, published privacy policy, published
terms, and the 13+ age gate.

The non-negotiable part is the minors dimension. This is a photo app aimed at
13+, where endangerment content is never acceptable. Re-read both stores'
current wording before submitting. France requires no hard age verification
today, but the duty of care stands regardless.

## 10. Product backlog (decided, not built)

- **Streak**: intended from day one, never implemented. No trace in the code.
- **Clue**: a hint in white under the prompt title. Needs a migration and
  hand-written content for every day.

Open technical work, none of it started:

- **No image cache**, and `cached_network_image` is NOT the drop-in fix it
  looks like: the feed signs a fresh URL per photo per refresh, so a
  URL-keyed cache never hits. Keying on the storage path is real work.
- **No in-app account deletion, and no leaving a crew.** Tolerated in
  TestFlight, refused at App Store submission for any app that creates
  accounts. Deletion is by email today and the privacy policy says so. The
  profile screen is the obvious home for both.
- **Notification when a crew member posts**, asked for 19 Aug 2026 and not
  built. It cannot be local: the device has no way to learn that somebody
  else posted. It needs an APNs key, a device token stored per install, an
  Edge Function on insert into `spots`, and an App Privacy label update, a
  push token being an identifier. The crew counter on Today stands in for it.

## 11. Out of MVP scope

Remote push, sponsored prompts, a local feed, levels and progressive
difficulty, a global community, matching, full public-feed moderation.

Reactions shipped 10 Sep 2026, HANDOFF.md. Comments moved to V2 planning
16 Sep 2026, V2.md.

One exception, decided 16 Aug 2026 for the closed test. A **local** daily
reminder at 12:30 is in scope, scheduled on the device by
`flutter_local_notifications`, see `lib/notifications.dart`. It exists so the
ritual does not depend on someone sending a message every morning. The copy is
generic because the device does not know the prompt text.

Remote push stays out, and the reason is cost, not taste. It needs an APNs
key, Firebase, a device token table and a scheduled Edge Function, and the
token would add a device identifier to the App Store privacy label. The local
route needs none of that. Revisit only once the test proves the ritual holds.

## 12. Known risks

- **Retention.** Daily photo apps have a known failure mode: novelty burns
  off and the ritual becomes a chore. That gets validated, not coded.
- **Cold start.** With no community on day one, the crew *is* the loop, so
  everything rides on the invite.
- Prompt design carries more value than the build itself.
