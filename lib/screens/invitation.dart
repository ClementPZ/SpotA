import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';
import 'register.dart';

// Landing screen ("Join the crew" mockup). The crew is whatever code the
// player types.
//
// It used to join a seeded crew in one tap, standing in for arriving from an
// invite link. That stopped being tenable the moment there were two crews and
// a public beta link anyone could open: every arrival landed in the same crew
// whoever invited them, which is why the link came back off the site on
// 22 Aug. The code comes from the invite message, invite.dart carries it.
//
// A wrong code is not checked here. join_group() raises 'invalid invite code'
// and register.dart already turns that into registerInvalidCode, so the check
// happens once, in the one place that can actually answer it.
class InvitationScreen extends StatefulWidget {
  const InvitationScreen({super.key});

  @override
  State<InvitationScreen> createState() => _InvitationScreenState();
}

class _InvitationScreenState extends State<InvitationScreen> {
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  // Trimmed, never uppercased: join_group() matches on upper(p_code), so the
  // case a tester types has never mattered. The trim does. A code copied out
  // of a message carries a trailing space often enough to be worth one call.
  String get _code => _codeController.text.trim();

  void _join() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegisterScreen(intent: OnboardingIntent.join(_code)),
      ),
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
              Text(
                l10n.invitationHeader.replaceAll('*', '').toUpperCase(),
                style: text.labelLarge?.copyWith(
                  fontSize: 12,
                  letterSpacing: 1.68,
                  color: SpotColors.pink,
                ),
              ),
              const SizedBox(height: 8),
              MissionCard(
                text: l10n.invitationTitle,
                fontSize: 36,
                marked: true,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _codeController,
                onChanged: (_) => setState(() {}),
                autocorrect: false,
                // The codes are uppercase words, so the keyboard opens on
                // capitals rather than autocapitalising the first letter and
                // leaving the tester to hold shift for the rest.
                textCapitalization: TextCapitalization.characters,
                style: text.bodyMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                decoration: spotInputDecoration(
                  context,
                  hint: l10n.invitationCodeHint,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.invitationCodeHelp,
                style: text.bodySmall?.copyWith(height: 1.5),
              ),
              const Spacer(),
              // No share invite here any more. It offered to invite people to
              // a crew this arrival has not joined yet, which is the one-tap
              // funnel wearing another hat. The invite lives on the crew page,
              // where there is a crew to name and a code to carry.
              SpotButton(
                label: l10n.invitationJoinCta,
                onPressed: _code.isEmpty ? null : _join,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
