import 'package:flutter/material.dart';

import '../crew.dart';
import '../invite.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import '../theme.dart';

// The team page, Clement's call 19 Oct 2026: the friends a player accepted,
// in one place of their own, with the invite one tap away. It used to be a
// section of the profile. Opened from the three dot menu of the team page and
// from its title.
//
// Two buttons at the bottom: the invite, secondary, and "Got it", tertiary,
// which just closes. Taking somebody out of the team lives here too, it is
// deleting the edge between two players (crew.dart).
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  bool _loading = true;
  // The friends in the team, me excluded.
  List<({String id, String name})> _team = const [];
  String? _inviteCode;
  String? _myName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final uid = supabase.auth.currentUser!.id;
      final results = await Future.wait<Object>([
        // RLS scopes players to me and my friends.
        supabase
            .from('players')
            .select('id, display_name')
            .neq('id', uid)
            .order('display_name'),
        supabase
            .from('players')
            .select('invite_code, display_name')
            .eq('id', uid)
            .single(),
      ]);
      final rows = results[0] as List<dynamic>;
      _team = [
        for (final r in rows)
          (id: r['id'] as String, name: r['display_name'] as String? ?? '?'),
      ];
      final me = results[1] as Map<String, dynamic>;
      _inviteCode = me['invite_code'] as String?;
      _myName = me['display_name'] as String?;
    } catch (e) {
      debugPrint('[team] load failed: $e');
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _removeFriend(({String id, String name}) friend) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.memberRemoveFriend(friend.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.authConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await removeFriend(friend.id);
      if (!mounted) return;
      setState(() => _team = [
            for (final f in _team)
              if (f.id != friend.id) f,
          ]);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.memberRemovedDone(friend.name))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.memberActionFailed('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: SpotColors.bratLime),
                )
              : Column(
                  crossAxisAlignment: .start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: MissionCard(
                              text: l10n.teamHeader,
                              fontSize: 26,
                              marked: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SpotRoundButton(
                          icon: Icons.close,
                          label: l10n.commonBack,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: ListView(
                        children: [
                          if (_team.isEmpty)
                            Text(l10n.profileCrewEmpty, style: text.bodySmall)
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: SpotColors.surfaceDark,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: SpotColors.pureWhite
                                      .withValues(alpha: 0.1),
                                ),
                              ),
                              child: Column(
                                children: [
                                  for (final friend in _team)
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '@${friend.name}',
                                            style: text.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: l10n
                                              .memberRemoveFriend(friend.name),
                                          icon: const Icon(
                                            Icons.person_remove_outlined,
                                            size: 20,
                                            color: SpotColors.violetSoft,
                                          ),
                                          onPressed: () => _removeFriend(friend),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // The invite, secondary. Its own link carries the player's
                    // own code, shareInvite (invite.dart).
                    if (_inviteCode != null) ...[
                      SpotButton(
                        label: l10n.teamInviteCta,
                        emphasis: SpotEmphasis.secondary,
                        variant: SpotButtonVariant.outlined,
                        onPressed: () => shareInvite(
                          l10n: l10n,
                          groupName: l10n.crewWord,
                          inviteCode: _inviteCode!,
                          inviterName: _myName,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SpotButton(
                      label: l10n.teamDoneCta,
                      emphasis: SpotEmphasis.tertiary,
                      variant: SpotButtonVariant.text,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
