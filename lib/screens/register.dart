import 'package:flutter/material.dart';

import '../main.dart';
import '../l10n/app_localizations.dart';
import '../pending_invite.dart';
import '../theme.dart';
import 'joined.dart';

// The name step, shown once, to a player who just signed in and has no player
// row yet. The sign in and the 16+ confirmation happen before it, on
// invitation.dart, so this screen only asks what the crew will see.
//
// The player row is written straight to the table: the id is the session's,
// the invite code is the column default, and the policy only lets a player
// write their own row. No function is needed since the crew went away.
//
// "I have an invite link" is the way back for a player whose invite did not
// reach the app: they refused the iOS paste prompt at the first launch, or
// copied something else meanwhile. It reads the clipboard on the tap, so the
// prompt shows here, in context, and the invite is offered on Today as usual.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _pseudoController = TextEditingController();
  bool _submitting = false;
  bool _inviteKept = false;
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    loadPendingInvite().then((code) {
      if (mounted && code != null) setState(() => _inviteKept = true);
    });
  }

  Future<void> _readInvite() async {
    setState(() => _reading = true);
    final kept = await adoptInviteFromClipboardNow();
    if (!mounted) return;
    setState(() {
      _reading = false;
      _inviteKept = kept;
    });
    if (!kept) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.registerInviteMissing)),
      );
    }
  }

  @override
  void dispose() {
    _pseudoController.dispose();
    super.dispose();
  }

  String get _pseudo =>
      _pseudoController.text.trim().replaceFirst(RegExp(r'^@+'), '');

  bool get _canSubmit => _pseudo.isNotEmpty && !_submitting;

  Future<void> _save() async {
    setState(() => _submitting = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      await supabase
          .from('players')
          .upsert({'id': uid, 'display_name': _pseudo});
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const JoinedScreen(isJoin: true)),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.registerGenericError('$e'))),
      );
      setState(() => _submitting = false);
    }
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
              const SizedBox(height: 44),
              Text(
                l10n.registerPseudoHint.toUpperCase(),
                style: text.labelSmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pseudoController,
                onChanged: (_) => setState(() {}),
                autocorrect: false,
                style: text.bodyMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                decoration: spotInputDecoration(
                  context,
                  hint: l10n.registerPseudoHint,
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.registerPseudoHelp,
                style: text.bodySmall?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 12),
              if (_inviteKept)
                Text(
                  l10n.registerInviteKept,
                  style: text.bodySmall?.copyWith(height: 1.5),
                )
              else
                SpotButton(
                  label: l10n.registerHaveInvite,
                  variant: SpotButtonVariant.text,
                  onPressed: _reading ? null : _readInvite,
                ),
              const Spacer(),
              SpotButton(
                label: _submitting
                    ? l10n.registerSubmitting
                    : l10n.registerSubmit,
                onPressed: _canSubmit ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
