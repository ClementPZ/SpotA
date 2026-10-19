import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../invite.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';
import 'today.dart';

// The last step of the opening, between the rules and Today, for every new
// player: the game starts when their friends are in, so this is where they are
// asked to bring them. Clement's call, 19 Oct 2026, build 23.
//
// It shares the player's own invite link (invite.dart), the page of the
// portfolio that carries their code and sends a visitor to the beta today and
// to the store later, never a store or TestFlight link of its own: without the
// code there is no friendship. "Not now" is as good as sharing, the invite
// stays on the team page and the feed for later.
class InviteFriendsScreen extends StatefulWidget {
  const InviteFriendsScreen({super.key});

  @override
  State<InviteFriendsScreen> createState() => _InviteFriendsScreenState();
}

class _InviteFriendsScreenState extends State<InviteFriendsScreen> {
  String? _code;
  String? _name;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final uid = supabase.auth.currentUser!.id;
      final me = await supabase
          .from('players')
          .select('invite_code, display_name')
          .eq('id', uid)
          .single();
      if (!mounted) return;
      setState(() {
        _code = me['invite_code'] as String?;
        _name = me['display_name'] as String?;
      });
    } catch (e) {
      // No code, no share button: "Not now" still goes on to Today.
      debugPrint('[invite friends] load failed: $e');
    }
  }

  void _goOn() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const TodayScreen()),
    );
  }

  // A share sheet that was closed without sending keeps the player here, they
  // may have tapped by mistake. One that went through moves on.
  Future<void> _share() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _sharing = true);
    final result = await shareInvite(
      l10n: l10n,
      groupName: l10n.crewWord,
      inviteCode: _code!,
      inviterName: _name,
    );
    if (!mounted) return;
    setState(() => _sharing = false);
    if (result.status == ShareResultStatus.success) _goOn();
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
              MissionCard(
                text: l10n.inviteFriendsTitle,
                fontSize: 36,
                marked: true,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.inviteFriendsBody,
                style: text.bodyMedium?.copyWith(height: 1.5),
              ),
              const Spacer(),
              SpotButton(
                label: l10n.teamInviteCta,
                onPressed: (_code == null || _sharing) ? null : _share,
              ),
              const SizedBox(height: 8),
              SpotButton(
                label: l10n.linkNotNow,
                variant: SpotButtonVariant.text,
                onPressed: _sharing ? null : _goOn,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
