// Where a player goes once they hold a session: the name step when no player
// row exists yet, Today when one does.
//
// On a network failure it answers TODAY, the same way splash.dart answered
// "has a crew" before it: a player who already has a row must never be sent
// back through the name step, which would overwrite it. Today has its own
// Retry.

import 'package:flutter/widgets.dart';

import 'main.dart';
import 'screens/register.dart';
import 'screens/today.dart';

Future<Widget> screenAfterSignIn() async {
  try {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return const TodayScreen(autoOpenFeed: true);
    final player =
        await supabase.from('players').select('id').eq('id', uid).maybeSingle();
    if (player == null) return const RegisterScreen();
  } catch (e) {
    debugPrint('[onboarding] player lookup failed: $e');
  }
  return const TodayScreen(autoOpenFeed: true);
}
