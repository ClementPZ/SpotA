// Remote push: what a server sends, the 19:00 reminder, a slay and a comment,
// see supabase/functions/notify.
//
// The 11:55 dare stays local (notifications.dart) and needs nothing from here.
// This file only gets the phone's APNs token, language and time zone to the
// base, so the notify function knows where and when to send. The native side is
// ios/Runner/AppDelegate.swift: it asks iOS to register and hands the token back
// over this channel. iOS only. Android has no push in the app yet.
//
// A token is only worth anything while notifications are allowed, so it is asked
// for after the permission is granted and again on every Today load, which is
// also how a token iOS has rotated gets replaced.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'locale.dart';
import 'main.dart';
import 'notification_routes.dart';

const MethodChannel _channel = MethodChannel('com.spota/push');
const String _kTokenKey = 'apns_token';

bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

// Listens for the token the native side hands back. Called once at launch.
void initPush() {
  if (!_isIOS) return;
  _channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'token':
        await _store(call.arguments as String);
      case 'error':
        debugPrint('[push] registration failed: ${call.arguments}');
      case 'open':
        await _takeOpen();
    }
  });
  // A push tapped while the app was closed, held by the native side until
  // now.
  _takeOpen();
}

// Where a tapped server push wants to land, see AppDelegate.swift. The native
// side holds the tap and only hands it over once, so the ping and the launch
// read can never open it twice.
Future<void> _takeOpen() async {
  try {
    final open = await _channel.invokeMethod<Map>('takeOpen');
    if (open == null) return;
    openFromNotification(
      NotificationTap(
        route: open['route'] as String? ?? 'today',
        spotId: open['spot_id'] as String?,
        kind: open['kind'] as String?,
        actor: open['actor'] as String?,
        emoji: open['emoji'] as String?,
      ),
    );
  } catch (e) {
    debugPrint('[push] reading the tapped push failed: $e');
  }
}

// The notification permission as iOS holds it: "notDetermined" (never asked,
// the system dialog is still available), "denied", "authorized", "provisional"
// or "ephemeral". Null off iOS or when the native side did not answer.
Future<String?> iosAuthStatus() async {
  if (!_isIOS) return null;
  try {
    return await _channel.invokeMethod<String>('authStatus');
  } catch (e) {
    debugPrint('[push] reading the permission failed: $e');
    return null;
  }
}

// Asks iOS for a token. Does nothing the OS has not allowed: with notifications
// off the call simply never produces one.
Future<void> registerForPush() async {
  if (!_isIOS) return;
  try {
    await _channel.invokeMethod('register');
  } catch (e) {
    debugPrint('[push] register call failed: $e');
  }
}

Future<void> _store(String token) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTokenKey, token);
    if (supabase.auth.currentUser == null) return;
    final code = appLocale.value?.languageCode ??
        PlatformDispatcher.instance.locale.languageCode;
    // The zone is what lets the server send the 19:00 reminder at 19:00 here.
    String zone = 'UTC';
    try {
      zone = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {}
    await supabase.rpc('register_device', params: {
      'p_token': token,
      'p_locale': code,
      'p_tz': zone,
    });
  } catch (e) {
    // No player row yet, or no network. The next Today load asks again.
    debugPrint('[push] storing the token failed: $e');
  }
}

// The player's time zone, for the gate the base holds since 16 Nov 2026
// (20261116110000_feed_gate.sql): "posted today's dare" is the player's day,
// and the base cannot know it without the zone. Sent once per run, from
// Today, push allowed or not. A base without the migration refuses the call,
// which is logged and tried again on the next run.
bool _zoneSent = false;

Future<void> reportZone() async {
  if (_zoneSent) return;
  try {
    if (supabase.auth.currentUser == null) return;
    final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
    await supabase.rpc('set_tz', params: {'p_tz': zone});
    _zoneSent = true;
  } catch (e) {
    debugPrint('[zone] sending the time zone failed: $e');
  }
}

// On sign out: the phone stops being this account's, so the account stops
// getting this phone's notifications. Best effort, a failure must never trap a
// player in a session they are trying to leave.
Future<void> unregisterPush() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_kTokenKey);
    if (token == null) return;
    await supabase.rpc('unregister_device', params: {'p_token': token});
    await prefs.remove(_kTokenKey);
    // Whoever signs in next on this phone sends their own zone.
    _zoneSent = false;
  } catch (e) {
    debugPrint('[push] unregistering failed: $e');
  }
}
