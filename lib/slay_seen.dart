import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'main.dart';

// Who slayed my spots since I last opened the app. A slay is a reaction row
// flagged `swept`, on a spot of mine. What this phone has already played is
// kept on the phone, one key per spot and player, so no table is needed: a
// reinstall plays the explosion once more, which is harmless. Parked for V3:
// the same event as a push notification, "Your spot slayed".
const _seenKey = 'slay_seen';

// The display names of the players whose slay on my spots this phone has not
// played yet, and marks them seen. Empty when there is none or when the
// lookup fails: a missed explosion is not worth a dialog, the failure is
// logged.
Future<List<String>> takeNewSlayers() async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return const [];
  try {
    final rows = await supabase
        .from('reactions')
        .select(
          'spot_id, voter_id, '
          'players!reactions_voter_id_fkey(display_name), '
          'spots!inner(player_id)',
        )
        .eq('swept', true)
        .eq('emoji', kReactionEmoji.first)
        .eq('spots.player_id', uid);
    final prefs = await SharedPreferences.getInstance();
    final seen = {...(prefs.getStringList(_seenKey) ?? const <String>[])};
    final names = <String>[];
    for (final row in rows) {
      final key = '${row['spot_id']}:${row['voter_id']}';
      if (seen.add(key)) {
        names.add(
          (row['players'] as Map?)?['display_name'] as String? ?? '',
        );
      }
    }
    if (names.isNotEmpty) await prefs.setStringList(_seenKey, seen.toList());
    return names;
  } catch (e) {
    debugPrint('[slay] lookup failed: $e');
    return const [];
  }
}
