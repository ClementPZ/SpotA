import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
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

  String get _submitLabel {
    if (_submitting) return widget.intent.isJoin ? 'Joining...' : 'Creating...';
    return widget.intent.isJoin ? 'Join crew' : 'Create crew';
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
        await supabase.rpc('join_group', params: {
          'p_code': widget.intent.code,
          'p_display_name': _pseudo,
        });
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
      final message = e is PostgrestException &&
              e.message.contains('invalid invite code')
          ? 'Invalid invite code, check with your friends.'
          : 'Something went wrong, try again. ($e)';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              ScreenHeader(
                label: widget.intent.isJoin ? 'Join' : 'Create',
                labelRest: 'the crew',
              ),
              const SizedBox(height: 32),
              // Age gate first, pseudo second. The gate is a condition to
              // read and accept, the pseudo is a choice to make: reading
              // then choosing is the order the screen is played in, and it
              // leaves the last field the player touches right above the
              // CTA it unlocks.
              SpotTitle(
                lead: "I'm ",
                rest: 'older than\n13 yo',
                style: text.displaySmall,
              ),
              const SizedBox(height: 12),
              Text(
                'You must be at least 13 years old to use Spot a '
                'and join crews.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text('I confirm', style: text.bodyMedium),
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
                  hint: 'Your pseudo',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your username, visible by your crew. '
                'No personal info needed.',
                style: text.bodySmall,
              ),
              const Spacer(),
              SpotButton(
                label: _submitLabel,
                onPressed: _canSubmit ? _createAccount : null,
              ),
              const SizedBox(height: 12),
              // Tertiary system CTA, centred under Join crew.
              SpotButton(
                label: 'Back',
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

