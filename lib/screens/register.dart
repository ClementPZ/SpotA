import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../joined_crews.dart';
import '../main.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'joined.dart';

// Intent picked on the Invitation screen, consumed here on Create account.
class OnboardingIntent {
  const OnboardingIntent.join(this.code)
      : isJoin = true,
        communityName = null;
  const OnboardingIntent.create(this.communityName)
      : isJoin = false,
        code = null;

  final bool isJoin;
  final String? code;
  final String? communityName;
}

// Register screen (Figma): display name, self-declared 13+ age gate, and
// Create account. The button stays greyed out until the name is filled in
// and the confirmation is ticked.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.intent});

  final OnboardingIntent intent;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _pseudoController = TextEditingController();
  bool _ageConfirmed = false;
  bool _submitting = false;

  @override
  void dispose() {
    _pseudoController.dispose();
    super.dispose();
  }

  String get _pseudo =>
      _pseudoController.text.trim().replaceFirst(RegExp(r'^@+'), '');

  bool get _canSubmit => _pseudo.isNotEmpty && _ageConfirmed && !_submitting;

  String _submitLabel(AppLocalizations l10n) {
    if (_submitting) {
      return widget.intent.isJoin
          ? l10n.registerSubmittingJoin
          : l10n.registerSubmittingCreate;
    }
    return widget.intent.isJoin
        ? l10n.registerSubmitJoin
        : l10n.registerSubmitCreate;
  }

  Future<void> _createAccount() async {
    setState(() => _submitting = true);
    try {
      // One anonymous player per install, kept for good. Signing out here
      // would mint a new player on every trip through this screen, which is
      // what the demo used to do: a tester who relaunched the app lost their
      // name and their spots, and could post a second time on the same
      // prompt. join_group upserts on the player id (0002_rls.sql), so
      // arriving here with a session already in hand is harmless.
      if (supabase.auth.currentUser == null) {
        await supabase.auth.signInAnonymously();
      }
      try {
        await _enrol();
      } on PostgrestException catch (e) {
        // The session outlived its auth user. A purge drops auth.users, but
        // the JWT already on the device stays valid until it expires, so
        // currentUser is NOT null and the branch above signs nobody in: the
        // enrol then inserts a player whose id no longer exists and the
        // foreign key stops it. Mint a fresh anonymous user and go once
        // more. Nothing is lost, the player that session pointed at went
        // down with the purge.
        if (!_isDeadSession(e)) rethrow;
        await supabase.auth.signOut();
        await supabase.auth.signInAnonymously();
        await _enrol();
      }
      if (!mounted) return;
      // Short confirmation ("Joined!"), then Today.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => JoinedScreen(isJoin: widget.intent.isJoin),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final message = e is PostgrestException &&
              e.message.contains('invalid invite code')
          ? l10n.registerInvalidCode
          : l10n.registerGenericError('$e');
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      setState(() => _submitting = false);
    }
  }

  // The two RPCs behind Create account, split out so the retry above can run
  // them again on a fresh session.
  Future<void> _enrol() async {
    if (widget.intent.isJoin) {
      final group = await supabase.rpc('join_group', params: {
        'p_code': widget.intent.code,
        'p_display_name': _pseudo,
      });
      // The switcher lists what THIS DEVICE has joined, and nothing in the
      // base can answer that: a player row carries one group_id and no
      // history. So the join is what feeds the list, joined_crews.dart.
      await rememberJoinedCrew(group);
    } else {
      await supabase.rpc('create_group', params: {
        'p_name': widget.intent.communityName,
        'p_display_name': _pseudo,
      });
    }
  }

  // 23503 is foreign_key_violation, and players_id_fkey is the constraint
  // pointing at auth.users. Together they say the signed-in id is gone.
  static bool _isDeadSession(PostgrestException e) =>
      e.code == '23503' && e.message.contains('players_id_fkey');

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
              // Back on the left, where the thumb leaves a screen, and the
              // step in pink between the two.
              Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  SpotRoundButton(
                    icon: Icons.chevron_left,
                    label: l10n.commonBack,
                    onTap:
                        _submitting ? null : () => Navigator.of(context).pop(),
                  ),
                  Flexible(
                    child: Text(
                      (widget.intent.isJoin
                              ? l10n.registerHeaderJoin
                              : l10n.registerHeaderCreate)
                          .replaceAll('*', '')
                          .toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(
                        fontSize: 12,
                        letterSpacing: 1.68,
                        color: SpotColors.pink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const SizedBox(height: 14),
              MissionCard(text: l10n.registerAgeTitle, marked: true),
              const SizedBox(height: 6),
              Text(
                l10n.registerAgeBody,
                style: text.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 14),
              _ageConfirm(text, l10n),
              const SizedBox(height: 28),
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
              const Spacer(),
              SpotButton(
                label: _submitLabel(l10n),
                onPressed: _canSubmit ? _createAccount : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // The age gate as one wide button rather than a switch: the whole line is
  // the target, it turns lime once confirmed, and a screen reader hears a
  // checkbox.
  Widget _ageConfirm(TextTheme text, AppLocalizations l10n) {
    final on = _ageConfirmed;
    return Semantics(
      checked: on,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _ageConfirmed = !_ageConfirmed),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: on
                ? SpotColors.bratLime.withValues(alpha: 0.1)
                : SpotColors.surfaceDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on
                  ? SpotColors.bratLime.withValues(alpha: 0.6)
                  : SpotColors.pureWhite.withValues(alpha: 0.1),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: on ? SpotColors.bratLime : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: on
                        ? SpotColors.stickerBlack
                        : SpotColors.pureWhite.withValues(alpha: 0.3),
                    width: 2,
                  ),
                ),
                child: on
                    ? const Icon(
                        Icons.check,
                        size: 16,
                        color: SpotColors.stickerBlack,
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.registerAgeConfirm,
                  style: text.bodyMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

