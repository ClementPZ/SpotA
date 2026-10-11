import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../onboarding.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';

// The word that the account worked, shown once after a closed test player
// links Apple or an email to the account they already had. Without it the
// player lands on their spots with nothing said, and cannot tell a link that
// worked from a sign in that did nothing. A brand new sign up never sees it:
// there was nothing to bring back.
class LinkedScreen extends StatelessWidget {
  const LinkedScreen({super.key});

  Future<void> _continue(BuildContext context) async {
    final next = await screenAfterSignIn();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => next),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: LogoSticker(size: 64),
              ),
              const SizedBox(height: 34),
              MissionCard(text: l10n.linkedHeader, fontSize: 36, marked: true),
              const SizedBox(height: 12),
              Text(l10n.linkedBody, style: text.bodyMedium?.copyWith(height: 1.5)),
              const Spacer(),
              SpotButton(
                label: l10n.registerSubmit,
                onPressed: () => _continue(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
