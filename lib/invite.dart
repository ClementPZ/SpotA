import 'package:share_plus/share_plus.dart';

import 'l10n/app_localizations.dart';

// Invite message sent through the share sheet (WhatsApp, SMS, copy...).
//
// It carries the code, and it is now the only way anybody gets one. The
// landing asks for a code instead of joining a seeded crew in one tap, so an
// invite without it is an invite to a screen the receiver cannot get past.
// The deep link that would spare them the typing waits on the domain and
// universal links.
// Both messages leave the app, so they follow the SENDER's language. The
// caller hands over its AppLocalizations rather than this file reaching for
// a BuildContext it does not have.
Future<void> shareInvite({
  required AppLocalizations l10n,
  required String groupName,
  required String inviteCode,
}) {
  return SharePlus.instance.share(
    ShareParams(text: l10n.inviteMessage(groupName, inviteCode)),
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
