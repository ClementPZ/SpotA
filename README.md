# SpotA

A daily social game. Every day one dare, "spot a ___". Players find the
target in the real world, shoot it with the rear camera and themselves with
the front one, and post to their crew. Nobody sees anyone else's spot until
they have posted their own.

Flutter, one codebase for iOS and Android, on Supabase for Postgres, Storage
and anonymous auth. Private, not shipped yet.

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

## Ship a TestFlight build

```bash
flutter build ipa --release
```

The `.ipa` lands in `build/ios/ipa/`, upload it with Transporter or Xcode
Organizer. Every upload needs a build number nobody has used before, bump
`version:` in pubspec.yaml. Everything App Store Connect asks for, from the
privacy label to the age rating, is answered in [TESTFLIGHT.md](TESTFLIGHT.md).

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
- PostgREST: from favourites, validations or upvotes there are several join
  paths to `spots` and `players`, which makes the embed ambiguous (PGRST201).
  Always name the FK: `players!spots_player_id_fkey(...)`.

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
| [SPEC.md](SPEC.md) | The product and its rules, timeless |
| [HANDOFF.md](HANDOFF.md) | Current state and what to do next |
| [TESTFLIGHT.md](TESTFLIGHT.md) | Distribution: submission answers and review triggers |
| [CLAUDE.md](CLAUDE.md) | Working rules for Claude Code |
| `supabase/migrations/` | Source of truth for the schema, applied with `supabase db push` |
| `supabase/_archive/migrations/` | The twelve hand-pasted migrations the baseline replaced, kept for their reasoning |
| `lib/config.dart`, `lib/theme.dart` | The only two entry points for retinting or reconfiguring the app |
