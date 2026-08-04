import 'package:share_plus/share_plus.dart';

// Invite message sent through the share sheet (WhatsApp, SMS, copy...).
// Just the code for now. The deep link comes once we have the domain and
// the Apple Developer account, for universal links.
Future<void> shareInvite({
  required String groupName,
  required String inviteCode,
}) {
  return SharePlus.instance.share(
    ShareParams(
      text: 'Join "$groupName" on Spot a! '
          'Download the app and enter invite code $inviteCode.',
    ),
  );
}
