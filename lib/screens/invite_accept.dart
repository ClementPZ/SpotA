import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../main.dart';
import '../config.dart';
import '../pending_invite.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';

// One friend invite, shown as a sheet over whatever the player is doing. It
// names who is asking before anything is written, because an edge in the graph
// is the only way into somebody's crew and it should never happen by accident.
//
// Declining clears the code, so the invite does not come back at every launch.
class InviteAcceptScreen extends StatefulWidget {
  const InviteAcceptScreen({super.key, required this.code, required this.name});

  final String code;
  final String name;

  @override
  State<InviteAcceptScreen> createState() => _InviteAcceptScreenState();
}

class _InviteAcceptScreenState extends State<InviteAcceptScreen> {
  bool _busy = false;

  Future<void> _accept() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await supabase.rpc('accept_invite', params: {'p_code': widget.code});
      await clearPendingInvite();
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.inviteDone(widget.name))));
      navigator.pop(true);
    } on PostgrestException catch (e) {
      final m = e.message;
      // A refusal is final, so the code goes too. Only a network failure keeps
      // it, which is the catch below.
      await clearPendingInvite();
      final text = m.contains('your crew is full')
          ? l10n.inviteYourFull(kFriendCap)
          : m.contains('their crew is full')
              ? l10n.inviteTheirFull(widget.name)
              : m.contains('own invite code')
                  ? l10n.inviteOwn
                  : l10n.inviteInvalid;
      messenger.showSnackBar(SnackBar(content: Text(text)));
      navigator.pop(false);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.registerGenericError('$e'))));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    await clearPendingInvite();
    if (mounted) Navigator.of(context).pop(false);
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
                text: l10n.inviteTitle(widget.name),
                fontSize: 36,
                marked: true,
              ),
              const SizedBox(height: 16),
              Text(l10n.inviteBody, style: text.bodyMedium?.copyWith(height: 1.5)),
              const Spacer(),
              SpotButton(
                label: l10n.inviteAccept(widget.name),
                onPressed: _busy ? null : _accept,
              ),
              const SizedBox(height: 8),
              SpotButton(
                label: l10n.linkNotNow,
                variant: SpotButtonVariant.text,
                onPressed: _busy ? null : _decline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
