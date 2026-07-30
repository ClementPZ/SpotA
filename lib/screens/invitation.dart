import 'package:flutter/material.dart';

import '../config.dart';
import '../invite.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
import 'feed.dart';
import 'register.dart';

// Ecran d'accueil (maquette "Join the crew"): on arrive comme si on avait
// clique le lien d'invitation de Clement, la crew est deja connue (seedee),
// donc aucun code a saisir.
// CTA: rejoindre (parcours d'inscription, lime), partager l'invitation (vert),
// et un raccourci demo systeme qui ouvre directement la crew page connecte
// en tant que Clement (saute l'onboarding).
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

  // Raccourci demo: session neuve rattachee a la crew seedee sous le nom
  // Clement, puis directement la crew page (le gate "avoir spotte" est
  // volontairement saute, c'est un outil de demo).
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
              // Raccourci demo systeme: la crew page sans refaire l'onboarding.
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
