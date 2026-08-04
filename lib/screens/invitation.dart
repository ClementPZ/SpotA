import 'package:flutter/material.dart';

import '../config.dart';
import '../invite.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
import 'feed.dart';
import 'register.dart';

// Landing screen ("Join the crew" mockup). You arrive as if you had just
// tapped Clement's invite link, so the crew is already known (seeded) and
// there is no code to type.
// CTAs: join, which runs the signup flow, in lime; share the invite, in
// green; and a system demo shortcut that drops straight onto the crew page
// signed in as Clement, skipping onboarding.
class InvitationScreen extends StatefulWidget {
  const InvitationScreen({super.key});

  @override
  State<InvitationScreen> createState() => _InvitationScreenState();
}

class _InvitationScreenState extends State<InvitationScreen> {
  bool _busy = false;

  void _join() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RegisterScreen(
          intent: OnboardingIntent.join(demoCrewInviteCode),
        ),
      ),
    );
  }

  // Demo shortcut: a fresh session attached to the seeded crew under the
  // name Clement, then straight to the crew page. The "must have spotted"
  // gate is deliberately skipped, this is a demo tool.
  Future<void> _openAsClement() async {
    setState(() => _busy = true);
    try {
      if (supabase.auth.currentUser != null) {
        await supabase.auth.signOut();
      }
      await supabase.auth.signInAnonymously();
      await supabase.rpc('join_group', params: {
        'p_code': demoCrewInviteCode,
        'p_display_name': 'Clément',
      });
      final now = DateTime.now();
      final key = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final prompt = await supabase
          .from('prompts')
          .select()
          .eq('date', key)
          .maybeSingle();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              CommunityFeedScreen(prompt: prompt ?? <String, dynamic>{}),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the crew: $e')),
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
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
              const ScreenHeader(label: 'Join', labelRest: 'the crew'),
              const SizedBox(height: 32),
              const SpotTitle(lead: 'Join ', rest: demoCrewName),
              const Spacer(),
              SpotButton(
                label: 'Join crew',
                onPressed: _busy ? null : _join,
              ),
              const SizedBox(height: 12),
              SpotButton(
                label: 'Share invite',
                intent: SpotIntent.self,
                onPressed: _busy
                    ? null
                    : () => shareInvite(
                          groupName: demoCrewName,
                          inviteCode: demoCrewInviteCode,
                        ),
              ),
              const SizedBox(height: 12),
              // System demo shortcut: the crew page without redoing onboarding.
              SpotButton(
                label: _busy ? 'Opening...' : 'Open crew as Clément',
                intent: SpotIntent.system,
                variant: SpotButtonVariant.text,
                onPressed: _busy ? null : _openAsClement,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
