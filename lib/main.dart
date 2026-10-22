import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'invite_flow.dart';
import 'l10n/app_localizations.dart';
import 'locale.dart';
import 'notification_ask.dart';
import 'notification_routes.dart';
import 'notifications.dart';
import 'pending_invite.dart';
import 'push.dart';
import 'screens/splash.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The fonts ship in assets/fonts. Fetching them was a download on the first
  // launch and a text that swapped font under the player's eyes. Off, so a
  // variant missing from the folder fails loudly instead of quietly
  // reaching for the network.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(_fontLicenses);
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  // Wires the daily reminder plugin. It never asks for permission here, and
  // it swallows its own failures, so a broken reminder cannot block launch.
  await initNotifications();
  initPush();
  startNotificationWatcher();
  // Before runApp on purpose: read after it and the first frame paints in the
  // phone's language, then swaps. The player sees the app change its mind.
  await loadSavedLocale();
  runApp(const SpotAApp());
  unawaited(_listenForInviteLinks());
}

// The SIL Open Font License travels with the bundled fonts.
Stream<LicenseEntry> _fontLicenses() async* {
  for (final family in ['anton', 'spacegrotesk', 'worksans']) {
    yield LicenseEntryWithLineBreaks(
      ['google_fonts'],
      await rootBundle.loadString('assets/fonts/$family-OFL.txt'),
    );
  }
}

// One key for the whole app, so a link that arrives while the player is on any
// screen can still put the invite sheet on top of it.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// An invite link carries a friend's code in its last path segment, on the page
// (https://clementpz.com/spota/join/CODE) or on the app's own scheme
// (spota://join/CODE, which the simulator can open without the domain). The
// code is stored first and offered second, so a link opened before sign in
// waits for the player to get an account.
Future<void> _listenForInviteLinks() async {
  final links = AppLinks();
  Future<void> handle(Uri? uri) async {
    if (uri == null) return;
    final isJoin = uri.pathSegments.contains('join') || uri.host == 'join';
    final code = isJoin ? inviteCodeFrom(uri.toString()) : null;
    if (code == null) {
      // Not an invite: the bare Spot a link of the dare card lands on the day.
      if (!isJoin && supabase.auth.currentUser != null) openTodayFromLink();
      return;
    }
    await savePendingInvite(code);
    // Only a player who already has a row can be shown the sheet now, anyone
    // else meets it after the name step, on Today.
    final uid = supabase.auth.currentUser?.id;
    final navigator = navigatorKey.currentState;
    if (uid == null || navigator == null) return;
    final row =
        await supabase.from('players').select('id').eq('id', uid).maybeSingle();
    if (row != null && navigator.mounted) await offerPendingInvite(navigator);
  }

  try {
    final initial = await links.getInitialLink();
    await handle(initial);
    // A fresh install opened by hand, not through a link: the invite may be on
    // the clipboard, left by the join page. Never for a player with an
    // account, who would be prompted for nothing.
    if (initial == null &&
        supabase.auth.currentUser == null &&
        await loadPendingInvite() == null) {
      await adoptInviteFromClipboard();
    }
    links.uriLinkStream.listen(handle);
  } catch (e) {
    debugPrint('[links] listener failed: $e');
  }
}

// Shared Supabase client, used by every screen.
SupabaseClient get supabase => Supabase.instance.client;

class SpotAApp extends StatelessWidget {
  const SpotAApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuilds the whole app when the switcher on Today writes a new
    // language. locale null hands the choice back to the device, which is
    // what a player who never touched the switcher gets.
    return ValueListenableBuilder<Locale?>(
      valueListenable: appLocale,
      builder: (context, locale, _) => MaterialApp(
        navigatorKey: navigatorKey,
        // Brand name, never translated. It is what Android shows in the task
        // switcher.
        title: 'Spot a',
        theme: spotTheme(),
        locale: locale,
        // Both lists come straight from gen_l10n, so adding an ARB file adds
        // the language. Hand-writing supportedLocales is the classic way to
        // ship three ARB files and an app that silently stays English.
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SplashScreen(),
      ),
    );
  }
}
