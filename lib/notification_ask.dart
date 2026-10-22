import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';
import 'notifications.dart';
import 'push.dart';

// Getting a player to have notifications on, Clement's calls of 19 Oct 2026.
//
// iOS shows its own dialog ONCE per install, so everything here protects that
// one chance and, after a refusal, makes the road through Settings short:
//
//   * explain first. "Turn on" on our own screen is what opens the system
//     dialog, "Not now" leaves it unspent.
//   * after a refusal, explain once and open the Settings page on Spot a's
//     notifications. Nothing else sends a player there.
//   * watch the way back. The player flips the switch in Settings and returns,
//     the app notices on its own, re-arms the 11:55, registers the phone and
//     hides the line that asked. No second tap, no loop.
//   * ask again at most once a week, three times in all, and never again once
//     they are on. A refusal repeated forever is harassment, not a reminder.

const String kNotifAskedAtKey = 'notif_asked_at';
const String kNotifAskCountKey = 'notif_ask_count';
const Duration _kAskEvery = Duration(days: 7);
const int kMaxWeeklyAsks = 3;

// Whether the OS will deliver now. Starts true so a switch never flashes off
// before the first answer, the watcher below replaces it at launch.
final ValueNotifier<bool> notificationsOn = ValueNotifier(true);

// The weekly rule on its own, so it can be tested. `asks` counts the asks the
// weekly rule already made.
bool shouldAskAgain({
  required NotifStatus status,
  required DateTime? lastAsk,
  required int asks,
  required DateTime now,
}) {
  if (status == NotifStatus.on) return false;
  if (asks >= kMaxWeeklyAsks) return false;
  if (lastAsk != null && now.difference(lastAsk) < _kAskEvery) return false;
  return true;
}

// Records that the player was asked, now. Every ask counts for the week, the
// system dialog included, so a new player is not asked twice in a row.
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

// Whether we ever asked on this install. Android has no "never asked" state of
// its own, notificationStatus reads it from here.
Future<bool> notificationAskedBefore() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(kNotifAskedAtKey) != null;
  } catch (_) {
    return false;
  }
}

Future<void> resetNotificationAskCount() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kNotifAskCountKey);
  } catch (e) {
    debugPrint('[ask] reset failed: $e');
  }
}

// Turns on notifications through the road that suits where the permission
// stands. Used by the line on the profile, the button on the team page and the
// weekly ask. True when they are on afterwards.
Future<bool> enableNotificationsFlow(BuildContext context) async {
  final status = await notificationStatus();
  if (status == NotifStatus.on) {
    notificationsOn.value = true;
    return true;
  }
  if (!context.mounted) return false;
  final l10n = AppLocalizations.of(context)!;
  if (status == NotifStatus.notAsked) {
    // Our screen first: "Not now" must not spend the system dialog.
    final yes = await _confirm(
      context,
      title: l10n.notifAskTitle,
      body: l10n.notifAskBody,
      yes: l10n.notifAskYes,
      later: l10n.notifAskLater,
    );
    if (yes != true) return false;
    return requestAndScheduleReminder();
  }
  // Refused: the system dialog is spent, Settings is the only way back. Say so
  // once, then open it on Spot a's notifications. The return is the watcher's.
  final yes = await _confirm(
    context,
    title: l10n.notifSettingsTitle,
    body: l10n.notifSettingsBody,
    yes: l10n.notifSettingsOpen,
    later: l10n.notifAskLater,
  );
  if (yes != true) return false;
  await openNotificationSettings();
  return false;
}

Future<bool?> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  required String later,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(later),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(yes),
        ),
      ],
    ),
  );
}

// Called by Today and the team page once they are on screen: the first ask of
// a new player, then once a week while notifications are off, three times in
// all.
Future<void> offerNotificationsWeekly(BuildContext context) async {
  final status = await notificationStatus();
  notificationsOn.value = status == NotifStatus.on;
  if (status == NotifStatus.on) return;
  final SharedPreferences prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (e) {
    debugPrint('[ask] read failed: $e');
    return;
  }
  final asks = prefs.getInt(kNotifAskCountKey) ?? 0;
  final last = DateTime.tryParse(prefs.getString(kNotifAskedAtKey) ?? '');
  if (!shouldAskAgain(
    status: status,
    lastAsk: last,
    asks: asks,
    now: DateTime.now().toUtc(),
  )) {
    return;
  }
  // Counted before the dialog shows, so a crash or a swipe away still counts.
  await prefs.setInt(kNotifAskCountKey, asks + 1);
  await stampNotificationAsk();
  if (!context.mounted) return;
  await enableNotificationsFlow(context);
}

// Re-reads the permission. A player coming back from Settings with it on gets
// their reminders armed and their phone registered at once.
Future<void> refreshNotificationState() async {
  final before = notificationsOn.value;
  final on = await notificationStatus() == NotifStatus.on;
  notificationsOn.value = on;
  if (on && !before) {
    await resetNotificationAskCount();
    await rearmReminders();
    await registerForPush();
  }
}

class _ResumeWatcher with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refreshNotificationState());
      // The dares may have changed while the app slept, see rearmFromBase.
      unawaited(rearmFromBase());
      appResumed.value++;
    }
  }
}

// Bumped each time the app comes back to the foreground. The crew page listens
// and reloads, its badges and counts were only as fresh as the last pull.
final ValueNotifier<int> appResumed = ValueNotifier(0);

// Once at launch, after the binding exists.
void startNotificationWatcher() {
  WidgetsBinding.instance.addObserver(_ResumeWatcher());
  unawaited(refreshNotificationState());
}
