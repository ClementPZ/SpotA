import 'package:flutter/material.dart';

import '../config.dart';
import '../invite.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
import 'register.dart';

// Landing screen ("Join the crew" mockup). You arrive as if you had just
// tapped Clement's invite link, so the crew is already known (seeded) and
// there is no code to type.
// CTAs: join, which runs the signup flow, in violet, and share the invite,
// in lime. A player only sees this screen once, the splash sends them to Today
// on every later launch.
class InvitationScreen extends StatelessWidget {
  const InvitationScreen({super.key});

  void _join(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RegisterScreen(
          intent: OnboardingIntent.join(demoCrewInviteCode),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
              ScreenHeader(label: l10n.invitationHeader),
              const SizedBox(height: 32),
              SpotTitle.marked(l10n.invitationTitle(demoCrewName)),
              const Spacer(),
              SpotButton(
                label: l10n.invitationJoinCta,
                onPressed: () => _join(context),
              ),
              const SizedBox(height: 12),
              SpotButton(
                label: l10n.commonShareInvite,
                emphasis: SpotEmphasis.secondary,
                onPressed: () =>
                    shareInvite(l10n: l10n, groupName: demoCrewName),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
