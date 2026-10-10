// The invite a player opened before they had an account, kept until they do.
//
// A link opened on a fresh install lands on the sign in screen, and the code in
// it must survive the Apple sheet, the email code and the name screen. It is
// local, one value, and cleared the moment it is used or refused.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kKey = 'pending_invite_code';

// Pulls the code out of anything a player might hand the app: the full link,
// the app scheme, or the bare code typed by hand. Codes are eight letters and
// digits, matched case-insensitively by the database.
String? inviteCodeFrom(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final uri = Uri.tryParse(text);
  final tail = (uri != null && uri.pathSegments.isNotEmpty)
      ? uri.pathSegments.last
      : text;
  final code = tail.trim().toUpperCase();
  return RegExp(r'^[A-Z0-9]{6,12}$').hasMatch(code) ? code : null;
}

Future<void> savePendingInvite(String code) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, code);
  } catch (e) {
    debugPrint('[invite] save failed: $e');
  }
}

Future<String?> loadPendingInvite() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kKey);
  } catch (e) {
    debugPrint('[invite] read failed: $e');
    return null;
  }
}

Future<void> clearPendingInvite() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kKey);
  } catch (e) {
    debugPrint('[invite] clear failed: $e');
  }
}
