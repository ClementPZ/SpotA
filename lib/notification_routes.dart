import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';
import 'main.dart';
import 'member_spot.dart';
import 'prompt_text.dart';
import 'screens/member.dart';
import 'screens/today.dart';
import 'signed_urls.dart';

// Where a tap on a notification lands, Clement's call 19 Oct 2026: the screen
// the notification is about, in the right mode. A comment opens the spot with
// its comments shown, a post, a reaction or a slay open the spot, the dare and
// the evening reminder open the day.
//
// The gate holds here too: a spot of today's dare stays locked for a player
// who has not posted, so a "Sam posted" tap on such a phone opens the dare,
// not Sam's photo.
//
// A tap can arrive before the app has a home to stand on (a cold start, the
// splash still deciding between Today and the crew page). It waits until
// Today or the crew page calls markHomeReady, otherwise their own replace
// would throw the spot page away.

bool _homeReady = false;
({String route, String? spotId})? _pending;

// Called by push.dart (server pushes) and notifications.dart (the local dare).
// `route` is "today", "spot" or "comments", supabase/functions/notify.
void openFromNotification(String route, String? spotId) {
  _pending = (route: route, spotId: spotId);
  if (_homeReady) _drain();
}

// Today or the crew page is on screen and will not replace itself again.
void markHomeReady() {
  if (_homeReady) return;
  _homeReady = true;
  if (_pending != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _drain());
  }
}

Future<void> _drain() async {
  final open = _pending;
  _pending = null;
  final navigator = navigatorKey.currentState;
  final uid = supabase.auth.currentUser?.id;
  if (open == null || navigator == null || uid == null) return;
  final spotId = open.spotId;
  if (open.route == 'today' || spotId == null) {
    _goHome(navigator);
    return;
  }
  try {
    final row = await supabase
        .from('spots')
        .select('$kSpotSelect, prompt_id')
        .eq('id', spotId)
        .maybeSingle();
    // Deleted since, or out of reach (a friend removed): the day is the
    // nearest honest place.
    if (row == null) {
      _goHome(navigator);
      return;
    }
    final promptId = row['prompt_id'] as String?;
    final prompt = row['prompts'] as Map?;
    final todaysDare = promptId != null && prompt?['date'] == todayKey();
    if (todaysDare && row['player_id'] != uid) {
      final mine = await supabase
          .from('spots')
          .select('id')
          .eq('player_id', uid)
          .eq('prompt_id', promptId)
          .limit(1);
      if (mine.isEmpty) {
        _goHome(navigator);
        return;
      }
    }
    final paths = [
      row['photo_url'] as String,
      if (row['selfie_url'] != null) row['selfie_url'] as String,
    ];
    final signed = await signedUrls(paths);
    if (signed[row['photo_url'] as String] == null) {
      _goHome(navigator);
      return;
    }
    if (!navigator.mounted) return;
    final spot = memberSpotFromRow(
      row,
      signed,
      uid: uid,
      l10n: AppLocalizations.of(navigator.context)!,
    );
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => MemberSpotScreen(
          spots: [spot],
          initialIndex: 0,
          uid: uid,
          favorites: const {},
          openComments: open.route == 'comments',
        ),
      ),
    );
  } catch (e) {
    debugPrint('[routes] opening $spotId failed: $e');
  }
}

// The home of the app, rebuilt: Today decides on its own whether the player
// still has the dare to answer or goes straight to the crew page.
void _goHome(NavigatorState navigator) {
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const TodayScreen(autoOpenFeed: true)),
    (_) => false,
  );
}
