# SpotA, product spec

**Naming, 19 Oct 2026**: the product says "team" in every language (CLAUDE.md,
Words). Code names, tables and migrations keep `crew`.

What the product is and the rules that do not move. Current state lives in
[HANDOFF.md](HANDOFF.md), working rules in [CLAUDE.md](CLAUDE.md), the visual
system in [DESIGN.md](DESIGN.md), the language plan in [I18N.md](I18N.md).

## 1. Concept

A daily social game. Every day one dare, "spot a ___". Players find the
target in the real world, photograph it, and post to their team. Nobody sees
anyone else's spot until they have posted their own.

Young adults, 16+. The guiding constraint is leanness.

## 2. The loop

Open the app, read today's prompt, go find the thing, shoot it (rear camera
on the target, front camera on yourself), post, and the team feed unlocks.

## 3. The core mechanic: a gated feed

You do not see anyone else's spot until yours is in. That withholding is the
engine of daily engagement, the BeReal lever.

It is enforced **client-side only**. RLS lets any member read every spot in
their group, so the gate falls to anyone hitting the API directly. This needs
a decision before the app reaches external testers.

## 4. Locked decisions

- **Identity** is an account, Sign in with Apple or an email code, no
  password (account.dart). It replaced anonymous auth on 11 Oct 2026 (V2.md,
  block B), because a friend graph has to survive a reinstall. A closed test
  player's anonymous account is upgraded in place by linking an identity, which
  keeps its id and so its spots.
- **A team is the friends a player accepted**, one invite link per friend, one
  edge in `friendships`. `accept_invite` takes the link's code, adds exactly one
  edge and refuses past 15 friends on either side. Nobody is friends with the
  friends of a friend. Every policy reads `crew_ids()`, the caller plus their
  friends, and the audience of a spot is recomputed on read.
- **No global community, no discovery.** No search, no directory, no public
  profile, no suggested people. It would put young players in front of
  strangers and dilute the BeReal lever that makes the team feed worth unlocking.
- **Safety is in the app**: remove a friend, block a player (one function, it
  also removes the edge and forbids the invite), report a spot (a row read by
  hand), delete the account (the `delete-account` function, which also removes
  the files).
- **The selfie is captured in session, the spot may come from the camera
  roll.** Until 19 Oct 2026 both were in session only, "the point is that you
  went". Clement lifted it for the spot that day: some dares cannot be shot on
  the spot (a song on repeat, a photo of yesterday). The face stays live.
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

- **Onboarding**: the self-declared 16+ age gate, Sign in with Apple or an
  email code, a display name. An invite link opened on the way in is kept and
  offered once the player has a name, `accept_invite` being the one place that
  can answer it. A player whose link did not reach the app (the iOS paste
  prompt refused at the first launch, something else copied since) has "I have
  an invite link" on the name screen, which reads the clipboard on the tap.
  After the rules, every new player meets the invite friends step (build 23): "Invite your friends", their own invite link through the share sheet, or "Not now". A share that goes through moves on to Today, a closed sheet keeps them there. It shares the join page link, never a TestFlight or store link, which has no inviter code.
- **Today**: the prompt, large. Either not done yet, with a "Go spot it" CTA,
  or done, which unlocks the feed.
- **Capture**: rear camera on the target first and it is mandatory, then the
  front camera flips to you, then review and share. Geotag optional.
- **Team page**: the feed, grouped by day, and the home of the app (13 Oct).
  A player who already spotted today lands on it straight after the opening,
  one who has not sees the dare first, spots, gets the SPOTTED moment (the
  word and a hundred of the day's emoji) and then lands on it. There is no
  Today to go back to. Under the feed, Invite a friend (secondary) and the
  free spot (tertiary).
- **Member page**: one photo full screen, the other inset, a tap swaps them.
  The selfy view turns the whole screen lime while the spot view stays violet,
  so the screen takes the colour of whatever it is showing.
- **Rules**, between Joined and Today, and again from the profile. The game
  used to be explained only in the invite message, which nobody re-reads once
  they are in.
- **Profile**, off the team page: pseudo, language, six notification switches
  ("Today's dare is in", a team member posts, comments and reactions on my post,
  comments and reactions on a post), rules, sign out. A mistyped pseudo used to
  be carried for the whole test with no way to fix it. When notifications are
  off at the OS level a line on top turns them on, notification_ask.dart.
- **Team page**, 19 Oct 2026: the friends of the player with a remove action, a
  secondary "Invite friends" and a tertiary "Got it". Reached from the three dot
  menu of the team page (Team, Profile, Rules) and from its title. It used to be
  a section of the profile.

## 6. Game mechanics

Each one rewards a fact about play at community scale, never a private
preference. That last one is what favourites are for.

- **Peer validation** answers "is this really today's prompt?". One vote per
  player per spot, never on your own. My vote and the team's verdict are
  deliberately separate, a threshold turns the second one on. **The threshold
  is 2**: 10 testers at half participation leave 4 possible voters, so 2 is
  reachable without being automatic.
- **`1ST SPOT`**: first in the community to spot a given prompt.
- **`TOP SPOT`**: most reactions on a prompt, a slay counting two, the number
  the reactions pill shows. Comments and reactions on comments do not count.
  Clement's call 21 Oct 2026, it counted distinct people before, and the
  upvote before that (reactions replaced it on 10 Sep).
- A spot can earn both badges but wears a single frame, `TOP SPOT` winning.
- **Favourite**: a private bookmark, invisible to everyone else.
- **Free spot**: a capture outside today's prompt. Excluded from every
  distinction, since without a prompt there is no contest to win. **One a
  day.** The button carries the allowance, "Free spot (0/1)", then a real
  countdown once spent. It comes back at 19:00 and at local midnight
  (`kFreeSpotRechargeHour`), never more than one at a time: spent before 19:00
  it is back at 19:00, spent after it, back at midnight.
- **The team counter on Today**: how many team members are already in on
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

- One spot per player per prompt, live ones only (`archived` spots are the
  doubled dares of the friend graph migration).
- One upvote per player per prompt.
- A **private** Storage bucket served through signed URLs. Never a public
  bucket, the audience includes minors.
- A player reads only the spots of their friends (RLS, `crew_ids()`), and only
  the photos of their friends (Storage path scoping, tightened by
  `20261015120000_access_hardening.sql`, applied 19 Oct 2026). Both, or two
  teams are not sealed.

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

**Store-ready gate**, required before any public submission. A closed-team
model counts as light UGC, not public-feed moderation, but the floor is still
block a user, report content or a user, published privacy policy, published
terms, and the 16+ age gate.

The non-negotiable part is the minors dimension. This is a photo app aimed at
16+, where endangerment content is never acceptable. Re-read both stores'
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
- **No published terms.** The store-ready gate (section 9) asks for them, the
  privacy policy is live and a terms page is not. Account deletion and leaving
  a team (remove a friend) shipped on 11 Oct 2026, section 4.
- **Notification when a team member posts**: built 19 Oct 2026 (Push v3), on by
  default, one of six profile switches. The `notify` function sends it from a
  database webhook on insert into `spots`, only for an answer to the dare. The
  APNs token is in the App Store privacy label (STORE.md).

## 11. Out of MVP scope

Sponsored prompts, a local feed, levels and progressive difficulty, a global
community, matching, full public-feed moderation.

Reactions shipped 10 Sep 2026, HANDOFF.md. Comments moved to V2 planning
16 Sep 2026, V2.md. Reactions on comments come with build 24, Clement's call
21 Oct 2026: any emoji from a panel, one per player per comment, no push, and
they count for nothing else. Since build 28, Clement's call 23 Oct 2026, the
spot's five from a tap on the bubble, my own comment takes none from me.

**Notifications, what is in**, all behind the OS permission and the profile
switches. The dare of the day is a LOCAL notification at 11:55, armed on the
device for the next seven days with each day's own text. Everything else is
sent by one Edge Function, `notify` (APNs): the 19:00 reminder to a player who
has not posted, a slay on my spot (always on), a team member's answer to the
dare, a comment and a reaction, on my post or on a friend's. "Today's dare is in"
is one switch for the 11:55 and the 19:00. Reactions are held to one push an
hour per spot, nothing else is capped. A tap opens the post inside its day,
the team's other answers one swipe away, the comments shown for a comment.
From build 24, a player who has not posted today sees nothing through a tap,
yesterday's spots included: the tap opens the dare, a white line under its
button names what is waiting (who did what on whose spot), and posting opens
it, Clement's call 21 Oct 2026. The seven dare notifications are armed again
each time the app comes back to the foreground, a dare changed in the base
used to keep its old text on a phone left in the background. Decided over 15 Aug to 19 Oct 2026, it replaces the
earlier line "remote push stays out", which was a cost argument that the
test outgrew.

**Getting the permission**: iOS shows its dialog once, so the app explains first
(Today, after the rules), and after a refusal opens Settings once and watches
the way back. At most once a week and three times in all, notification_ask.dart.

## 12. Known risks

- **Retention.** Daily photo apps have a known failure mode: novelty burns
  off and the ritual becomes a chore. That gets validated, not coded.
- **Cold start.** With no community on day one, the team *is* the loop, so
  everything rides on the invite.
- Prompt design carries more value than the build itself.

## Moved from HANDOFF, 9 Dec 2026

Detail as it stood when HANDOFF.md was shortened, kept word for word. The
current state and the next moves live in HANDOFF.md.

- **The app says "team" in every language, never "crew"**, Clement 19 Oct (French feminine, Spanish masculine, CLAUDE.md Words). Code, tables and migrations keep `crew`. The verb is "post" in French and Spanish, the English imperatives and SPOTTED stay.
- **Every share is a picture and a bare link, no sentence**, and the spot card blurs both photos to make people come. The inviter's name travels in the link, not through the base: `peek_invite` answers signed in players only, on purpose.
- **An invite always goes through the join page, never a raw TestFlight or store link**: the page carries the inviter's code, and switching to the App Store is one constant, `BETA_LINK` in the portfolio's `joinShared.tsx`, no app release.
- **The invite friends step is shown to every new player**, Clement 19 Oct; a share that went through moves on, a closed sheet stays. **On every capture screen the primary is the bottom button** (DESIGN.md).
- **The spot may come from the camera roll, the selfie never**, so a dare may ask for a song or yesterday. **No dare asks for another person for now**, the solo hint is no longer shown.
- **Notifications are opt in by switch**, no daily cap, reactions held to one an hour per spot, the slay always on, the permission is asked once a week, three times in all.
- **Reactions replace the upvote**, 10 Sep, five emoji. **The top spot counts reactions**, a slay two, since 21 Oct (it counted distinct people); comments and their reactions never count. **Reactions on comments** take the spot's five from a tap on the bubble since build 28 (any emoji from a long press in 24 to 27), one per player per comment, none on my own, a push behind a switch off by default since 4 Nov; a long press on my own comment deletes it.
- **Nothing of the team through a notification before posting today**, Clement 21 Oct: the tap opens the dare with a line naming what waits, posting opens it. **A shared spot carries the sharer's invite link**; the "wake up your team" dare card keeps the bare `/spota` link, which opens the app on the day, Clement 22 Oct after build 24 sent invites to his own team. **Favourites are OFF** (`kFavoritesEnabled`), **the free spot is hidden on Today** (`kFreeSpotOnToday`), the flags are the way back. **Migrations go through the CLI**, seeds stay hand-pasted.
