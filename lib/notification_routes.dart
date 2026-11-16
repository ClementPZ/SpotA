import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';
import 'main.dart';
import 'member_spot.dart';
import 'prompt_text.dart';
import 'rankings.dart';
import 'screens/member.dart';
import 'screens/today.dart';
import 'signed_urls.dart';

// Where a tap on a notification lands, Clement's call 19 Oct 2026: the screen
// the notification is about, in the right mode. A comment opens the spot with
// its comments shown, a post, a reaction or a slay open the spot, the dare and
// the evening reminder open the day.
//
// The gate holds here, for EVERY spot, Clement's call 21 Oct 2026: a player
// who has not posted today's dare sees nothing of the team through a
// notification, yesterday's spots included. The tap opens the dare instead,
// the dare names what is waiting (heldNotification), and posting opens it.
//
// The spot opens inside its whole day, the team's other answers to the same
// dare one swipe away, the way the crew page opens it.
//
// A tap can arrive before the app has a home to stand on (a cold start, the
// splash still deciding between Today and the crew page). It waits until
// Today or the crew page calls markHomeReady, otherwise their own replace
// would throw the spot page away.

// What a tapped push said, see supabase/functions/notify: the route, the spot,
// and since build 24 what happened (`kind`) and who did it. A push from an
// older notify carries the route and the spot alone.
class NotificationTap {
  const NotificationTap({
    required this.route,
    this.spotId,
    this.kind,
    this.actor,
    this.emoji,
  });

  // "today", "spot" or "comments".
  final String route;
  final String? spotId;
  // "post", "comment", "reaction" or "slay".
  final String? kind;
  final String? actor;
  final String? emoji;
}

// A tap the gate held back: what it was about, for the line under the dare.
class HeldNotification {
  const HeldNotification({
    required this.tap,
    required this.ownerName,
    required this.mine,
  });

  final NotificationTap tap;
  final String ownerName;
  // The spot is the reader's own.
  final bool mine;

  // The line under the dare, naming what posting will show.
  String line(AppLocalizations l10n) {
    final actor = tap.actor;
    switch (tap.kind) {
      case 'post':
        return l10n.todayHeldPost(ownerName);
      case 'comment' when actor != null:
        return mine
            ? l10n.todayHeldCommentMine(actor)
            : l10n.todayHeldCommentAny(actor, ownerName);
      case 'reaction' when actor != null && tap.emoji != null:
        return mine
            ? l10n.todayHeldReactionMine(actor, tap.emoji!)
            : l10n.todayHeldReactionAny(actor, tap.emoji!, ownerName);
      case 'slay' when actor != null:
        return l10n.todayHeldSlay(actor);
    }
    // An older push, which does not say what happened.
    return mine ? l10n.todayHeldMine : l10n.todayHeldPost(ownerName);
  }
}

// The tap waiting for the player to post, null when there is none. Today
// draws its line, the crew page opens it once the spot is posted.
final ValueNotifier<HeldNotification?> heldNotification = ValueNotifier(null);

bool _homeReady = false;
NotificationTap? _pending;

// Called by push.dart (server pushes) and notifications.dart (the local dare).
void openFromNotification(NotificationTap tap) {
  _pending = tap;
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

// A bare Spot a link (the "wake up your team" card) opened while the app is
// already running: back to the day, the dare for a player who has not posted,
// the team page for one who has. On a cold start the splash lands there by
// itself, so nothing is queued before a home exists.
void openTodayFromLink() {
  if (!_homeReady) return;
  _pending = const NotificationTap(route: 'today');
  _drain();
}

// The spot is posted: the tap held back by the gate opens now. Called by the
// crew page once the celebration is gone.
Future<void> openHeldNotification() async {
  final held = heldNotification.value;
  if (held == null) return;
  heldNotification.value = null;
  _pending = held.tap;
  await _drain();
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
    if (!await _postedToday(uid)) {
      // The base holds the gate too since 16 Nov 2026, the spot itself is out
      // of reach until the player posts: only whose spot it is can be asked.
      final owner = await _ownerOf(spotId);
      // Deleted since, or a friend removed: nothing to hold, the day alone.
      if (owner != null) {
        heldNotification.value = HeldNotification(
          tap: open,
          ownerName: owner.name,
          mine: owner.id == uid,
        );
      }
      _goHome(navigator);
      return;
    }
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
    heldNotification.value = null;
    final day = await _dayOf(row);
    final paths = [
      for (final r in day) ...[
        r['photo_url'] as String,
        if (r['selfie_url'] != null) r['selfie_url'] as String,
      ],
    ];
    final ranks = await Future.wait([
      fetchFirstSpotIds(),
      fetchTopSpotIds(),
    ]);
    final signed = await signedUrls(paths);
    if (!navigator.mounted) return;
    final l10n = AppLocalizations.of(navigator.context)!;
    final spots = [
      for (final r in day)
        if (signed[r['photo_url'] as String] != null)
          memberSpotFromRow(
            r,
            signed,
            uid: uid,
            l10n: l10n,
            firstSpotIds: ranks[0],
            topSpotIds: ranks[1],
          ),
    ];
    final index = spots.indexWhere((s) => s.id == spotId);
    if (index < 0) {
      _goHome(navigator);
      return;
    }
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => MemberSpotScreen(
          spots: spots,
          initialIndex: index,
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

// Whose spot this is, null when it is gone or not a friend's. spot_owner
// answers with the gate shut. A base without the gate has no such function,
// there the row is still readable.
Future<({String id, String name})?> _ownerOf(String spotId) async {
  try {
    final rows =
        await supabase.rpc('spot_owner', params: {'p_spot_id': spotId}) as List;
    if (rows.isEmpty) return null;
    final row = rows.first as Map;
    return (
      id: row['player_id'] as String,
      name: row['display_name'] as String? ?? '?',
    );
  } catch (e) {
    debugPrint('[routes] spot_owner failed, reading the spot: $e');
    final row = await supabase
        .from('spots')
        .select('player_id, players!spots_player_id_fkey(display_name)')
        .eq('id', spotId)
        .maybeSingle();
    if (row == null) return null;
    return (
      id: row['player_id'] as String,
      name: (row['players'] as Map?)?['display_name'] as String? ?? '?',
    );
  }
}

// Whether the player answered today's dare. A day with no dare has nothing
// to answer, and nothing to hold back.
Future<bool> _postedToday(String uid) async {
  final prompt = await supabase
      .from('prompts')
      .select('id')
      .eq('date', todayKey())
      .maybeSingle();
  if (prompt == null) return true;
  final mine = await supabase
      .from('spots')
      .select('id')
      .eq('player_id', uid)
      .eq('prompt_id', prompt['id'] as String)
      .limit(1);
  return mine.isNotEmpty;
}

// The team's answers to the dare this spot answers, newest first like the
// crew page. A free spot answers no dare and opens alone.
Future<List<Map<String, dynamic>>> _dayOf(Map<String, dynamic> row) async {
  final promptId = row['prompt_id'] as String?;
  if (promptId == null) return [row];
  final rows = await supabase
      .from('spots')
      .select(kSpotSelect)
      .eq('prompt_id', promptId)
      .order('created_at', ascending: false);
  return List<Map<String, dynamic>>.from(rows);
}

// The home of the app, rebuilt: Today decides on its own whether the player
// still has the dare to answer or goes straight to the crew page.
void _goHome(NavigatorState navigator) {
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const TodayScreen(autoOpenFeed: true)),
    (_) => false,
  );
}
