// Every crew this device has joined, so the switcher has a list to show.
//
// Local on purpose, and it is the whole reason the switcher costs no schema.
// The base has no notion of "crews I have been in": a player row carries one
// group_id and no history, and giving it one would mean a table, its policies
// and a migration, for a tester convenience. A device that only ever typed
// one code holds one entry and never sees the feature, which is correct.
//
// It is also why the switcher can never reach a crew nobody on this phone
// joined. The stored code is the code the tester typed, join_group() still
// checks it, and RLS is untouched.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kPrefKey = 'joined_crews';
// Splits the code from the name inside one stored entry. A crew name may hold
// anything somebody typed, including the obvious separators. A NUL never
// survives a text field, so it is the one character neither side can carry.
const String _kSep = '\u0000';

@immutable
class JoinedCrew {
  const JoinedCrew({required this.code, required this.name});

  final String code;
  final String name;
}

Future<List<JoinedCrew>> loadJoinedCrews() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kPrefKey) ?? const <String>[];
    final crews = <JoinedCrew>[];
    for (final entry in raw) {
      final cut = entry.indexOf(_kSep);
      // A malformed entry is skipped rather than thrown on. This list is a
      // convenience, and losing the switcher beats losing the crew page.
      if (cut <= 0) continue;
      crews.add(JoinedCrew(
        code: entry.substring(0, cut),
        name: entry.substring(cut + 1),
      ));
    }
    return crews;
  } catch (e) {
    debugPrint('[crews] read failed: $e');
    return const <JoinedCrew>[];
  }
}

// Called on every successful join, the switch included. Takes join_group()'s
// returned row rather than the typed code, so the name stored is the crew's
// own and not whatever case the tester happened to use. Anything that is not
// a row with both fields is ignored: a failed remember costs the switcher an
// entry, it must never cost the join itself.
Future<void> rememberJoinedCrew(dynamic groupRow) async {
  if (groupRow is! Map) return;
  final code = groupRow['invite_code'];
  final name = groupRow['name'];
  if (code is! String || name is! String || code.isEmpty) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kPrefKey) ?? const <String>[];
    // Re-joining a crew already listed refreshes its name in place instead of
    // doubling the entry. Crew A was renamed once already.
    final kept = raw.where((e) => !e.startsWith('$code$_kSep')).toList();
    kept.add('$code$_kSep$name');
    await prefs.setStringList(_kPrefKey, kept);
  } catch (e) {
    debugPrint('[crews] write failed: $e');
  }
}
