import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'l10n/app_localizations.dart';
import 'notifications.dart';
import 'screens/splash.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  // Wires the daily reminder plugin. It never asks for permission here, and
  // it swallows its own failures, so a broken reminder cannot block launch.
  await initNotifications();
  runApp(const SpotAApp());
}

// Shared Supabase client, used by every screen.
SupabaseClient get supabase => Supabase.instance.client;

class SpotAApp extends StatelessWidget {
  const SpotAApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Brand name, never translated. It is what Android shows in the task
      // switcher.
      title: 'Spot a',
      theme: spotTheme(),
      // Both lists come straight from gen_l10n, so adding an ARB file adds
      // the language. Hand-writing supportedLocales is the classic way to
      // ship three ARB files and an app that silently stays English.
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SplashScreen(),
    );
  }
}
