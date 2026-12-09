# SpotA

A daily social game. Every day one dare, "spot a ___". Players find the
target in the real world, shoot it with the rear camera and themselves with
the front one, and post to their crew. Nobody sees anyone else's spot until
they have posted their own.

Flutter, one codebase for iOS and Android, on Supabase for Postgres, Storage
and auth (Sign in with Apple or an email code). Private, not shipped yet.

## Run

```bash
flutter pub get
flutter run -d <device-id>
```

`flutter devices` lists the targets. The iOS simulator has no camera, so
capture falls back to a generated photo there.

## Deploy to an iPhone

`flutter run --release` fails at the launch step. Go through the build,
install and launch steps separately instead:

```bash
flutter build ios --release
xcrun devicectl device install app --device <id> build/ios/iphoneos/Runner.app
xcrun devicectl device process launch --device <id> com.spota.spota
```

**Release, not debug, for anything that leaves the desk.** iOS 14 and up refuse
to launch a debug Flutter build from the home screen, so the same three commands
with `--debug` install fine and then put up a black screen saying so. A debug
build runs only while `flutter run -d <id>` holds it, cable attached, which buys
hot reload and costs the ability to walk outside and shoot a spot.

**`devicectl install` upgrades, it does not reinstall.** Verified 9 Sep 2026 on
CPZ iPhone: the container survives, so the anonymous session, the crew and the
spots do too. That is the difference with `flutter install` in the traps below,
which uninstalls first and takes the player with it.

## Ship a TestFlight build

```bash
flutter build ipa --release
```

The `.ipa` lands in `build/ios/ipa/`, upload it with Transporter or Xcode
Organizer. Every upload needs a build number nobody has used before, bump
`version:` in pubspec.yaml. Everything App Store Connect asks for, from the
privacy label to the age rating, is answered in [TESTFLIGHT.md](TESTFLIGHT.md).

## Supabase

Project `drirmimfzehlmsgeryys`, https://drirmimfzehlmsgeryys.supabase.co, set
in [config.dart:5](lib/config.dart:5). The publishable key sits beside it and
is safe client-side. **Never the service_role key, never the DB password.**

### Accounts, friends, push (block B, 11 Oct 2026)

The crew is gone. A player signs in with Apple or an email code and has up to
15 friends, one per invite link (V2.md, "Block B, the plan"). Three migrations
and two Edge Functions carry it, all tested on a local stack against a copy of
the live base before this section was written.

- `20261011140000_friend_graph.sql`: `friendships`, `players.invite_code`,
  `crew_ids()`, `accept_invite`, `peek_invite`, every policy rewritten, the two
  live crews converted to friendships, the 18 doubled dares archived. Reads the
  old storage paths as they are, **no file is moved**.
- `20261011150000_blocks_reports.sql`: `blocks`, `reports`, `block_player`.
- `20261011160000_device_tokens.sql`: `device_tokens`, `register_device`.
- `20261013120000_push_digest.sql`: `device_tokens.tz`, `register_device` with
  a zone, `push_log`, `new_spots_for`.
- `20261015120000_access_hardening.sql`: the security review of 15 Oct, applied
  19 Oct 2026.
- `20261019120000_notification_prefs.sql` and `20261019180000_dare_reminder_pref.sql`:
  `notification_prefs`, the six profile switches, and `push_log` learns the
  `post` and `reaction` kinds and the spot it was about. Both applied 19 Oct.
- `supabase/functions/delete-account`: deletes the caller's files, then the
  account, which cascades. `supabase/functions/notify` (replaces the deleted
  `notify-friends`): the 19:00 reminder to a player who has not posted, a slay,
  a team member's post, a comment and a reaction, each behind a profile switch,
  through APNs, see "Push rollout" below.

**Builds up to 10 stop working the moment the first migration is applied**
(`join_group` is gone). Apply it when build 11 is on the testers' phones, not
before.

#### Release checklist, in this order. All of it is Clement's: the session was
refused `db push`, the Apple portal and the dashboard are not reachable from it.

1. **Archive the base**, the safety net: `export SUPABASE_SERVICE_ROLE=...`
   then `python3 scripts/archive_and_purge.py archive`. It must report
   **54 prompts**. The script now dumps `reactions` and `comments`, the tables
   it used to dump (`upvotes`, `validations`) being gone.
2. **Apple developer portal**, app id `com.spota.spota`: turn on Sign in with
   Apple, Associated Domains and Push Notifications. Create an APNs key
   (Keys, Apple Push Notifications service), keep the `.p8`, note its Key ID.
3. **Supabase dashboard, Authentication.** Providers: Email on, "Confirm email"
   on. Apple on, Client ID `com.spota.spota`. **Allow manual linking on.**
   Anonymous sign-ins stay on until every tester has upgraded. **Email
   templates**: Confirm signup, Magic link and Change email address must each
   carry the code, because the app asks for six digits and never opens a link.
   Body for all three: `<h2>Your Spot a code</h2><p>Type this code in the app:
   <strong>{{ .Token }}</strong></p>`. **Set a custom SMTP sender**
   (Authentication, SMTP): the built-in one only mails the team and is limited
   to a few messages an hour, which breaks sign in for everyone else.
4. **Migrations**: `supabase db push`, the three files above, in order.
5. **Secrets and functions**:
   `supabase secrets set APNS_KEY_P8="$(cat AuthKey_XXXX.p8)" APNS_KEY_ID=...
   APNS_TEAM_ID=CD5YW9T737 APNS_BUNDLE_ID=com.spota.spota
   PUSH_WEBHOOK_SECRET=<a long random string>` then
   `supabase functions deploy delete-account --no-verify-jwt` and the same for
   `notify`.
6. **Database Webhooks**: see "Push rollout", the `notify_friends` webhook of the
   first release is deleted, `notify_spots` replaces it.
7. **Build 11**: bump `pubspec.yaml`, build, upload as for build 10
   (TESTFLIGHT.md), attach to `Friends` with the What to test of that file,
   submit. Install it from TestFlight on a phone and walk the checks listed in
   HANDOFF, a few of them cannot be tried anywhere else (Sign in with Apple, a
   real push, the invite link opening the app).
8. **Portfolio**: merge `feature/spota-accounts` in that repository **with
   build 11**, not before, then check
   `https://clementpz.com/.well-known/apple-app-site-association` answers 200
   as `application/json`. The privacy page describes the accounts build.
9. **App Store Connect**: update the privacy answers (STORE.md, "Privacy label,
   accounts build") and set the age rating override to 16+.

#### Push rollout (v2 13 Oct, v3 19 Oct 2026), all Clement's, from `Projects/SpotA`

Plan, v3: the dare at 11:55 (local), a 19:00 reminder only to a player who has
not posted (server), a team member's post, a comment and a reaction on my post
or on a friend's, a slay on my spot always, each behind a switch on the profile.
No daily cap, reactions held to one push an hour per spot. **All rolled out and
read back from the live base on 19 Oct 2026.** To redo it on another project:

1. `supabase db push`, always BEFORE the deploy: the function selects the
   columns the migrations add (`dare_reminder`, `push_log.spot_id`).
2. `supabase functions deploy notify --no-verify-jwt`, then, the first time only,
   `supabase functions delete notify-friends`. The secrets are already set.
3. Dashboard, Database, Webhooks: delete `notify_friends`. Create three, all
   POST to `https://drirmimfzehlmsgeryys.supabase.co/functions/v1/notify` with
   the header `x-webhook-secret` (the same value as `PUSH_WEBHOOK_SECRET`):
   `notify_spots` on `public.spots` INSERT, `notify_reactions` on
   `public.reactions` INSERT and UPDATE, `notify_comments` on `public.comments`
   INSERT. Read back with `supabase db dump --linked`, compare the secret by its
   sha256 against `supabase secrets list`, never print it.
4. Dashboard, Integrations, Cron: a job `0 * * * *`, HTTP POST to the same
   URL, the same header, body `{"type":"digest"}` (the type name is kept, it is
   the 19:00 reminder now). It runs hourly, the function sends only where it is
   19:00 and only once a day.
5. Try it: a comment from a second account on a spot of the first, a post from
   one account while a friend's phone is closed, and read `push_log`.

Local stack, how it was tested, so it can be again: a throwaway folder with
`supabase init`, `supabase/migrations` symlinked to this repo's, in its
`config.toml` anonymous sign ins, manual linking and email confirmations on and
the three email templates pointed at a file holding the body above, then
`supabase start`. Mail lands in Mailpit on port 54324. The app is pointed at it
with `--dart-define=SPOTA_SUPABASE_URL=http://127.0.0.1:54321` and
`SPOTA_SUPABASE_KEY=<the local publishable key>`. The functions run with
`supabase functions serve --no-verify-jwt --env-file <file>`.

### Migrations

**Migrations go through the CLI from 20 Aug 2026 on**, `supabase db push`,
never the SQL editor again. Seeds stay hand-pasted, they are data and not
schema.

- `supabase/migrations/` is CLI-timestamped from here on.
  `20260820144030_baseline.sql` is 788 lines, the `db dump` plus the `spots`
  bucket and its four `storage.objects` policies picked out by hand. The rest
  of the `storage` schema is Supabase-managed and deliberately absent.
- `supabase/_archive/migrations/` holds the twelve hand-pasted originals, 0001
  to 0011, that the baseline replaced. **Worth reading**, they carry reasoning
  a dump cannot express, in particular 0005 on the RLS recursion (Postgres
  42P17) that `current_group_id()` exists to break. What each did: 0001 tables,
  0002 RLS and RPCs, 0003 storage, 0004 create_group fix, 0005 players
  recursion fix, 0006 spots delete, 0007 selfie_url, 0008 location and
  favourites, 0009 free spot and validations, 0010 upvotes, 0011 feed index.
- **The two files numbered 0005 were the same fix written twice**, same
  `current_group_id()`, same four policies, one qualifying with `public.` and
  the other not, both idempotent. Whichever was pasted, the resulting state is
  identical, so which one is live has no answer and needs none. The baseline
  absorbs both.
- **The base had not drifted** when it was dumped: 7 tables, 4 functions, 21
  policies (17 in `public`, 4 in `storage`), 3 indexes, identical to the twelve
  files object by object. The one apparent gap, `spots.prompt_id` nullable in
  the base against `not null` in 0001, is 0009 dropping the constraint for free
  spots.
- After a new migration, re-check over curl **as an authenticated user**: the
  anon key alone reads nothing, every policy is `to authenticated`.

CLI traps, met in order:

- **`supabase link` needs `supabase login` first**, they are separate. The
  login is a browser flow, the token lands in `~/.supabase/`, never the repo.
- **`link` does NOT ask for the database password.** CLI 2.107 links off the
  access token alone. Do not go regenerating the DB password for this.
- **`migration repair` failed once on a keychain refusal**, "Access token not
  provided" right after a successful `migration list`. The same command a
  second time went through. Retry before debugging.
- **Docker is required.** The first dump pulls the `supabase/postgres` image, a
  few minutes. `db diff` needs it too for its shadow database.
- CLI is 2.107.0 against 2.115.0 available. Not blocking, worth doing.

### Seeds

Seeds live in `supabase/seed/`. **Check the date range before every test run**,
an empty Today screen reads like a feed bug.

- No crew seed any more. The `groups` table the two crew seeds filled was
  dropped by the friend graph migration of 11 Oct, a crew is now the friends a
  player accepted by link, nothing to paste.
- The English dares are `seed_prompts_august.sql` and
  `seed_prompts_september.sql`, 62 rows covering 2026-08-15 to 2026-10-15 with
  no gap, plus the older July files.
- `seed_prompts_2026-08-15_2026-10-15.sql` is the three-language seed, 62 rows,
  **written and not applied**. It is not additive: it rewrites the English
  `text` of those rows, its English being a rewrite and not a copy (capitals
  normalised, "one minute" became "60 seconds", and since 22 Aug each dare
  carries its own verb and opens on a capital, DARES.md). Clement reads the
  English before it goes anywhere. See [I18N.md](I18N.md).
- `seed_prompts_2026-08-23_2026-10-15.sql` is **what is live**, pasted and
  counted 23 Aug: the same file cut to 54 rows starting that day. The 8 dates
  it drops had been played, and re-pasting a dare under somebody's spot is the
  trap below. Keep the 62-row file, it is the editorial record of the whole
  range; this one is only what was safe to apply.
- `seed_prompts_2026-10-12_2026-12-11.sql` is **live since 11 Oct**, pasted by
  Clement and counted: 61 rows, 12 Oct to 11 Dec, in a random order, with
  `seed_prompt_hints_2026-10-12_2026-12-11.sql` for its two SOCIAL dares,
  pasted after it. The check is `select count(*) from prompts where date
  between '2026-10-12' and '2026-12-11';`, 61. Appended rather than edited, the rule below.
- `seed_prompts_2026-10-19_2026-11-24.sql` is **live since 19 Oct**, pasted by
  Clement and read back from the live base (21 dates, three languages, no
  difference): it replaces 19 Oct, which needed a second person, writes 20 Oct to
  1 Nov, moves four dares to 2, 4, 6 and 9 Nov and renames "crew" to "team" in the
  dares of 14, 21 and 24 Nov. 38 of the 61 dares of the 12 Oct file repeated played
  dares (DARES.md, "What the 19 Oct 2026 pass learned"). The solo hints are no
  longer shown.
- **These seeds upsert** (`on conflict (date) do update set text`). Re-pasting
  an edited seed rewrites that day's prompt even if testers played it. Spots
  survive, they key on prompt_id, but the dare they answered changes under
  them. **Append a new file rather than editing a played day.**
- **A dare goes live without a build.** `prompts` is a Supabase table that
  Today reads live by date, not part of the app binary. Adding or editing a
  dare mid test is a new appended seed pasted into the SQL editor, no
  TestFlight upload, no version bump. Only the app shell, screens and capture
  flow, needs a build. (Verified 21 Sep, moved from the vault memory.)

### Archive and purge

`scripts/archive_and_purge.py`, stdlib only, reads the key from
`SUPABASE_SERVICE_ROLE` and never writes it anywhere. `archive` dumps the seven
tables plus every photo, `purge` refuses to run unless it re-verifies that
archive file by file. It keeps `prompts` and drops the rest, auth users
included: those outlive their player row and would pile up as ghosts.
**Clement runs it, not Claude**, the key lives only in his shell. Archives land
in `~/Documents/SpotA-archive-<timestamp>`.

**The purge takes every account and friendship with it.** Testers come back
on a new account and share their invite links again.

### Opening the test, clean and reseed

Decided 22 Aug 2026. The test opens on a base holding nothing but the dares it
will actually play, so no tester lands on the author's trials or on a dare from
three weeks before they installed.

The trigger is Clement saying the build is good to go. The date is not fixed
yet, and it is what sets the window, so nothing below can be prepared blind.

1. `archive`, then `purge`. Clement runs both, the service_role key lives only
   in his shell.
2. `delete from prompts` for everything outside the window. The purge does not
   touch `prompts` on purpose, so this is a separate hand-run statement.
3. Paste the 30 dares in three languages, starting on day one of the test.

**Dares are global, not per crew.** `prompts` has no `group_id`: one dare per
date for everybody, which is the game. There is nothing per-crew to do about
dares.

**Keep a reserve past day 30.** If the test runs long, an empty Today reads
like a feed bug, and the fix cannot wait for someone to write dares that night.

**Every dare goes into a committed seed file before it is pasted.** Deleting
from `prompts` is safe only because git holds the text. A dare that exists only
in the database dies with the next purge, silently.

## Devices

- iPhone 17 simulator (iOS 26.5, `6A5D88E5-30EC-4755-84D4-0ACAB6F0CEE1`), the
  dev surface. Screenshot with `xcrun simctl io booted screenshot <path>`.
- iPhone "CPZ iPhone 16.2", `00008140-001E41AC3430801C`, bundle id
  `com.spota.spota`. **CD5YW9T737 is the PAID team id**, it carried over when
  the membership went paid, proof in [TESTFLIGHT.md](TESTFLIGHT.md). The
  distribution certificate is invisible to `security find-identity`, which is
  normal for cloud managed signing.
- **To check an animation, record it and cut it into frames.** A screenshot
  cannot catch a one second reveal and `simctl io tap` does not exist. What
  works: `xcrun simctl io <udid> recordVideo --codec h264 --force out.mov` in
  the background, launch, stop, then
  `ffmpeg -i out.mov -vf "fps=24,scale=150:-1,tile=8x4" sheet.png` for a
  contact sheet. To find the interesting window first, dump one averaged pixel
  per frame with `-vf "fps=20,scale=1:1" -f rawvideo -pix_fmt rgb24` and look
  for the colour. A debug build needs about two seconds before Flutter's first
  frame, so record long and trim after.

## Traps (learned the hard way)

- Supabase free tier PAUSES after roughly 7 idle days and the domain goes
  NXDOMAIN (curl exits 000). Wake it from the dashboard, Restore project, 1 to
  3 minutes. Data survives, no rebuild needed. `/auth/v1/health` returning 401
  means it is up.
- Free signing certificates expire in about 7 days, after which the app reads
  "no longer available" on the phone. Rebuild to re-sign, install, relaunch. If
  the certificate rotated, iOS asks you to trust the developer again under
  Settings > General > VPN & Device Management > Apple Development.
- Deploying over WiFi drops often (NWError 54). USB is close to mandatory,
  phone unlocked, Auto-Lock set to Never, Xcode closed.
- **Reinstalling wipes the player.** `flutter install` uninstalls first, and
  iOS clears NSUserDefaults with it, where the anonymous session lives. The
  player loses their name, their crew and their spots, and comes back as a new
  anonymous id.
- PostgREST: from favourites, validations or upvotes there are several join
  paths to `spots` and `players`, which makes the embed ambiguous (PGRST201).
  Always name the FK: `players!spots_player_id_fkey(...)`.
- **`notify` must keep `verify_jwt = false`.** On 22 Oct it was redeployed
  without `--no-verify-jwt`: the gateway refused every webhook and cron call
  (401) before the function ran, and no push left for 13 days. Refusals only
  show in `net._http_response`, kept 6 hours. The setting now lives in
  `supabase/config.toml`. A deploy is done when `supabase functions list` shows
  it and the next real call answers 200.
- **An APNs push key must be Sandbox & Production.** The first one was Sandbox
  only. A Key ID is not secret, give the real value in a command, and compare
  the digest from `supabase secrets list` before suspecting the key.

Agent tooling, same lesson:

- `xcode-select` points at Xcode 26.6, so the live simulator panel works.
  Typing into the simulator still needs computer-use access, declined on
  4 Aug, so go through the clipboard (pbcopy, Cmd+V, Allow Paste). Typing
  directly triggers a Scan Text popup.
- The built-in browser is unreliable at times, timeouts and frozen frames.
  Verify through `javascript_tool` (getBoundingClientRect, getComputedStyle)
  rather than pushing on screenshots.

## Where things live

| Path | What it holds |
|---|---|
| [SPEC.md](Projects/SpotA/SPEC.md) | The product and its rules, timeless |
| [HANDOFF.md](HANDOFF.md) | Current state and what to do next |
| [TESTFLIGHT.md](TESTFLIGHT.md) | Distribution: submission answers and review triggers |
| [DESIGN.md](DESIGN.md) | The visual system, the colour tokens and the open design calls |
| [I18N.md](I18N.md) | The three-language plan, shipping in build 3 |
| [MARKET.md](MARKET.md) | What the category already learned about daily photo rituals, and what it implies here |
| [CLAUDE.md](CLAUDE.md) | Working rules for Claude Code |
| [AGENTS.md](AGENTS.md) | Working rules for Codex |
| `supabase/migrations/` | Source of truth for the schema, applied with `supabase db push` |
| `supabase/_archive/migrations/` | The twelve hand-pasted migrations the baseline replaced, kept for their reasoning |
| `lib/config.dart`, `lib/theme.dart` | The only two entry points for retinting or reconfiguring the app |
| `supabase/seed/` | The daily dares and their hints, hand-pasted, never through the CLI |
| `scripts/archive_and_purge.py` | Backs the base up and empties it, run by Clement only |

`scripts/delete_player.py` deletes one player and their files, dry run by
default, run by Clement only.

## Moved from HANDOFF, 9 Dec 2026

Detail as it stood when HANDOFF.md was shortened, kept word for word. The
current state and the next moves live in HANDOFF.md.

- **Code**: `main` and `origin/main` match, the 16 Nov commits below pushed that day. Analyze clean, 70 tests, 4 new on the small copies ([photo_test.dart](test/photo_test.dart)), 3 on the comment thread gestures ([comment_edit_test.dart](test/comment_edit_test.dart)), among them 8 on the two clipboard reads of the invite against a fake clipboard ([clipboard_invite_test.dart](test/clipboard_invite_test.dart)), 4 on the top spot ([rankings_test.dart](test/rankings_test.dart)), 5 on the line under the dare ([held_notification_test.dart](test/held_notification_test.dart)).
- **Seven fixes, 16 Nov, Clement's go, committed, in no build, on no live base**. App: a reload on another day goes back to the dare ([feed.dart](lib/screens/feed.dart), [today.dart](lib/screens/today.dart)); a failed reload keeps the list and a reload keeps every loaded page; capture says a plain line when the share fails, takes a repeated post (23505) as posted, shuts the camera in the background and reopens it ([capture.dart](lib/screens/capture.dart)); each photo goes up with a small copy and a dare spot with a teaser of a few pixels ([photo.dart](lib/photo.dart)), the cards read the small copies and every photo is kept on the phone under its bucket path, emptied on sign out, account deletion, a friend removed or blocked ([spot_image.dart](lib/widgets/spot_image.dart), `cached_network_image`); a long press on somebody else's comment reports it. Base, four migrations `20261116*`: `push_health` and its daily check (`scripts/push_health.py`), the gate in the spots policy (`gate_open`, `set_tz`, `crew_progress`, `spot_owner`), thumbnails and teasers in the storage policy, `reports.comment_id`. The four applied on a local stack and the gate walked there as three players (shut: no spot, reaction, comment or photo, the teaser alone; open after a post; a day of slack with no zone; exact with a zone; a stranger sees nothing). The iOS release build compiles unsigned (`flutter build ios --release --no-codesign`). **Nothing walked on a phone or a simulator.** Not built: a capture that survives the app being killed.
- **Block B is LIVE since 11 Oct**: accounts, friends by invite link, 18 players. Backup `~/Documents/SpotA-archive-20261011-1543` (54 prompts). Builds 6 to 10 no longer work. Sign in with Apple verified on Clement's phone.
- **Server**, read back on 4 Nov: migrations through `20261104120000_notification_prefs_comment_threads.sql` applied (`comment_after`, `comment_reaction`, both off by default, the push log takes their two kinds). `notify` version 12 deployed by Clement on 4 Nov with the login check off, read from `supabase/config.toml` and read back with `supabase functions list`. **Version 10 (22 Oct) had gone out with the login check on and the gateway refused every call, so no push left from 22 Oct to 4 Nov**, through the build 27 and 28 tests. Pushes are proven again: a call at 09:17 UTC on 4 Nov answered `{"sent":8}`, 8 `post` rows in `push_log`, no APNs refusal. Not proven: that the phones showed them. The three webhooks, the hourly cron and the dares to 24 Nov as read on 19 Oct. The webhook `notify_comment_reactions` on `public.comment_reactions` INSERT exists since 4 Nov, enabled, to the `notify` address, its secret fingerprint equals the stored one; never fired yet.
- **Portfolio** (`~/OS/Projects/portfoliomai2026`, nothing unpushed): the invite page names the inviter, its "Get the beta" button copies the invite for the first launch, its small print says to come back and tap Open Spot a if nothing came up (`2eefc8c`); the privacy page says the spot may come from the photo library (`3d501f8`). All read back live.
- **a teammate works this repo locally**, three `PreToolUse` hooks in `.claude/hooks/` block a push to `main`, `service_role` use and destructive commands, cooperative only.
- **A deploy of `notify` is done only once read back**: `supabase functions list` shows `verify_jwt` false, then the next webhook answers 200 in `net._http_response` (kept 6 hours only). A refused call fails silently: nothing in the app, nothing in `push_log`.
- **The push guard refuses `git push` naming `main`**, in any repo, from a session opened here. Commit alone, give Clement the command, never chain it after a commit. `protect-destructive.sh` also refuses `rm -rf`, even in the scratchpad.
- **The portfolio has two repos.** `~/OS/Projects/portfoliomai2026` deploys through `scripts/ship.sh`, `~/pf-public` is a filtered public copy with a rewritten history, never push there. `next dev` rewrites its `AGENTS.md`, never commit that.
- **Simulator**: `flutter build ios --simulator` fails on the Flutter framework architectures under Xcode 27, `flutter run -d <udid>` builds and runs. The control tool lags one frame, take two screenshots. Its `text` action turns "@" into a quote on the Spanish keyboard, tap the on-screen "@" key. Point a test run at a local base, never the live one: README "Local stack", `--dart-define=SPOTA_SUPABASE_URL=http://127.0.0.1:54321`, codes read from Mailpit on port 54324.
- **`dart format` is not this repo's style**, never run it over `feed.dart`. The email templates must carry the code, the app asks for six digits. Email OTP Length must stay 6. Webhooks must be enabled before a hook can be created, its secret goes in HTTP Headers.
- **A publishable key reads ZERO rows and raises NOTHING.** `SUPABASE_SERVICE_ROLE` must start `sb_secret_`, an archive that does not report **54 prompts** is not one. The live base is read with `supabase db dump --linked --data-only --schema public -f <file>`, Docker up, from `Projects/SpotA`.
- **`db push` and `functions deploy` are Clement's, from his terminal**, and `db push` goes BEFORE the deploy, and before the upload of any build that reads a new table, or its crew page comes back empty (build 24 and `comment_reactions`). Check the dare range before every test run, never reseed a date somebody answered. The simulator cannot reach the team page on a day it has not posted (drop `&& spotted` in [today.dart](lib/screens/today.dart) locally, never commit it).
