import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../joined_crews.dart';
import '../main.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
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
              ScreenHeader(
                label: widget.intent.isJoin
                    ? l10n.registerHeaderJoin
                    : l10n.registerHeaderCreate,
              ),
              const SizedBox(height: 32),
              // Age gate first, pseudo second. The gate is a condition to
              // read and accept, the pseudo is a choice to make: reading
              // then choosing is the order the screen is played in, and it
              // leaves the last field the player touches right above the
              // CTA it unlocks.
              SpotTitle.marked(
                l10n.registerAgeTitle,
                style: text.displaySmall,
              ),
              const SizedBox(height: 12),
              Text(l10n.registerAgeBody, style: text.bodySmall),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(l10n.registerAgeConfirm, style: text.bodyMedium),
                  const Spacer(),
                  Switch(
                    value: _ageConfirmed,
                    onChanged: (v) => setState(() => _ageConfirmed = v),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              TextField(
                controller: _pseudoController,
                onChanged: (_) => setState(() {}),
                autocorrect: false,
                style: text.bodyMedium,
                decoration: spotInputDecoration(
                  context,
                  hint: l10n.registerPseudoHint,
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 8),
              Text(l10n.registerPseudoHelp, style: text.bodySmall),
              const Spacer(),
              SpotButton(
                label: _submitLabel(l10n),
                onPressed: _canSubmit ? _createAccount : null,
              ),
              const SizedBox(height: 12),
              // Tertiary system CTA, centred under Join crew.
              SpotButton(
                label: l10n.commonBack,
                emphasis: SpotEmphasis.system,
                variant: SpotButtonVariant.text,
                onPressed:
                    _submitting ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

