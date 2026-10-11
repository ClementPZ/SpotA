import 'package:flutter/painting.dart' show Rect;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import 'config.dart';
import 'l10n/app_localizations.dart';
import 'prompt_text.dart';
import 'share_card.dart';

// The invite a player sends: their own link, carrying their own code. Whoever
// opens it becomes that player's friend and nobody else's, one link one edge.
// The link is a page on the portfolio that opens the app when it is installed
// and points to the store when it is not.
//
// `groupName` is no longer part of the message, the crew has no name. The
// parameter stays so the orphan community screen still compiles.
Future<void> shareInvite({
  required AppLocalizations l10n,
  required String groupName,
  required String inviteCode,
}) {
  return SharePlus.instance.share(
    ShareParams(text: l10n.inviteMessage('$kInviteLinkBase/$inviteCode')),
  );
}

// Nudge for a crew that already exists, sent from the crew page. NOT the
// invite: telling somebody already in the crew to "join" it sends them looking
// for a screen they went through weeks ago. This one carries the dare instead,
// which is the only thing that gets anyone to open the app today.
Future<void> shareNudge({
  required AppLocalizations l10n,
  required String groupName,
  String? promptText,
}) {
  final dare = promptText == null || promptText.isEmpty
      ? l10n.nudgeDareFallback
      : l10n.nudgeDare(promptText);
  return SharePlus.instance.share(
    ShareParams(text: l10n.nudgeMessage(dare, groupName)),
  );
}

// "Go wake up your crew": the day's dare as a picture, with the nudge line and
// the page link beside it, through the share sheet. No server and no push: the
// player sends it themselves, in the app they already use to talk to the crew.
Future<void> shareDareCard({
  required AppLocalizations l10n,
  required String groupName,
  required String? promptText,
  required Rect origin,
}) async {
  final hasDare = promptText != null && promptText.isNotEmpty;
  final dare = hasDare ? l10n.nudgeDare(promptText) : l10n.nudgeDareFallback;
  final file = await renderDareCard(
    dare: hasDare ? promptText : l10n.nudgeDareFallback,
    kicker: l10n.shareCardKicker,
    turn: l10n.shareCardTurn,
    foot: l10n.shareCardFoot,
  );
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      text: '${l10n.nudgeMessage(dare, groupName)}\n$kShareLink',
      sharePositionOrigin: origin,
    ),
  );
}

// "Go wake up your crew" is the first spotter's one ask of the day. Once they
// have tapped it the button is gone until tomorrow, kept on the phone: the
// date it was tapped, compared with today's.
const _kCrewWokenKey = 'crew_woken_on';

Future<bool> crewWokenToday() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kCrewWokenKey) == todayKey();
  } catch (e) {
    return false;
  }
}

Future<void> markCrewWoken() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCrewWokenKey, todayKey());
  } catch (e) {
    // The button stays for this session at worst.
  }
}

// The first spotter can close the "first spot of the day" card. It stays shut
// for the rest of the day, kept on the phone the same way, and comes back
// tomorrow if they are first again.
const _kPanelClosedKey = 'first_panel_closed_on';

Future<bool> firstPanelClosedToday() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kPanelClosedKey) == todayKey();
  } catch (e) {
    return false;
  }
}

Future<void> markFirstPanelClosed() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPanelClosedKey, todayKey());
  } catch (e) {
    // The card stays closed for this session at worst.
  }
}
