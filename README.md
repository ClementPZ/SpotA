# SpotA

A daily social game. Every day one dare, "spot a ___". Players find the target in the real world, shoot it with the rear camera and themselves with the front one, and post to their team. Nobody sees anyone else's spot until they have posted their own.

Status: in private beta on TestFlight.

| Today | How it works |
| --- | --- |
| <img src="docs/screenshots/today.png" width="260"> | <img src="docs/screenshots/how-it-works.png" width="260"> |

## What it shows

- Product and design done spec first: the rules in [SPEC.md](SPEC.md), the visual system in [DESIGN.md](DESIGN.md), the dares in [DARES.md](DARES.md), the language plan in [I18N.md](I18N.md).
- One Flutter codebase for iOS and Android, with English, French and Spanish.
- Supabase for Postgres, Storage, auth and Edge Functions, with row level security on every table and SQL migrations in `supabase/`.
- Release tooling for iOS with fastlane.

## Stack

Flutter and Dart, Supabase, fastlane.

## Run

```bash
flutter pub get
flutter run -d <device-id>
```

`flutter devices` lists the targets. The iOS simulator has no camera, so capture falls back to a generated photo there. A backend needs your own Supabase project, set in `lib/config.dart`.
