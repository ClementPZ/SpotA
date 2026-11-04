import 'package:flutter/foundation.dart';

import 'main.dart';

// The eight notification switches of the profile, six from Clement's call of
// 19 Oct 2026, the last two from 4 Nov (a comment after mine, a reaction to
// my comment), both off by default.
// "Today's dare is in" is one line for two notifications, the 11:55 the phone
// arms and the 19:00 reminder for a player who has not posted.
// They live server side, in notification_prefs, because the notify function
// is the one that reads them. A player with no row gets the defaults below,
// the column defaults of migration 20261019120000, so the first switch moved
// is what writes the row.
enum NotifPref {
  dareReminder('dare_reminder', true),
  crewPost('crew_post', true),
  commentMine('comment_mine', true),
  reactionMine('reaction_mine', false),
  commentAny('comment_any', false),
  reactionAny('reaction_any', false),
  commentAfter('comment_after', false),
  commentReaction('comment_reaction', false);

  const NotifPref(this.column, this.byDefault);

  final String column;
  final bool byDefault;
}

Map<NotifPref, bool> get notifDefaults => {
      for (final p in NotifPref.values) p: p.byDefault,
    };

// My switches, the defaults when I have no row yet, null when the read
// failed: the profile then shows nothing rather than switches that may lie.
Future<Map<NotifPref, bool>?> fetchNotifPrefs() async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return null;
  try {
    final row = await supabase
        .from('notification_prefs')
        .select()
        .eq('player_id', uid)
        .maybeSingle();
    if (row == null) return notifDefaults;
    return {
      for (final p in NotifPref.values)
        p: row[p.column] as bool? ?? p.byDefault,
    };
  } catch (e) {
    debugPrint('[prefs] read failed: $e');
    return null;
  }
}

// One switch. Upserting a single column leaves the others alone on an
// existing row and at their defaults on a new one. False on failure, so the
// switch can flip back.
Future<bool> saveNotifPref(NotifPref pref, bool on) async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return false;
  try {
    await supabase.from('notification_prefs').upsert({
      'player_id': uid,
      pref.column: on,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    return true;
  } catch (e) {
    debugPrint('[prefs] save failed: $e');
    return false;
  }
}
