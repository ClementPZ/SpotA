// The invite a player opened before they had an account, kept until they do.
//
// A link opened on a fresh install lands on the sign in screen, and the code in
// it must survive the Apple sheet, the email code and the name screen. It is
// local, one value, and cleared the moment it is used or refused.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

// A friend's invite link, copied by the join page when a visitor without the
// app taps its buttons. The store does not carry a link through an install, so
// the page leaves it on the clipboard and the first launch picks it up. Asked
// once per install, and only the exact invite link shape is taken, anything
// else on the clipboard is left alone. iOS shows its own paste prompt, and a
// player who refuses it there is not asked again: the name screen has a button
// for that, adoptInviteFromClipboardNow.
const String _kClipboardAskedKey = 'invite_clipboard_asked';

// The page's own link, `/join/<code>`, or the one a player copied from a chat,
// `/join/from/<name>/<code>`, the name being percent encoded.
final RegExp _inviteLinkShape = RegExp(
  r'^https://clementpz\.com/spota/join/(from/[^/\s]+/)?[A-Za-z0-9]{6,12}$',
);

// The code in a text that is exactly an invite link, null for anything else.
String? inviteCodeFromLinkText(String? text) {
  final link = text?.trim();
  if (link == null || !_inviteLinkShape.hasMatch(link)) return null;
  return inviteCodeFrom(link);
}

Future<void> adoptInviteFromClipboard() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kClipboardAskedKey) == true) return;
    await prefs.setBool(_kClipboardAskedKey, true);
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    final code = inviteCodeFromLinkText(text);
    if (code != null) await savePendingInvite(code);
  } catch (e) {
    debugPrint('[invite] clipboard read failed: $e');
  }
}

// The same read, on a tap and as often as the player likes: "I have an invite
// link" on the name screen. The iOS paste prompt then appears in context.
// True when a code was kept.
Future<bool> adoptInviteFromClipboardNow() async {
  try {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    final code = inviteCodeFromLinkText(text);
    if (code == null) return false;
    await savePendingInvite(code);
    return true;
  } catch (e) {
    debugPrint('[invite] clipboard read failed: $e');
    return false;
  }
}
