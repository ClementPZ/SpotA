import 'package:share_plus/share_plus.dart';

// Invite message sent through the share sheet (WhatsApp, SMS, copy...).
// The message carries NO code: there is no code entry screen in the beta,
// the app joins the seeded crew on its own, so telling someone to type one
// sends them hunting for a field that does not exist. inviteCode stays in
// the signature for the day joining becomes real, alongside the deep link
// that comes with the domain and universal links.
Future<void> shareInvite({
  required String groupName,
  String? inviteCode,
}) {
  return SharePlus.instance.share(
    ShareParams(
      text: 'Join "$groupName" on Spot a! One dare a day: find it, shoot it, '
          'post it to the crew. Nobody sees anyone else\'s spot until '
          'theirs is in.',
    ),
  );
}

// Nudge for a crew that already exists, sent from the crew page. NOT the
// invite: telling somebody already in the crew to "join" it sends them looking
// for a screen they went through weeks ago. This one carries the dare instead,
// which is the only thing that gets anyone to open the app today.
Future<void> shareNudge({
  required String groupName,
  String? promptText,
}) {
  final dare = promptText == null || promptText.isEmpty
      ? 'a dare'
      : '"spot $promptText"';
  return SharePlus.instance.share(
    ShareParams(
      text: 'Today on Spot a: $dare. I am in. Your turn, $groupName.',
    ),
  );
}
