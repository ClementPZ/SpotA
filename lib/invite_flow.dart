// Offers the invite a player is holding, once, wherever they are.
//
// Called from Today when it opens and from the link listener in main.dart when
// a link arrives while the app is running. The guard keeps the two from
// stacking the same sheet twice when they fire on the same frame.

import 'package:flutter/material.dart';

import 'main.dart';
import 'pending_invite.dart';
import 'screens/invite_accept.dart';

bool _offering = false;

// Returns true when a friend was added, so the caller can reload its crew.
Future<bool> offerPendingInvite(NavigatorState navigator) async {
  if (_offering) return false;
  final code = await loadPendingInvite();
  if (code == null || !navigator.mounted) return false;
  _offering = true;
  try {
    final name = await supabase.rpc('peek_invite', params: {'p_code': code});
    if (!navigator.mounted) return false;
    if (name is! String) {
      // Nobody has this code. Say nothing, an old link is not the player's
      // fault, and clear it so it stops coming back.
      await clearPendingInvite();
      return false;
    }
    final added = await navigator.push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => InviteAcceptScreen(code: code, name: name),
      ),
    );
    return added ?? false;
  } catch (e) {
    debugPrint('[invite] offer failed: $e');
    return false;
  } finally {
    _offering = false;
  }
}
