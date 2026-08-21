import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../invite.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import 'today.dart';

// Your community screen, a thin placeholder: group name and invite code,
// set large so you can read it out to friends.
// ORPHAN, nothing imports this. Kept per the CLAUDE.md no-delete rule.
class CommunityScreen extends StatelessWidget {
  const CommunityScreen({
    super.key,
    required this.groupName,
    required this.inviteCode,
  });

  final String groupName;
  final String inviteCode;

  Future<void> _copyCode(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: inviteCode));
    messenger.showSnackBar(
      const SnackBar(content: Text('Invite code copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              // ORPHAN screen, left in English on purpose: nothing imports
              // it, so no player ever reads these strings. See I18N.md.
              const ScreenHeader(label: '*Your crew*'),
              const SizedBox(height: 32),
              Text(groupName, style: text.displayMedium),
              const SizedBox(height: 40),
              Text('Invite code', style: text.titleLarge),
              const SizedBox(height: 8),
              Text(inviteCode, style: text.displayLarge),
              const SizedBox(height: 8),
              Text(
                'Share this code with your friends so they can join.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 24),
              SpotButton(
                label: 'Share invite',
                emphasis: SpotEmphasis.secondary,
                onPressed: () =>
                    shareInvite(l10n: l10n, groupName: groupName,
                        inviteCode: inviteCode),
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: () => _copyCode(context),
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy code'),
                style: TextButton.styleFrom(
                  foregroundColor: SpotColors.textMuted,
                  textStyle: text.bodyMedium,
                ),
              ),
              const Spacer(),
              SpotButton(
                label: 'Continue',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TodayScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
