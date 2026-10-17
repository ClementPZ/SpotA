import 'package:flutter/foundation.dart';

import 'config.dart';
import 'l10n/app_localizations.dart';
import 'main.dart';

// The free spot allowance, shared by the crew page and Today: both show the
// same button, so the window and the count are read in one place.

// Where the current free spot window opens: the latest of local midnight and
// kFreeSpotRechargeHour that is not in the future. A free spot posted before
// it no longer counts, which is the recharge.
DateTime _windowStart() {
  final now = DateTime.now();
  final evening =
      DateTime(now.year, now.month, now.day, kFreeSpotRechargeHour);
  return now.isBefore(evening) ? DateTime(now.year, now.month, now.day) : evening;
}

// The next recharge: the evening hour if it has not come yet, else the coming
// midnight.
DateTime _nextRecharge() {
  final now = DateTime.now();
  final evening =
      DateTime(now.year, now.month, now.day, kFreeSpotRechargeHour);
  return now.isBefore(evening)
      ? evening
      : DateTime(now.year, now.month, now.day + 1);
}

// How many free spots the player took in the current window. A free spot is
// one with no prompt. Asked as its own query rather than deduced from a loaded
// page: the crew page holds the whole crew's spots and a busy day could push
// mine past its end, which would hand out extra ones.
Future<int> fetchFreeSpotsUsed(String uid) async {
  final rows = await supabase
      .from('spots')
      .select('id')
      .eq('player_id', uid)
      .isFilter('prompt_id', null)
      .gte('created_at', _windowStart().toUtc().toIso8601String());
  return rows.length;
}

// Null when the count could not be read, so the button offers nothing rather
// than a free spot it cannot vouch for.
Future<int?> tryFetchFreeSpotsUsed(String uid) async {
  try {
    return await fetchFreeSpotsUsed(uid);
  } catch (e) {
    debugPrint('[free spot] count failed: $e');
    return null;
  }
}

// The allowance while it lasts, then how long until it comes back. A real
// countdown rather than a flat "24 hours", to the next recharge.
String freeSpotLabel(AppLocalizations l10n, int used) {
  if (used < kFreeSpotsPerDay) {
    return l10n.feedFreeSpot(used, kFreeSpotsPerDay);
  }
  final left = _nextRecharge().difference(DateTime.now());
  // Two messages rather than one with a unit glued on: 'h' and 'min' are not
  // the same abbreviations in every language.
  return left.inHours >= 1
      ? l10n.feedFreeSpotHours(left.inHours)
      : l10n.feedFreeSpotMinutes(left.inMinutes);
}
