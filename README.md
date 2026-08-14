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

## Where things live

| Path | What it holds |
|---|---|
| [SPEC.md](SPEC.md) | The product and its rules, timeless |
| [HANDOFF.md](HANDOFF.md) | Current state, operational traps, what to do next |
| [TESTFLIGHT.md](TESTFLIGHT.md) | Distribution: submission answers and review triggers |
| [CLAUDE.md](CLAUDE.md) | Working rules for Claude Code |
| `supabase/migrations/` | Source of truth for the schema, applied by hand |
| `lib/config.dart`, `lib/theme.dart` | The only two entry points for retinting or reconfiguring the app |
