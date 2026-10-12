import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../account.dart';
import '../l10n/app_localizations.dart';
import '../onboarding.dart';
import 'linked.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';

// Landing screen, and the sign in. It is also the screen that offers a closed
// test player to KEEP their account, when [linkExisting] is set: the same two
// ways in, but they attach an identity to the anonymous user they already
// have instead of making a new one (account.dart). Only that mode can be
// skipped, a new player has nothing to come back to without signing in.
//
// The age confirmation sits here, ahead of both ways in, because an account is
// made the moment either one succeeds. Nothing is stored about it.
//
// Before 11 Oct 2026 this screen took a typed crew code. A crew is now made of
// the friends a player accepted one link at a time (V2.md), so the code is no
// longer how anyone gets in.
class InvitationScreen extends StatefulWidget {
  const InvitationScreen({super.key, this.linkExisting = false});

  final bool linkExisting;

  @override
  State<InvitationScreen> createState() => _InvitationScreenState();
}

enum _Stage { choose, email, code }

class _InvitationScreenState extends State<InvitationScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  _Stage _stage = _Stage.choose;
  bool _ageConfirmed = false;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String get _email => _emailController.text.trim();
  String get _code => _codeController.text.trim();

  void _fail(Object e) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final message = e is AuthException &&
            (e.code == 'over_email_send_rate_limit' || e.statusCode == '429')
        ? l10n.authRateLimit
        : e is AuthException &&
            (e.code == 'otp_expired' || e.code == 'invalid_credentials' ||
                e.message.toLowerCase().contains('token'))
        ? l10n.authBadCode
        : l10n.registerGenericError('$e');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Runs one step with the busy flag held, and treats the player closing
  // Apple's sheet as nothing having happened.
  Future<void> _run(Future<void> Function() step) async {
    setState(() => _busy = true);
    try {
      await step();
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code != AuthorizationErrorCode.canceled) _fail(e);
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // [linked] says the identity was attached to an account the player already
  // had, which is the one case worth a word before Today (linked.dart).
  Future<void> _done({bool linked = false}) async {
    final next = linked ? const LinkedScreen() : await screenAfterSignIn();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => next),
      (route) => false,
    );
  }

  Future<void> _apple() => _run(() async {
        final linked = holdsAnonymousSession;
        await signInWithApple();
        await _done(linked: linked);
      });

  Future<void> _sendCode() => _run(() async {
        await sendEmailCode(_email);
        setState(() => _stage = _Stage.code);
      });

  Future<void> _confirm() => _run(() async {
        final linked = holdsAnonymousSession;
        await confirmEmailCode(_email, _code);
        await _done(linked: linked);
      });

  // A player who keeps the account later simply goes on to Today.
  Future<void> _skip() async {
    final next = await screenAfterSignIn();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => next),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final ready = (_ageConfirmed || widget.linkExisting) && !_busy;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: SingleChildScrollView(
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
                  text: widget.linkExisting ? l10n.linkHeader : l10n.authHeader,
                  fontSize: 36,
                  marked: true,
                ),
                if (widget.linkExisting) ...[
                  const SizedBox(height: 12),
                  Text(l10n.linkBody, style: text.bodyMedium?.copyWith(height: 1.5)),
                ],
                const SizedBox(height: 24),
                if (!widget.linkExisting) ...[
                  Text(
                    l10n.registerAgeBody,
                    style: text.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  AgeConfirm(
                    confirmed: _ageConfirmed,
                    onTap: () => setState(() => _ageConfirmed = !_ageConfirmed),
                  ),
                  const SizedBox(height: 24),
                ],
                ..._body(l10n, text, ready),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(AppLocalizations l10n, TextTheme text, bool ready) {
    switch (_stage) {
      case _Stage.choose:
        return [
          if (appleSignInAvailable) ...[
            SignInWithAppleButton(
              onPressed: ready ? _apple : null,
              height: 52,
              borderRadius: BorderRadius.circular(SpotRadius.cta),
            ),
            const SizedBox(height: 12),
          ],
          SpotButton(
            label: l10n.authEmailCta,
            emphasis: SpotEmphasis.secondary,
            onPressed: ready ? () => setState(() => _stage = _Stage.email) : null,
          ),
          if (widget.linkExisting) ...[
            const SizedBox(height: 8),
            SpotButton(
              label: l10n.linkNotNow,
              variant: SpotButtonVariant.text,
              onPressed: _busy ? null : _skip,
            ),
          ],
        ];
      case _Stage.email:
        return [
          TextField(
            controller: _emailController,
            onChanged: (_) => setState(() {}),
            autocorrect: false,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            style: text.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            decoration: spotInputDecoration(context, hint: l10n.authEmailHint),
          ),
          const SizedBox(height: 16),
          SpotButton(
            label: l10n.authSendCode,
            onPressed: (_email.contains('@') && !_busy) ? _sendCode : null,
          ),
          const SizedBox(height: 8),
          SpotButton(
            label: l10n.commonBack,
            variant: SpotButtonVariant.text,
            onPressed: _busy ? null : () => setState(() => _stage = _Stage.choose),
          ),
        ];
      case _Stage.code:
        return [
          Text(l10n.authCodeSent(_email), style: text.bodyMedium?.copyWith(height: 1.5)),
          const SizedBox(height: 12),
          TextField(
            controller: _codeController,
            // The number pad has no Done key, so the sixth digit sends itself.
            onChanged: (_) {
              setState(() {});
              if (_code.length == 6 && !_busy) _confirm();
            },
            autocorrect: false,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            style: text.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            decoration: spotInputDecoration(context, hint: l10n.authCodeHint),
          ),
          const SizedBox(height: 16),
          SpotButton(
            label: l10n.authConfirm,
            onPressed: (_code.length >= 6 && !_busy) ? _confirm : null,
          ),
          const SizedBox(height: 8),
          SpotButton(
            label: l10n.authAnother,
            variant: SpotButtonVariant.text,
            onPressed: _busy ? null : () => setState(() => _stage = _Stage.email),
          ),
        ];
    }
  }
}

// The age confirmation as one wide button rather than a switch: the whole line
// is the target, it turns lime once confirmed, and a screen reader hears a
// checkbox. Moved here from the register screen with the sign in.
class AgeConfirm extends StatelessWidget {
  const AgeConfirm({super.key, required this.confirmed, required this.onTap});

  final bool confirmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final on = confirmed;
    return Semantics(
      checked: on,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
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
                    ? const Icon(Icons.check, size: 16, color: SpotColors.stickerBlack)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.registerAgeTitle.replaceAll('*', '').replaceAll('\n', ' '),
                  style: text.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
