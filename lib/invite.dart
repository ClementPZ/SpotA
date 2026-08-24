import 'package:share_plus/share_plus.dart';

import 'l10n/app_localizations.dart';

// Invite message sent through the share sheet (WhatsApp, SMS, copy...).
//
// During the test phase it carries neither the crew name nor the code: nobody
// is meant to join on their own yet, the receiver goes through Clement. The
// parameters stay in place so the call sites survive putting the real invite
// back.
// The message leaves the app, so it would follow the SENDER's language. It is
// the same English line in all three for now.
Future<void> shareInvite({
  required AppLocalizations l10n,
  required String groupName,
  required String inviteCode,
}) {
  return SharePlus.instance.share(ShareParams(text: l10n.inviteMessage));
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
