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
//
// `inviterName` rides in the link's path, `/from/<name>/<code>`, so the preview
// a messaging app draws under it can say "<name> invited you" without the
// portfolio ever reading the player list: the base answers a code to signed in
// players only, on purpose. The app reads the code off the LAST segment, so the
// name in front of it changes nothing for whoever opens the link. Old links,
// `/<code>` alone, keep working and preview as "A friend invited you".
Future<ShareResult> shareInvite({
  required AppLocalizations l10n,
  required String groupName,
  required String inviteCode,
  String? inviterName,
}) {
  // The link alone, Clement's call 19 Oct 2026: the picture under it, drawn by
  // the page the link opens, already says the invite, so no sentence rides in
  // the message.
  return SharePlus.instance.share(
    ShareParams(text: inviteLink(inviteCode, inviterName)),
  );
}

// The link a player sends, see shareInvite. The name is cut to 24 characters,
// the length the preview image can draw.
String inviteLink(String inviteCode, String? inviterName) {
  var name = (inviterName ?? '').trim();
  if (name.length > 24) name = name.substring(0, 24).trim();
  if (name.isEmpty) return '$kInviteLinkBase/$inviteCode';
  return '$kInviteLinkBase/from/${Uri.encodeComponent(name)}/$inviteCode';
}

// The link under a shared spot card: the player's own invite, so whoever
// taps it lands on the join page that names them and becomes their friend,
// Clement's call 21 Oct 2026. The bare page link is the fallback when the code
// could not be read. The dare card ("wake up your team") keeps the bare link,
// it speaks to the team already there and opens the app on the dare.
String shareLinkFor(String? inviteCode, String? inviterName) =>
    inviteCode == null || inviteCode.isEmpty
        ? kShareLink
        : inviteLink(inviteCode, inviterName);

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

// "Go wake up your crew": the day's dare as a picture, with "I am in, your
// turn" and the page link beside it, through the share sheet. The picture
// already says the dare, so the text does not. No server and no push: the
// player sends it themselves, in the app they already use to talk to the crew.
Future<void> shareDareCard({
  required AppLocalizations l10n,
  required String groupName,
  required String? promptText,
  required Rect origin,
  required String link,
}) async {
  final hasDare = promptText != null && promptText.isNotEmpty;
  final file = await renderDareCard(
    dare: hasDare ? promptText : l10n.nudgeDareFallback,
    kicker: l10n.shareCardKicker,
    turn: l10n.shareCardTurn,
    foot: l10n.shareCardFoot,
  );
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      // The picture and the link, nothing else, Clement's call 19 Oct 2026: the
      // card already says the dare and "your turn", words around it were noise.
      text: link,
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
