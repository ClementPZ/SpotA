import 'package:share_plus/share_plus.dart';

// Message d'invitation via la share sheet (WhatsApp, SMS, copie...).
// Le code seul pour l'instant: le lien profond viendra avec le domaine
// et le compte Apple Developer (universal links).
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
