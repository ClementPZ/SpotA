import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';
import 'notifications.dart';

// The weekly ask, Clement's call 19 Oct 2026: a player whose notifications are
// off is asked again, once a week, at the first opening of the app.
//
// iOS shows its own system dialog ONCE per install. So "Turn on" asks the
// system while it still can (a player who never answered), and opens the
// Settings page once the system has a "no" on file: that is the only road
// back, nothing in the app can switch notifications on by itself.
//
// Every ask counts, the onboarding one included (requestAndScheduleReminder
// stamps it too), so a new player is not asked twice in a row.

const String kNotifAskedAtKey = 'notif_asked_at';
const Duration _kAskEvery = Duration(days: 7);

// Records that the player was asked, now.
Future<void> stampNotificationAsk() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      kNotifAskedAtKey,
      DateTime.now().toUtc().toIso8601String(),
    );
  } catch (e) {
    debugPrint('[ask] stamp failed: $e');
  }
}

// Called by Today and the crew page once they are on screen.
Future<void> offerNotificationsWeekly(BuildContext context) async {
  if (await notificationsEnabled()) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final last = DateTime.tryParse(prefs.getString(kNotifAskedAtKey) ?? '');
    if (last != null && DateTime.now().toUtc().difference(last) < _kAskEvery) {
      return;
    }
  } catch (e) {
    debugPrint('[ask] read failed: $e');
    return;
  }
  // Stamped before the dialog shows, so a crash or a swipe away still
  // counts as this week's ask.
  await stampNotificationAsk();
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context)!;
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.notifAskTitle),
      content: Text(l10n.notifAskBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.notifAskLater),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.notifAskYes),
        ),
      ],
    ),
  );
  if (yes != true) return;
  final granted = await requestAndScheduleReminder();
  if (!granted) await openNotificationSettings();
}
