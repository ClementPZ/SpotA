// The daily ritual, SpotA.
//
// One local notification a day, fired by the device at a fixed wall-clock
// hour: the dare of the day, at 11:55. The 19:00 reminder for a player who has
// not posted, the slay and the comment are server pushes, see
// supabase/functions/notify and push.dart.
//
// The morning one CARRIES THE DARE. The dares are seeded ahead, so Today pulls
// the next seven days on load and hands them over here: seven dated
// notifications that each know their own text, instead of one repeating
// notification that could only say something generic. A player who posts
// before 11:55 has today's cancelled, and today's alone.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'l10n/app_localizations.dart';
import 'locale.dart';
import 'main.dart';
import 'notification_ask.dart';
import 'notification_prefs.dart';
import 'notification_routes.dart';
import 'prompt_text.dart';
import 'push.dart';

// When the dare notification fires, local time. 11:55 since 19 Oct 2026,
// Clement's call, it was 7:15.
const int kMorningHour = 11;
const int kMorningMinute = 55;

// When the server sends the evening reminder, local time, to a player who has
// not posted. Display only, the schedule is the notify function's
// (DIGEST_HOUR).
const int kDigestHour = 19;

// How far ahead we arm. iOS keeps at most 64 pending notifications and this
// asks for 7, so the cap is not what limits us: the dare range is. A player
// who does not open the app for a week stops being reminded, and an empty
// range means no notification at all, README covers it.
const int kScheduledDays = 7;

// One id per day and per slot, a range and not a single always-replaced id.
// That is what lets today's 19h be cancelled while tomorrow's survives.
const int _kMorningIdBase = 100;
// The evening ids of builds up to 18, which armed a second reminder at 19h.
// Cleared on every schedule, a phone that ran them still holds them.
const int _kLegacyEveningIdBase = 200;

// The id build 4 shipped, one repeating 12:30 reminder. Every phone that ran
// build 4 still holds it, and it repeats forever on its own, so nothing in the
// new range would ever displace it: a player upgrading would get 12:30 AND
// 12h AND 19h. Cancelling an id that was never set is a no-op, so this costs
// nothing on a fresh install. It comes out when no build-4 install is left.
const int _kLegacyReminderId = 0;

const String _kChannelId = 'daily_reminder';

final FlutterLocalNotificationsPlugin _plugin =
    FlutterLocalNotificationsPlugin();

bool _ready = false;

// The week Today last handed over. Kept here so a player who grants
// permission from the profile or the feed is armed on the spot, rather than
// waiting for Today to mount again. Empty until the first load, which is the
// same silence as before.
List<Map<String, dynamic>> _cachedPrompts = const [];
bool _cachedSpottedToday = false;

bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;
bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

// Loads the timezone database and points it at the device zone, then wires
// the plugin. The zone lookup is not optional: without it tz.local is UTC and
// every slot fires on UTC's clock instead of the player's. Safe to call as
// often as we like.
Future<void> initNotifications() async {
  if (_ready || kIsWeb) return;
  try {
    tz_data.initializeTimeZones();
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
    // iOS permission is deliberately NOT requested here. Asking on cold
    // launch spends the one system dialog iOS grants us, before the player
    // knows what the app is. It is requested at sign-up instead.
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      // The only local notification is the dare, a tap lands on the day.
      onDidReceiveNotificationResponse: (_) =>
          openFromNotification(const NotificationTap(route: 'today')),
    );
    _ready = true;
  } catch (e) {
    debugPrint('[notifications] init failed: $e');
  }
}

// Whether the OS will actually deliver the reminder right now. This is the
// real system state, not what we asked for, so it also catches a player who
// turned notifications off in Settings after granting them.
Future<bool> notificationsEnabled() async {
  if (kIsWeb) return false;
  await initNotifications();
  try {
    if (_isIOS) {
      final options = await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.checkPermissions();
      return options?.isEnabled ?? false;
    }
    if (_isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.areNotificationsEnabled() ??
          false;
    }
  } catch (e) {
    debugPrint('[notifications] permission check failed: $e');
  }
  return false;
}

// Where the permission stands, which is more than on or off. "Never asked" can
// still show the system dialog, "denied" can only lead to Settings, and the
// two need different screens, notification_ask.dart.
enum NotifStatus { on, notAsked, denied }

Future<NotifStatus> notificationStatus() async {
  if (kIsWeb) return NotifStatus.denied;
  await initNotifications();
  if (_isIOS) {
    switch (await iosAuthStatus()) {
      case 'authorized' || 'provisional' || 'ephemeral':
        return NotifStatus.on;
      case 'notDetermined':
        return NotifStatus.notAsked;
      case 'denied':
        return NotifStatus.denied;
    }
  }
  // Android, or iOS that did not answer: on or off from the plugin, and "never
  // asked" from our own stamp, the OS keeps no such state there.
  if (await notificationsEnabled()) return NotifStatus.on;
  return await notificationAskedBefore()
      ? NotifStatus.denied
      : NotifStatus.notAsked;
}

// Stage 1 of the ask. iOS shows its system dialog once, ever. Decline it and
// requesting again is a silent no-op forever, which is why notification_ask.dart
// explains first and falls back to the Settings page after a refusal.
Future<bool> requestAndScheduleReminder() async {
  if (kIsWeb) return false;
  await initNotifications();
  // Any ask counts for the weekly one, notification_ask.dart.
  await stampNotificationAsk();
  var granted = false;
  try {
    if (_isIOS) {
      granted =
          await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    } else if (_isAndroid) {
      granted =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
  } catch (e) {
    debugPrint('[notifications] permission request failed: $e');
  }
  notificationsOn.value = granted;
  if (granted) {
    await resetNotificationAskCount();
    await _scheduleWeek();
    await registerForPush();
  }
  return granted;
}

// The "Today's dare is in" switch went off: whatever is armed goes.
Future<void> cancelDareReminders() async {
  if (kIsWeb) return;
  await initNotifications();
  try {
    for (var i = 0; i < kScheduledDays; i++) {
      await _plugin.cancel(id: _kMorningIdBase + i);
    }
  } catch (e) {
    debugPrint('[notifications] cancelling the dare reminders failed: $e');
  }
}

// Re-arms the week from the last prompts Today handed over, for a switch that
// moved or a permission that just came back. Empty until Today has loaded once,
// and then Today's own load does the arming, a rescheduling from nothing would
// only cancel what is armed.
Future<void> rearmReminders() async {
  if (_cachedPrompts.isEmpty || !await notificationsEnabled()) return;
  await _scheduleWeek();
}

// The week read again from the base, each time the app comes back to the
// foreground. Today arms only on its own load, and a phone left in the
// background for days kept a dare that had been changed since: on 20 Oct 2026
// the notification said "3 objects" while the app said "index finger". Quiet
// on any failure, the week already armed stays.
Future<void> rearmFromBase() async {
  if (kIsWeb) return;
  final uid = supabase.auth.currentUser?.id;
  if (uid == null || !await notificationsEnabled()) return;
  try {
    final rows = await supabase
        .from('prompts')
        .select()
        .gte('date', todayKey())
        .lte(
          'date',
          dateKey(
            DateTime.now().add(const Duration(days: kScheduledDays - 1)),
          ),
        )
        .order('date', ascending: true);
    final week = List<Map<String, dynamic>>.from(rows);
    var spotted = false;
    if (week.isNotEmpty && week.first['date'] == todayKey()) {
      final mine = await supabase
          .from('spots')
          .select('id')
          .eq('player_id', uid)
          .eq('prompt_id', week.first['id'] as String)
          .limit(1);
      spotted = mine.isNotEmpty;
    }
    _cachedPrompts = week;
    _cachedSpottedToday = spotted;
    await _scheduleWeek();
  } catch (e) {
    debugPrint('[notifications] re-arming from the base failed: $e');
  }
}

// Stage 2, called on every Today load with the week it just read. Keeps the
// schedule alive for a player who granted permission, and reports back so
// Today knows whether to show its "turn the reminder on" banner.
Future<bool> syncReminders({
  required List<Map<String, dynamic>> prompts,
  required bool spottedToday,
}) async {
  _cachedPrompts = prompts;
  _cachedSpottedToday = spottedToday;
  final enabled = await notificationsEnabled();
  if (enabled) {
    await _scheduleWeek();
    await registerForPush();
  }
  return enabled;
}

// Called the moment a spot is posted. Today's dare notification has no reason
// to fire if it has not yet, and only today's goes: the rest of the week has
// not happened yet.
Future<void> cancelTodayReminder() async {
  _cachedSpottedToday = true;
  if (kIsWeb) return;
  await initNotifications();
  try {
    await _plugin.cancel(id: _kMorningIdBase);
  } catch (e) {
    debugPrint('[notifications] cancelling today failed: $e');
  }
}

// Stage 2 recovery. On Android a player who declined can be asked again, but
// on iOS the dialog is spent, so the system settings page is the only way
// back. Opening it works on both, so we do not branch.
Future<void> openNotificationSettings() async {
  if (kIsWeb) return;
  await initNotifications();
  try {
    await _plugin.openAppNotificationSettings();
  } catch (e) {
    debugPrint('[notifications] opening settings failed: $e');
  }
}

// The notifications are scheduled outside any widget, so there is no BuildContext
// to read the copy from. resolvedLocale() answers the switcher's choice, and
// falls back to the device resolved against what the app actually ships. It
// has to be the switcher: a player who set the app to French and then gets an
// English reminder reads it as a broken app, not as a setting that only
// covers half of it.
Future<AppLocalizations> _strings() {
  return AppLocalizations.delegate.load(resolvedLocale());
}

Future<void> _scheduleWeek() async {
  try {
    final l10n = await _strings();
    // Clear the whole range first. Rescheduling has to stay idempotent, and a
    // day whose dare moved or vanished must not keep an old notification
    // alive behind it.
    await _plugin.cancel(id: _kLegacyReminderId);
    for (var i = 0; i < kScheduledDays; i++) {
      await _plugin.cancel(id: _kMorningIdBase + i);
      await _plugin.cancel(id: _kLegacyEveningIdBase + i);
    }
    // The "Today's dare is in" switch, one line for this 11:55 and the 19:00
    // push of the server. Off means nothing is armed. An unreadable switch
    // (offline) arms, a reminder the player wanted must not vanish with the
    // network.
    final prefs = await fetchNotifPrefs();
    if (prefs != null && prefs[NotifPref.dareReminder] == false) {
      debugPrint('[notifications] dare reminder switched off, none armed');
      return;
    }
    final now = tz.TZDateTime.now(tz.local);
    final today = tz.TZDateTime(tz.local, now.year, now.month, now.day);
    for (final prompt in _cachedPrompts) {
      // The dare in the player's language, the same pick Today renders.
      final dare = promptText(prompt);
      // No text, no notification. An empty body reads as a broken app.
      if (dare.isEmpty) continue;
      final date = DateTime.tryParse(prompt['date'] as String? ?? '');
      if (date == null) continue;
      // The id follows the DATE, not the row's rank, so today is always
      // offset 0 even on a day that has no dare of its own.
      final offset = tz.TZDateTime(
        tz.local,
        date.year,
        date.month,
        date.day,
      ).difference(today).inDays;
      if (offset < 0 || offset >= kScheduledDays) continue;
      // A day already answered needs no dare. Only today can be answered.
      if (offset == 0 && _cachedSpottedToday) continue;
      await _scheduleOne(
        id: _kMorningIdBase + offset,
        when: _slot(date, kMorningHour, kMorningMinute),
        body: dare,
        l10n: l10n,
      );
    }
    // What actually got armed. Fourteen silent ids are impossible to check by
    // waiting for 12h, and this is the only window onto them.
    final pending = await _plugin.pendingNotificationRequests();
    debugPrint('[notifications] ${pending.length} armed: '
        '${pending.map((r) => r.id).toList()}');
  } catch (e) {
    debugPrint('[notifications] scheduling failed: $e');
  }
}

Future<void> _scheduleOne({
  required int id,
  required tz.TZDateTime when,
  required String body,
  required AppLocalizations l10n,
}) async {
  // A slot already gone by. zonedSchedule would fire it at once, so opening
  // the app at noon would push this morning's notification.
  if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
  await _plugin.zonedSchedule(
    id: id,
    // Brand name, never translated.
    title: 'Spot a',
    body: body,
    scheduledDate: when,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        _kChannelId,
        l10n.notificationChannelName,
        channelDescription: l10n.notificationChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
    // Inexact keeps us clear of SCHEDULE_EXACT_ALARM, which Google reviews
    // and which needs a runtime grant. A nudge drifting a few minutes costs
    // nothing.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    // No matchDateTimeComponents on purpose. That flag is what made the old
    // reminder repeat forever, and a notification carrying one day's dare
    // must fire once.
  );
}

// A wall-clock slot on a given day. Built field by field rather than by
// adding a Duration to midnight: across a DST change the two differ, and it
// is the clock the player reads that has to say 12h.
tz.TZDateTime _slot(DateTime day, int hour, int minute) {
  return tz.TZDateTime(tz.local, day.year, day.month, day.day, hour, minute);
}
