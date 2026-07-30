import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/splash.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  runApp(const SpotAApp());
}

// Acces client Supabase partage par tous les ecrans.
SupabaseClient get supabase => Supabase.instance.client;

class SpotAApp extends StatelessWidget {
  const SpotAApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spot a',
      theme: spotTheme(),
      home: const SplashScreen(),
    );
  }
}
