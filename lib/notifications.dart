// Daily reminder, SpotA.
//
// One local notification a day, fired by the device at a fixed wall-clock
// hour. No server, no APNs key, no Firebase, no device token stored anywhere,
// so nothing here changes the App Store privacy label. Remote push stays out
// of scope, see SPEC section 11.
//
// The device does not know the prompt text, so the copy is generic. It has no
// way to know whether the player already spotted either, so the reminder
// fires either way. Accepted for the closed test.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'l10n/app_localizations.dart';

// When the reminder fires, local time. One edit to move the whole ritual.
const int kReminderHour = 12;
const int kReminderMinute = 30;

// A single id, always replaced, so rescheduling is idempotent.
const int _kReminderId = 0;

const String _kChannelId = 'daily_reminder';

final FlutterLocalNotificationsPlugin _plugin =
    FlutterLocalNotificationsPlugin();

bool _ready = false;

bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;
bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

// Loads the timezone database and points it at the device zone, then wires
// the plugin. The zone lookup is not optional: without it tz.local is UTC and
// the reminder fires at 12:30 UTC. Safe to call as often as we like.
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

// Stage 1 of the ask, at sign-up. This is the one and only time iOS shows the
// system dialog. Decline it and requesting again is a silent no-op forever,
// which is why Today falls back to the settings page instead.
Future<bool> requestAndScheduleReminder() async {
  if (kIsWeb) return false;
  await initNotifications();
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
  if (granted) await _scheduleDailyReminder();
  return granted;
}

// Stage 2, called on every Today load. Keeps the schedule alive for a player
// who granted permission, and reports back so Today knows whether to show its
// "turn the reminder on" banner.
Future<bool> syncReminder() async {
  final enabled = await notificationsEnabled();
  if (enabled) await _scheduleDailyReminder();
  return enabled;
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

// The reminder is scheduled outside any widget, so there is no BuildContext
// to read the copy from. Resolve the device languages against what the app
// actually ships, then load the delegate by hand. Going through
// supportedLocales rather than taking the first device locale is what keeps
// a phone set to German on English instead of throwing.
Future<AppLocalizations> _strings() {
  final locale = basicLocaleListResolution(
    WidgetsBinding.instance.platformDispatcher.locales,
    AppLocalizations.supportedLocales,
  );
  return AppLocalizations.delegate.load(locale);
}

Future<void> _scheduleDailyReminder() async {
  try {
    final l10n = await _strings();
    await _plugin.zonedSchedule(
      id: _kReminderId,
      // Brand name, never translated.
      title: 'Spot a',
      body: l10n.notificationBody,
      scheduledDate: _nextReminder(),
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
      // This is what turns a one-off into a daily notification at the same
      // wall-clock time.
      matchDateTimeComponents: DateTimeComponents.time,
    );
  } catch (e) {
    debugPrint('[notifications] scheduling failed: $e');
  }
}

// The next kReminderHour:kReminderMinute in local time, tomorrow if today's
// slot has already gone by.
tz.TZDateTime _nextReminder() {
  final now = tz.TZDateTime.now(tz.local);
  var next = tz.TZDateTime(
    tz.local,
    now.year,
    now.month,
    now.day,
    kReminderHour,
    kReminderMinute,
  );
  if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
  return next;
}
