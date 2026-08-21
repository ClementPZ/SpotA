import 'package:share_plus/share_plus.dart';

import 'l10n/app_localizations.dart';

// Invite message sent through the share sheet (WhatsApp, SMS, copy...).
// The message carries NO code: there is no code entry screen in the beta,
// the app joins the seeded crew on its own, so telling someone to type one
// sends them hunting for a field that does not exist. inviteCode stays in
// the signature for the day joining becomes real, alongside the deep link
// that comes with the domain and universal links.
// Both messages leave the app, so they follow the SENDER's language. The
// caller hands over its AppLocalizations rather than this file reaching for
// a BuildContext it does not have.
Future<void> shareInvite({
  required AppLocalizations l10n,
  required String groupName,
  String? inviteCode,
}) {
  return SharePlus.instance.share(
    ShareParams(text: l10n.inviteMessage(groupName)),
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
