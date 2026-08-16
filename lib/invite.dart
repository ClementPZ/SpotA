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
