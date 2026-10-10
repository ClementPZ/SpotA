import 'package:flutter/painting.dart' show Rect;
import 'package:share_plus/share_plus.dart';

import 'config.dart';
import 'l10n/app_localizations.dart';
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
