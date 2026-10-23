# DESIGN, the visual system and its open questions

How Spot a looks and why. The calls that are settled, and the ones that are
not. Product in [SPEC.md](SPEC.md), current state in [HANDOFF.md](HANDOFF.md),
build and run in [README.md](README.md), languages in [I18N.md](I18N.md).

## Mix 3 foundations, 9 Oct

Brick 1 of the redesign, in [theme.dart](lib/theme.dart) and the badge in
[spot_tile.dart](lib/widgets/spot_tile.dart). The kit is the canvas page "Mix 3".
Three calls of Clement's, each one **reversing** a rule written above:

- **CTA labels uppercase**, see "Every CTA" below.
- **The secondary CTA is a white outline**, no longer violet. Any violet button
  from before is now that outline, filled or outlined.
- **TOP SPOT is sticker black text on pink**, not white as the kit draws it:
  white measured about 3.3:1 at that size, black about 6:1.

What changed: the ground is `#121014` and cards `#1A1720` instead of pure black,
Anton for titles, Space Grotesk for text and buttons, Work Sans for the capital
labels (`labelSmall`). The primary CTA is lime with a black 3 border, radius 26,
height 56; the quiet one is a 1 point hairline, radius 22, height 44. 1ST SPOT is
a lime tilted label, TOP SPOT a round pink pastille, one frame per spot with TOP
SPOT winning. `SpotSticker` and `MissionCard` exist and are used by the next
bricks, only the sticker is on a screen yet.

**Anton has one weight**, so titles are not w800 any more, and a font cannot
uppercase: each screen's title will do it when its brick lands. The zigzag under
the titles stays until then. The splash still writes TikTok Sans in
[splash.dart](lib/screens/splash.dart), it goes with its own brick.

## Mix 3 capture, 9 Oct

Brick 4, [capture.dart](lib/screens/capture.dart), off the canvas boards
"Capture, cible", "Capture, selfie" and "Capture review". Four things here
**reverse** a call written further down, so putting the old one back undoes a
decision:

- **The step pill says which camera is open**, "1 of 2 · the target" then
  "2 of 2 · you", not the accent colour of the title. The translucent title
  panel, its zigzag and the brand badge are gone from every capture stage.
- **The shutter is lime**, a lime ring around a lime disc with a black border,
  not the white blurred ring of 24 Aug.
- **Lime corner brackets replace the thin cross**, on the target only. The
  selfie stage has no aiming frame.
- **The review is a card on the dark ground**, not a full screen photo: the
  dare on a black chip, the other photo tilted over the corner, still tap to
  swap.

Back and close moved to a round button in the top bar, left. On the selfie
review that button throws the selfie away, so the old Back text button is gone.
The target stage shows the dare on a `MissionCard`, the selfie stage a lime
"Now, you." sticker and the target as a tilted thumbnail with a check.

**Kept although the canvas does not draw them**: the flash toggle, top right,
lime when armed on both stages, and the retake label naming the photo it
retakes ("Retake spot", "Retake selfy"), since the swap decides which one.
**Button order, Clement 19 Oct 2026**: on every capture screen the primary is
the bottom button and the retake sits above it, Retake then Validate selfy on
the selfie review, Retake spot or Retake selfy then Share on the last review.
**Drawn and not built**: the flip camera button on the selfie stage, the selfie
is front camera only.

Seen on the simulator: the sample screen, the selfie review, the review and
its swap. **Not seen**: both camera stages, so the bar over a live preview, the
brackets, the shutter and the selfie stage. Device only.

## Mix 3 team page and spot page, 9 Oct

Brick 5, off the canvas boards "Feed", "Page membre" in both views, "Spot,
réactions ouvertes" and "Spot, fil de commentaires". Files:
[feed.dart](lib/screens/feed.dart), [spot_tile.dart](lib/widgets/spot_tile.dart),
[member.dart](lib/screens/member.dart),
[comment_overlay.dart](lib/widgets/comment_overlay.dart). Each point below
**reverses** something written further down.

**The team page.**
- **The top bar is Today's**, [today_bar.dart](lib/widgets/today_bar.dart),
  with the team's name over "4 of 12", who answered today's dare out of the
  team. Rules and profile ride it as round icons. **The language switcher is
  not on this page any more**, it does not fit beside a title, it lives on
  the profile. The long press on the logo and title is gone (13 Oct).
- **A grid two cards wide**, Clement's call of 9 Oct night, **reversing** the
  one card per row of the first Mix 3 pass. An odd last card leaves its right
  half empty. A card is the target in a black
  sticker frame, 200 high, the selfie as a tilted thumbnail off its top left
  corner, TOP SPOT and 1ST SPOT as stickers off its top right. **No coloured
  frame round a distinguished spot any more**, the sticker says it.
- Under a card, what the team did with it: one chip with the emoji it took
  and the number of reactions, then the comment count. Nothing when there is
  nothing.
- A day opens on its label, pink for today and grey behind it, with the dare
  in capitals on the right.

**The spot page.**
- **No frame runs round the screen any more**, Clement's call of 9 Oct night,
  **reversing** the violet on the spot and lime on the selfie that the canvas
  drew: the violet border belongs to the opening alone. The title panel, the
  zigzag and the brand badge are gone. The owner's name is on a sticker, lime
  on the spot and violet on the selfie.
- **The page is rearranged**, Clement's call of 9 Oct night, **reversing** the
  first Mix 3 layout. Top left, the owner's name on its sticker, with the
  TOP SPOT and 1ST SPOT stickers under it. Top right, the reactions pill, only
  once somebody has reacted; a tap grows it downwards into the list of who
  reacted with what, me first, scrollable, a second tap folds it (build 24).
  A tap on somebody else's comment bubble opens the spot's wheel of five as a
  flat arc above it, the bubble lit over the dim (under it when the bubble
  sits too high), build 28; a tap on my own rewrites it, a long press on it
  asks to delete it; the reactions sit under the bubble as small black chips,
  mine ringed in lime. Bottom left, the last two comments, then the other
  photo as a tilted thumbnail with its lime swap badge. **Bottom right, one
  column, bottom to top: close, the thread, react, More** (three dots). The
  close is a rail disc like the others, no longer a button top right. **More is
  back**, Clement's call of 9 Oct night, **reversing** the "More and its labels
  are gone" of the first Mix 3 pass: tapped, the dots turn a quarter and every
  action grows leftwards into a pill with its name, and **delete shows beside
  the dots, on my own spot only**, still behind its confirmation and with no
  name. Closed, delete is out of sight again.
- The reactions are one black pill, a count in lime when I am in it. The last
  two comments show above the thumbnail as white bubbles, a tap opens the
  thread.
- **Five reactions**, nail polish and finger heart added. **The choices fan out
  on a circle again**, Clement's call of 10 Oct, **reversing** the tray of the
  night before: the same flying-out animation, but a half circle on the left of
  the react button, 104 points out, from 120 to 240 degrees so no choice lands
  on More or the thread button. White discs carrying the team's count, lime
  edged when mine. **It stays open until the cross or the dim closes it**, so
  several reactions are one visit. **Why reactions never registered in builds 6
  and 7**: the arc was drawn but dead to touch, an IgnorePointer wrapped the
  positioned layer and tested every tap against its own box at the top left of
  the screen, so each tap fell through to the dim and closed it. The follower
  is the outermost widget now, [member.dart](lib/screens/member.dart).
- **Share is a rail button on my own spot**, Clement's call of 10 Oct: an
  iOS share icon between More and react that opens the **standard iOS share
  sheet**. Own spots only, since a spot photo belongs to the team and a player
  sends out their own. **Since 13 Oct it sends the spot page drawn as a story
  picture**, `renderSpotCard` in [share_card.dart](lib/share_card.dart): the
  spot as a tilted sticker, the name on lime, the stamps on its other corner,
  the selfie as a circle, the dare on its lime card, the app's line at the
  foot, with the page link as the message. Untried on a device.
- **The rail has real sizes and one centre line**: react 70, thread 58, close
  and More 44, each padded so its icon sits on the 70 wide column's centre,
  open or closed. **The selfie thumbnail has a violet edge**, 4 wide, the black
  one vanished on a dark photo.
- **The thread is a real one**: several comments per player, grouped by author
  under a name and a round avatar in a colour of their own, the owner tagged
  "Author", a chip at each change of day, the time behind each line. Mine are
  violet, right. A dark band on top carries the way back, another at the
  bottom the typing bar. Still no scrim over the photo between the two.
  A tap on one of my bubbles rewrites it, and a bin appears beside the field,
  with a close button on the photo just above send, aligned with it. It
  leaves the thread for the spot, or leaves the edit and saves nothing while a
  comment is being rewritten (Clement's call, 9 Oct night, replacing the first
  close button he had beside send).

**Drawn and not built**: the report button, it belongs to the friend graph.
**Built and not drawn**: the location chip above the title, the faded react
button on my own spot.

Seen on the simulator: the team page, the spot page on my own spot and on
somebody else's, the empty thread, the open reactions. **Not seen**: a spot
wearing a distinction, a thread with comments in it, the selfie view, a drop.
The frame is a plain rectangle, how it sits in a phone's round corners is to
judge on the device.

## Mix 3 rules, profile and the way in, 9 Oct

Brick 6, off the canvas boards "Règles", "Profil" and the three "Onboarding".
The last screens still wearing the old header: after this brick nothing uses
`ScreenHeader`, `ScreenNav` or the zigzag under a title, and the two files stay
in place unused.

- **The title of a screen outside the game is the mission card**, with the
  lime highlight on what sits between asterisks in the translated string,
  `MissionCard(marked: true)` in [theme.dart](lib/theme.dart). A dare never
  passes `marked`.
- **Every text field** takes the Mix 3 shape through `spotInputDecoration`:
  radius 16 and a soft violet hairline, the dialogs of the team switcher
  included.
- **Rules**: each number on a small tilted violet sticker, the "on someone
  else's spot" block on one calm card, a line added for the comments, the
  reactions line naming all five.
- **Profile**: the pseudo and its Save side by side, the two reminder hours on
  a card, read off the constants that arm them, the switch kept beside the
  label, the rules as a row with a chevron, a close button top right.
- **Code entry and account**: the big logo sticker, a pink label, the mission
  card, the age gate as one wide button that turns lime instead of a switch,
  Back as a round button top left instead of a text button at the bottom.
- **Welcome**: the logo sticker and the word on a big lime sticker, pink in the
  confetti in place of white.
- **The splash writes Anton**, TikTok Sans is gone from the app.

**Drawn and not built**, all of it the friend graph: "Léa invites you", Sign in
with Apple, the friends row and account deletion on the profile, the two
avatars on the welcome. **Not built either: the share card.** The canvas draws
the image and no screen draws where it is sent from, see HANDOFF.md.

Seen on the simulator: rules and profile. **Not seen**: code entry, account and
welcome, which need a signed out phone, and the splash. The three were pumped
in a throwaway test at 402 by 874 and 375 by 667, in three languages, and
threw no overflow.

## Two colour tokens, two different questions

Both live in [theme.dart](lib/theme.dart), and they are the only names for
these two colours anywhere, in code comments and in these docs alike: "violet"
for `electricViolet` (`9922FF`, hue 272) and "lime" for `bratLime` (`CAFE00`,
hue 72).

- `SpotIntent { spot, self, system }`, violet / lime / white,
  [theme.dart:15](lib/theme.dart:15). Accents only: prompt banner, crosshairs,
  inset frames, distinctions. It answers "what is this about".
- `SpotEmphasis { primary, secondary, system }`, lime / white outline / white,
  [theme.dart:23](lib/theme.dart:23). `SpotButton` takes this and nothing else,
  default `primary`. It answers "how loud is this".

The second enum landed on 20 Aug (`367ea53`, `a64cc37`, `ac9f918`) instead of
a flip of the existing values, because the Design fix PDF inverts the two CTA
colours without inverting the accents: on its pages 7 and 8 the prompt banner
stays violet, the selfie inset frame stays lime, the spot inset frame stays
violet, the 1ST SPOT badge stays violet. The inversion belongs to buttons alone.

Because the default flipped from violet to lime, every outlined secondary has
to say `secondary` out loud. Two did not before and now do: Retake spot in
[capture.dart](lib/screens/capture.dart) and Save name in
[profile.dart](lib/screens/profile.dart).

## The Design fix pass, 20 Aug

Source `~/Desktop/Design fix .pdf`, 11 pages, one phone screenshot per page
with handwriting on top. Pages 5, 6, 9, 10 and 11 carry no annotation. The
eight that do:

| Page | Screen | Annotation | Outcome |
|---|---|---|---|
| 1 | Splash | animate the lime pin full screen | already built, `aad0327` and before |
| 2 | Join the team | "Inverser color token" | `a64cc37` |
| 3 | Register, empty | "Yellow" on Join team | `a64cc37` |
| 4 | Register, filled | "Inverser bloc", toggle violet, CTA yellow | `ac9f918` and `367ea53` |
| 7 | Capture, rear | "Check Accessibility AA minimum" | frozen, see below |
| 7 | Capture, rear | "Yellow" on Share with team | `a64cc37` |
| 8 | Capture, selfie | "Yellow" then "Violet" on the two CTAs | `a64cc37` |

### Four screens the PDF never annotated

Confirmed with Clement on 20 Aug, a design system being worth nothing if it
stops at the annotated screens.

- **Got it** on How it works, **Free spot** and **Go spot it**: violet to lime,
  each being the one action of its page.
- **Turn on my daily nudge** and **Invite a friend**: lime to violet, the
  card's old conditional tint (`_remindersOn ? self : spot`) gone with them.

**The team card CTA is violet, and that was tested both ways.** It went lime to
violet on 20 Aug, back to lime on 21 Aug with Free spot stepped down to keep one
primary per page, and **straight back to violet the same evening because the
swap read worse on the device**. The argument for lime was sound on paper: a
team page nobody else posts to is the failure this whole test exists to measure,
and a player telling the others is the only cure the app has. On screen it lost
anyway. Free spot is the one thing this page lets you MAKE, the card sends a
message, and a lime button that opens a share sheet promises an action it does
not deliver. The mockup had the card lime (pages 9 to 11) and the mockup is
overruled here.

**The everyday card lasted from 21 to 23 Aug and is back to the first spotter
alone.** It closed today's section every day, reading "Go wake up your team"
when you were alone and "Ping your team" when you were not, behind two
different share messages. The second half is what killed it: it sat directly
under a grid of the team's spots and told the reader the app would not remind
them, which is an argument for going to fetch people who are demonstrably
already there. Gated on `_firstToday` at the call site now, so it appears on
the one day it was built for, when the grid above it holds a single tile.

The not-first branch went with it rather than staying unreachable behind a
ternary that is always true. **Its strings are still in the three ARB files**,
`feedPanelTitle`, `feedPanelBody`, `feedPanelCta`, along with `shareNudge` in
invite.dart, so the everyday card comes back as a ternary and no
retranslation.

**Then the card was turned down a notch, still 21 Aug.** The build sitting on
the phone was cut at 00:55, one minute before the revert, so the card judged
too prominent there was the lime filled one. The step down applies to the
violet version anyway: the title drops from `titleLarge` to a new `titleMedium`
token, 20 against 28, and the CTA goes from filled to outlined, dark surface
with a violet border. The emphasis itself is untouched, the card keeps
`secondary` and the page keeps its one primary at the bottom. The body copy was
already `bodySmall` and did not move.

### Never seen running

No part of this pass has been on a phone or in a simulator. It is colour and
ordering, so it carries little risk, but the Register reorder changes what the
keyboard covers and that is worth one look.

## Accessibility on the capture banner: measured, then fixed

Page 7 asks for AA minimum on the translucent prompt panel. It failed, was
left alone on 20 Aug, and **option 1 was chosen on 23 Aug**. The
measurements, worst case being a white photo under the panel, so black at 45
percent gives a mid grey:

| scrim | violet 9922FF | white | lime CAFE00 |
|---|---|---|---|
| 45 percent, today | **1.55:1** | 3.36:1 | 2.83:1 |
| 55 percent | 1.10:1 | **4.74:1** | 3.99:1 |
| opaque black | 4.03:1 | 21:1 | 17.69:1 |

AA wants 4.5:1 for normal text and 3:1 for large. The panel title is 28px w800,
so large. The "Add location" chip is 13px, so normal, and it failed too at
3.36:1.

**The violet cannot be saved by retinting it.** A lighter violet was tried
across the whole ramp to white and peaks around 2:1 on that scrim, because the
scrim is a mid grey and nothing violet separates from a mid grey. The three
options were:

1. **Chosen 23 Aug, then REVERSED the same day, see below.** Title all white,
   scrim to 55 percent, violet kept on the zigzag only, which is decorative
   and out of scope for the criterion. White reaches 4.74:1, the only one of
   the three that clears normal text and not just large.
2. Accent in lime, scrim to 55 percent. 3.99:1, passes large text, but lime
   means "press me" two centimetres lower, on the CTA.
3. Opaque black panel, violet kept. 4.03:1, passes large text and nothing
   else, and the photo stops showing through, which is the point of an
   overlay on a camera stage.

In all three the scrim went to 55 percent, which fixed the chip on the way.
`_kCameraScrim` in capture.dart holds it once for the panel, the flash toggle
and the location chip: the three sit on the same screen and a scrim that
drifts between them reads as a rendering bug. **The four scrims on the member
page are still 45 percent**, out of scope here, nothing was measured on them.

### The title keeps its accent colour, 23 Aug, and the contrast loss with it

Clement's call, after seeing it: the marked word goes back to violet on the
target and lime on the selfie. **Knowingly, at 1.10:1 on the 55 percent
scrim.** What the all-white title cost is the one signal saying which of the
two cameras you are pointing. Everything else on those stages is the camera
feed, so with the title white on both, the target and the selfie stage read
as the same screen shown twice.

**The scrim stays at 55 percent.** That half of the pass is untouched and is
what still carries the "Add location" chip at 4.74:1, so this reverses one of
the two things option 1 bought and keeps the other.

This is a decision, not a defect. Anyone reading the table above and
"fixing" the title back to white is undoing a call, not closing a bug.

## The violet and lime retint, committed but still a test

Committed 19 Aug as `863dea8`, and still a test rather than a settled
decision. The spot colour took `9922FF` and the self colour took the old lime
`CAFE00`. The 6 SVGs in `assets/brand` were remapped the same way, C8FF00 and
CAFE00 to 9922FF, 00F500 to CAFE00. Three things to weigh before judging it:

- **The 15 AppIcon PNGs are done**, regenerated 19 Aug in `224f526`. A pixel
  remap is clean here: every one of the 1024's 478 colours sits on the
  lime-black or green-black axis, worst fit error 1/255. **Saved in RGB on
  purpose**, the 1024 marketing icon is rejected at upload if it carries an
  alpha channel.
- **The token names were fixed 20 Aug** (`7167070`). `billiesGreen` became
  `bratLime` and the old `bratLime` became `electricViolet`. The name
  `bratLime` changes colour, so the rename ran in a forced order,
  `bratLime` to `electricViolet` first, with a check that none survived in
  between: the other order repaints the app with no analyzer error. 48
  insertions for 48 deletions, no colour moved. The prose caught up the same
  day in `aad0327`, and the last asset name in `670407b`.
- **Contrast is the real cost.** Black on 9922FF is 4.0:1 against 14:1 for the
  old green: fine on 20px bold CTAs, under the 4.5:1 AA floor for small violet
  text. The two offenders went out with `kFavoritesEnabled`, so nothing violet
  under 20px ships today. Violet also muddies faster than lime when the
  disabled state lerps toward `surfaceButton`.

**The remap took one casualty and it is fixed**, 23 Aug. `logo.svg` came out
of 19 Aug with a violet pin where `applogo.svg`, `spot_a_default.svg` and
`spot_a_icon.svg` all kept a lime one: the sweep sent `CAFE00` to `9922FF` and
caught the pin path along with the square behind it. Found in the 20 Aug
naming audit and left alone then, since nothing in `lib` references the file
and no screen was wrong. Repainted anyway, because it is a plausible source
for an AppIcon or an export, and a brand asset that disagrees with the other
three is a trap for whoever reaches for it next. `logo.svg` is now
byte-identical to `applogo.svg` apart from the `rx="8"` rounded corner, which
is the difference the two are supposed to have.

Backing it out is `git revert 863dea8`, which also takes the launch screen back
to white. **That cheap window has closed**: it ran until build 2 was uploaded,
and build 2 went up and was approved on 21 Aug. A revert now costs a build 3.

It also costs a second repo. The portfolio carries the same palette since
22 Aug, in `SpotaContent.tsx` and in the Spot a card, and one asset was
recoloured to match, `public/spota/member-spot-retint.jpg`. Reverting here
without reverting there leaves the landing page violet around a lime app.

## The splash reveal

**The logo and the opening are one thing since 10 Oct**, Clement's call. The
app icon is the in-app logo sticker (violet tile tilted 6 degrees, black edge,
the Anton "a" in white, the lime dot on its corner) on the launch screen's own
lime, drawn from [LogoSticker](lib/widgets/today_bar.dart) with the letter and
tile enlarged for legibility at home screen size. The 15 AppIcon PNGs are
regenerated from one 1024 render, RGB, no alpha. **The opening now ends on that
same sticker** over the app's dark ground, with the word "Spot" above it in
white: the lime screen shrinks into the sticker's own lime dot, which bounces,
rings and throws the five emoji. The old black "a" with the lime pin is gone
from the icon and the opening, `pin_path.dart` was unused and is deleted
(13 Oct). **The emoji thrown out are fanned with the heart
eyes in the middle**, the one that flies highest. The text below is the
history of the first reveal.

**9 Oct night, the burst.** Clement's pick of three. The beat is **1.5 s**,
up from 1 s, tap to skip kept. The lime reveal now takes the first 55 percent
and lands the pin, then the pin bounces on a damped spring, a lime ring leaves
it and the five reaction emoji of `kReactionEmoji` fan out over it, fall back
under gravity, spin and fade, so the last frame is still. Seen frame by frame
off an iPhone 17 simulator recording, never on the device. The text below is
the original 20 Aug reveal, which is now the first half of the beat.

`8b41c41`, 20 Aug. The splash opens full lime, which is the pin of the brand
mark blown up past the screen edges, then shrinks and travels from the centre
into its place in the icon over one second, uncovering the finished page. The
page below is composed on the first frame and never moves, nothing crossfades.

- `pin_path.dart` (deleted 13 Oct) carried the droplet outline lifted from
  `spot_a_icon.svg`, **without the small counter inside the head**: that
  counter is a hole, and a hole big enough to cover a phone shows the page
  through it. The painted pin is never taken away either, so the counter is
  absent for as long as the splash lives, which is the price of having no
  visible swap.
- The reveal **interpolates log k rather than k**, otherwise a thirty fold
  collapse spends four fifths of its range in the first quarter and snaps.
- The splash beat drops 1800 to 1000 ms, a tap cuts it short, and routing waits
  on a completer rather than a timer so the tap can short it.
- **Lottie was studied and turned down**: the reveal is a track matte, the weak
  spot of the Flutter port, a fixed composition size moves the logo's landing
  point across screen ratios, and a JSON freezes the colours away from
  theme.dart.

Seen frame by frame off an iPhone 17 simulator recording, never on the device.
The recording recipe is in [README.md](README.md).

## Headers, three of them not one

`a7c4d2e`. The brand badge left the title block:
[screen_header.dart](lib/widgets/screen_header.dart) covers
the seven screens on black, and the translucent panel in both capture (review,
selfy) and member (a team member's spot) places its badge itself. It used to be
`Positioned` in a Stack around the title, which pins it to the top of the TITLE
and not of the screen, so it moved whenever the title wrapped. Now alone on a
right aligned line above it, mockup position, and the 40 and 48 point right
margins that only existed to keep text from under it are gone, so a long dare
or pseudo runs full width. Costs about 48 points of height everywhere. All five
headers were validated on the phone, 20 Aug.

**The header's trailing entry is gone, 23 Aug, and the three entries share one
row.** `ScreenHeader` kept an optional `trailing` widget from 21 Aug: the team
page put Profile there, Today put Rules and Profile there once the header
dropped its verb on 22 Aug, and both had to become **icons with no label**
because the labels overflow beside "Aujourd'hui ..." at 28 points. The
language switcher sat alone on the line below, and the team page carried
neither it nor the rules at all.

That left one feature in three places and a team page missing two thirds of
it, on the two screens a player actually lives on. All three now ride a single
right aligned row under the zigzag,
[screen_nav.dart](lib/widgets/screen_nav.dart), same order everywhere:
language, rules, profile. `trailing` is unused and stays on `ScreenHeader`.

**The labels come back with the move.** They were dropped because they had to
fit beside a 28 point dare; under the zigzag the line is theirs. Walked on the
simulator in French, the longest of the three, with room to spare, and
`FittedBox` on `scaleDown` carries a narrower screen or a longer endonym added
later by shrinking rather than striping. **All three are white**, tried in lime
and overruled on the device: at 13 points an accent up there fights the title
it sits beside, and none of the three is what its screen is for.

**The team page header no longer answers a long press** (13 Oct). It opened
the team switcher, then the manual friend code, both gone.

**What the unlock opens depends on what the phone holds**, 24 Aug. One field,
one CTA, "Let's go". Then a phone that has joined **one team** gets a second
dialog in the first one's place, asking for an invite code under a **"Join"**
CTA, and a phone that has joined **two or more** gets the list. The second
dialog exists because the landing is the only way into a team and it is
unreachable once a device has one, so a tester could never hold two.

- **A secondary CTA in the first dialog was tried and dropped.** It put the
  join one tap from a tester who only wanted to switch, and it asked the
  first dialog to carry two intentions. Branching on what the phone holds
  says the same thing without a button.
- **The list of one line is gone with it.** A dialog offering the team you
  are already in was a dead end wearing the shape of a choice.
- **The cost is a third team.** Once two are joined the list always wins and
  there is no door left to add a fourth. Clement's call 24 Aug: the closed
  test runs on two teams.
- **A wrong unlock code says so.** The old silence was there so the dialog
  would not confirm there is a door, but a dialog titled "Switch team"
  carrying a CTA has already confirmed it, and the silence only read as a
  button that does nothing.
- **The join asks for the code and nothing else.** The player already has a
  pseudo, so the second dialog reuses it rather than sending them back
  through the register screen.
- **"Let's go" and "Join" stay English in all three languages.** They are
  brand phrases, not system labels, and this dialog is Clement's tool.

**Primary and secondary CTAs are uppercase since 9 Oct**, Clement's call, off
the Mix 3 kit ("SPOT IT"). It **reverses** the sentence case rule held until
then, so going back to "Spot it" undoes a decision. `SpotButton` does it
itself, callers pass the label as written. The quiet CTA keeps sentence case.

## One round button, two screens

`RoundAction` in `round_action.dart` (23 Aug, unused and deleted 13 Oct).
The spot page rail was rounded squares and capture ended in full-width CTAs;
the mockups of that day made both a circle, so it is one widget rather than
two that resemble each other until somebody edits one.

**A stadium and not a circle.** At equal width and height a stadium IS a
circle, which is what lets the spot page's icons grow sideways into labelled
pills as one shape rather than swapping for a second one.

**The scrim is passed, not defaulted.** The member page has sat at 0.45 since
it shipped and nothing was measured on it; capture passes 0.55, the value its
panel, flash toggle and location chip already share. A scrim that drifts
between surfaces on one screen reads as a rendering bug, so each caller
matches its own screen.

## The spot page rail, rebuilt 23 Aug

Five bare icons, bottom right, the top one deleting a photo and a row for
good. Two faults in one control: nothing said what any icon did, and the most
destructive action on the app sat permanently under a thumb on the screen
players scroll fastest.

- **Bottom to top: back, validate, upvote, more.** The two most used sit
  lowest, under the thumb.
- **More is the disclosure.** Its three dots tip to horizontal, each icon
  stretches into a pill carrying its name, and **delete appears beside More on
  my own spots only**. Somebody else's spot gets the names and no delete. A
  rail of bare icons is quick once learned and unreadable on day one, so the
  names are one tap away rather than absent or permanent.
- **The heart is the upvote**, which is what the mockup labels it. It was the
  favourite until 23 Aug. **Favourites take the bookmark** when
  `kFavoritesEnabled` comes back, so the two never share an icon.
- Delete carries no label. It sits beside the button that just opened the
  rail, and a destructive action wearing a helper label reads as an invitation.

Walked on the simulator in French, on my own spot and on somebody else's.

## Comment bubbles carry no scrim, 17 Sep

V2 session 9. Every other overlay on the member page sits on a darkened
panel: the header box, the location chip, the reaction chips, all
`SpotColors.blackBrat` at 0.45. Comment bubbles are the one exception,
deliberate, [comment_overlay.dart](lib/widgets/comment_overlay.dart): each
bubble carries its own background, filled lime for mine and translucent
black for everyone else's, but nothing darkens the photo behind the stack
itself. The photo is the point of this screen, and a chat thread reading it
should feel like it is sitting on top of the picture, not behind a curtain
pulled over it.

## The shutter

A ring, both camera stages, 23 Aug, replacing the "Spot it" and "Spot me"
full-width CTAs. A labelled button at the bottom of a viewfinder reads as a
form to submit rather than a trigger to press, and the pair of them ate the
bottom third of a screen whose whole job is showing what you aim at.

- **100 point touch target around an 84 point ring**, deliberately larger than
  what it draws: it is pressed one-handed, at arm's length, while aiming, and
  it is the one control here where a missed tap costs a shot.
- **Drawn in a Stack, not a Row.** Back sits at its right, and in a Row that
  width would push the shutter off centre.
- **White at 70 percent over an 8 sigma blur**, Clement's call 24 Aug,
  replacing the black at 35 percent held since 23 Aug. Black read well on a
  bright frame and vanished on a flat dark one, which is where a shutter is
  pressed most: blur creates no contrast where there is no texture. White
  carries its own contrast on a dark frame, and the blur keeps it from
  flattening a bright one.
- The two shutter strings stay in the ARB files as the `Semantics` labels, so
  a screen reader still names the button.

## Buttons had no room for their own labels, fixed 23 Aug

`SpotButton` is a fixed 46 tall and its style added 10 points of padding top
and bottom, leaving a 26 point box for a 20 point w800 line whose real height
is nearer 28. Every label in the app lost its descenders off the bottom and
sat visibly off centre, on all three variants and in all three languages.

- **No vertical padding at all.** Centring is the `SizedBox`'s job; the
  padding only ever had to hold text off the left and right edges, which is
  what the horizontal 40 still does.
- **One line, shrunk only if it truly does not fit.** Some Spanish and French
  CTAs were wide enough to wrap, and a second line in a 46 point button is not
  shown, it is cut. `BoxFit.scaleDown` never enlarges, so every button that
  already fitted renders exactly as before.

Walked in Spanish, the widest of the three, down the whole capture flow.

## The camera refusal screen

A refusal is not a breakage and gets a different screen, 23 Aug. **iOS shows
the permission sheet once and never again**, so "Try again" on a refused
camera was a button that could not work: it re-ran a call the system had
already settled. **Open settings is the primary** there, from `app_settings`,
and Try again is demoted to outlined system, still present for the player who
fixes the permission and swipes straight back.

**An empty camera list in a release build is no longer read as "simulator".**
A phone always has one, so an empty list there is a refusal or a breakage, and
it used to land on the sample-photo screen: the player was told their phone
had no camera and handed demo images. The sample path stays in debug builds,
which is the only place it is used.

Neither branch has been reproduced. The simulator cannot refuse a camera it
does not have.

## Spanish takes one English CTA

`todayGoSpotIt` reads "Spot it" in Spanish, not "A spotear", Clement's call
23 Aug reading his own Spanish. **A deliberate exception** to the rule that
"Spot" is conjugated in Spanish, DARES.md. The rule holds where it was made,
in the dares, where "Spotea algo ..." reads as an instruction; it loses on a
two-word button, where the product name doing the work beats a verb form
nobody says. The Spanish shutter labels keep their conjugation, "Spotéalo"
and "Spotéate", and they are read aloud rather than pressed.

## Still open

- **Never seen running**: both capture camera stages, so the shutter, the
  round Back and the selfie stage's new inset. The simulator has no camera and
  falls to the sample path, where those stages never render. Device only.
- **Never seen running**: the two p.3 changes, no FREE badge on a free spot's
  tile, and the 24 gap between rail icons picked over the mockup's 30.
- The "Validated spot" chip stays violet even in the selfy view.
- **The launch screen is lime**, 21 Aug, `CAFE00` in
  [LaunchScreen.storyboard](ios/Runner/Base.lproj/LaunchScreen.storyboard). It
  was violet from 19 Aug, matched to the splash Scaffold, which is the wrong
  frame to match: the pin is blown up past the screen edges at t=0, so
  [splash.dart:229](lib/screens/splash.dart:229) paints plain lime and calls it
  the reveal's first frame. The violet under it is only uncovered as the pin
  shrinks, so the old handoff jumped violet to lime on every cold start. The
  three LaunchImage PNGs are still Flutter 1x1 placeholders, so it stays a flat
  colour with no logo.

## Spot page tweaks, 10 Oct

Clement's calls of 10 Oct, branch `feature/spot-page-tweaks`, off build 8.

- **The rail is back to one right-aligned column**, Clement's call of 10 Oct
  later, reversing the thumb arc. Bottom to top: close, comments, react, share
  (my own spot), More. Comments and react are 60, 15% over the 52 of the
  others. More tips its dots and every button unfolds leftwards into a pill with
  its name, the build 8 ribbon. Delete opens beside More, no label.
- **Reactions open on a half circle round the react button**, the half that
  faces away from the corner, five emoji at 58 with a 32 emoji, radius 110.
- **The reactions read, bottom to top: finger heart, laugh, fire, love eyes,
  slay.** A thumb dragged over them in that order, without lifting, sets off an
  explosion of the nail polish emoji from the react button. Missing one starts
  the sweep over. **The sweep is a hidden move that drops the slay reaction and
  stamps the spot**: a big violet SLAY sticker, under TOP SPOT and 1ST SPOT, for
  the whole team. **The explosion is big, one wave**: 108 nail emoji from the
  middle of the screen, 15 to 55 big, over 1.1 seconds with three hard
  haptic hits ([slay_burst.dart](lib/widgets/slay_burst.dart)). **The slayed
  player gets the same explosion on opening the app**, on Today, once per
  player and spot, with "Name slayed your spot" ([slay_seen.dart](lib/slay_seen.dart),
  what was played is kept on the phone). The push notification version is V3.
  **One stamp per player who made the move, piled**: each lands
  on the one before and leaves about a sixth of it showing. It lives on the reaction row (`swept`, migration
  `20261010130000_reactions_swept.sql`), so taking my slay back takes my stamp
  with it. Also on the team page card, small, in the top right column under TOP SPOT and
  1ST SPOT, same pile ([slay_pile.dart](lib/widgets/slay_pile.dart)). The add comment bubble is right aligned, like my own.
- **The comment button shows and hides the comments on the spot page itself**,
  every sticker, the other photo and the rail stay where they are, the
  comments sit between them, scrollable, newest last. **The add button is the
  last bubble of the thread**: white, the empty input label and a send icon. A
  tap opens the edit screen, the typing bar and the keyboard, with send and
  close as they were; the rail and stickers step aside while it is open. Tap on
  my own bubble rewrites it, long press deletes it after a question.
- **The pager does not swipe while the typing bar is open**, so the keyboard
  cannot end up over the next spot.
- **Go wake up your team** shares a drawn picture, 1080 by 1920, the day's dare
  on the lime card, with the nudge line and clementpz.com/spota beside it,
  through the share sheet ([share_card.dart](lib/share_card.dart)). No push:
  a notification sent by the first spotter is parked for V3. The link opens
  the public page, not the spot, which needs universal links.
- **App icon in three looks**: the shipped one, a dark one (ground
  #121014, the sticker edge lime) and a tinted grayscale one, both derived
  from the 1024 by recolouring.

Seen on the simulator: the arc, the half circle, the thread and its add
button, the typing bar, the swipe refused in the thread. The card was drawn in
a test and read as a picture. **Not seen**: the share sheet with the card, the
long press delete (only the widget test), the icon on a home screen in dark
and tinted modes, all of it on the device.


## Spot page polish, 10 Oct night

Clement's calls after the first device test, branch `feature/spot-polish`.

- **Comment bubbles are white**, mine told apart by a violet edge, dark text.
- **TOP SPOT, 1ST SPOT and the SLAY stamps sit top right**, under the reactions
  pill, piled on one another, each on the lower left of the one under it. 12 Oct
  call, spot page only: top LEFT, a third over the name sticker, **1ST SPOT at
  the bottom, TOP SPOT over it, SLAY on top**, and the spot's dare as plain
  white text between the selfy thumbnail and the rail (none on a free spot).
  The team page tile keeps the order below: SLAY at the bottom, TOP SPOT over
  it, 1ST SPOT on top. **1ST SPOT is blue**,
  `SpotColors.bratBlue`, **a hex I picked** (3D8BFF, black text on it about 6:1),
  change it in one place.
- **The sweep works on fire and love eyes too.** Climbing in order from the
  lowest choice and lifting on fire or on love eyes drops that reaction flagged,
  and **it counts twice** in the team total, slay included (touching slay, the
  top, fires at once). The flag is the `swept` column, no new migration. **The
  first tap on it takes the extra one off, a second removes the reaction.** The
  top spot still counts distinct people. One in five of the explosion's pieces
  is a "+1". The replay for the slayed player is for slay only.
- **The labels fold as gradually as they unfold**, one clock both ways
  (`_Unfold` in member.dart). The square that hid the comment count came from an
  AnimatedSize clipping the corner badge, gone.
- **Comments arrive live**, 10 Oct. The spot on screen listens to the comments
  table (realtime, migration `20261010150000_comments_realtime.sql`): a new,
  rewritten or deleted comment from the team shows at once, the rail count
  follows. My own are not taken from the wire, they already show at once. A
  build that runs before the migration is pushed just hears nothing.

## 19 Oct 2026, the notification and invite pass

Clement's calls of the day, on a phone, each one read off a screenshot. They
**reverse** the earlier lines about the rules and profile circles on the team
page and about the profile's team list.

- **The team page's top bar** ([today_bar.dart](lib/widgets/today_bar.dart),
  `onTeam`): the "?" and the avatar are gone, one right aligned three dot button
  opens a dropdown, in this order, Team, Profile, Rules. The title block
  ("Your team", "1 of X") opens the team page too. **Today keeps its own bar**,
  the language pill, "?" and the avatar.
- **The team page** ([team.dart](lib/screens/team.dart)): a violet header sticker
  "Your team", the friends in one card, each with a remove action, then two
  buttons, secondary "Invite friends" and tertiary "Got it". The empty state says
  to invite below.
- **The profile**: the "Daily nudge" card and its master switch are gone. "Notify
  me when" is one card of six switches, "Today's dare is in" first. When the OS
  holds notifications off, a sentence and a "Turn on" button sit on top of the
  card and the switches are greyed. The team list left the profile. Its "Got it"
  is **secondary**, outlined, not the lime primary: leaving a screen is not the
  one action of that screen.
- **Today**: 16 more above and below the date line. Nothing sits over the "Go
  spot it" button, the "Same dare for everyone" line, the "Post your spot to see
  your team's" line and the solo hint are gone, and the free spot button is
  hidden (`kFreeSpotOnToday`). A player who already posted sees "See your team".
- **The spotted exit**: the celebration fades out over 600 ms (`kSpottedFade`)
  instead of cutting to the team page, which waits for the fade before it
  replays slays.
- **The share cards** ([share_card.dart](lib/share_card.dart)): every word is
  centred on its capitals in its bubble, across and down (`_centredAt`). Flutter's
  line box is not where Anton's capitals are, a `height: 1.05` line leaves them
  7 points high, and the trailing letter space pulls them left. A pixel test with
  the real font guards it. The **spot card blurs both photos**, a teaser, and
  leaves the name, stamps and dare sharp.
- **What is shared**: a picture and a bare link, never a sentence around them.
  The invite is the bare link, the page it opens draws the picture.
- **The invite preview** (portfolio, `src/app/spota/join`): "<NAME> INVITED YOU"
  in violet, "ONE POST A DAY," over "KEEP THE DOCTOR AWAY" on the lime card,
  "JOIN ME ON SPOT A" bottom right. The page says Spot a is an iPhone app on a
  computer, shows "Open Spot a" on touch screens only and a "Get the beta"
  button to the public TestFlight link.

