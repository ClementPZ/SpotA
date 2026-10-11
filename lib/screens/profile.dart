import 'package:flutter/material.dart';

import '../locale.dart';
import '../main.dart';
import '../notifications.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'rules.dart';

// Profile: the few things a player must be able to change on their own.
// There was no such screen at all, so a tester who mistyped their pseudo on
// the register screen carried it for the whole test, and the daily nudge
// could only be reached from a banner that nagged on Today.
// Deliberately thin: pseudo, nudge, rules. Leaving the crew and
// deleting the account are real gaps, tolerated on TestFlight, and neither
// belongs in a same-day change.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _pseudoController = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String _savedPseudo = '';
  // Starts true so the switch never flashes off before the OS answers.
  bool _remindersOn = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pseudoController.dispose();
    super.dispose();
  }

  String get _pseudo =>
      _pseudoController.text.trim().replaceFirst(RegExp(r'^@+'), '');

  bool get _dirty => _pseudo.isNotEmpty && _pseudo != _savedPseudo;

  Future<void> _load() async {
    try {
      final uid = supabase.auth.currentUser!.id;
      final row = await supabase
          .from('players')
          .select('display_name')
          .eq('id', uid)
          .single();
      _savedPseudo = row['display_name'] as String? ?? '';
      _pseudoController.text = _savedPseudo;
    } catch (e) {
      debugPrint('[profile] load failed: $e');
    }
    final on = await notificationsEnabled();
    if (!mounted) return;
    setState(() {
      _remindersOn = on;
      _loading = false;
    });
  }

  Future<void> _savePseudo() async {
    final next = _pseudo;
    setState(() => _saving = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      // RLS players_update_self already scopes this to my own row.
      await supabase
          .from('players')
          .update({'display_name': next}).eq('id', uid);
      _savedPseudo = next;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.profileNameUpdated)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(
              content:
                  Text(AppLocalizations.of(context)!.profileSaveFailed('$e'))));
    }
    if (!mounted) return;
    setState(() => _saving = false);
  }

  // The OS owns this setting both ways. Granting is only possible while iOS
  // has not spent its one dialog, and revoking is never possible from here,
  // so both roads lead to the settings page when the request does nothing.
  Future<void> _toggleReminders() async {
    if (_remindersOn) {
      await openNotificationSettings();
    } else {
      final granted = await requestAndScheduleReminder();
      if (!granted) await openNotificationSettings();
    }
    final on = await notificationsEnabled();
    if (!mounted) return;
    setState(() => _remindersOn = on);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final morning =
        '$kMorningHour:${kMorningMinute.toString().padLeft(2, '0')}';
    final evening =
        '$kEveningHour:${kEveningMinute.toString().padLeft(2, '0')}';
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
                        // Expanded, so the title takes the line up to the
                        // button and only wraps when it truly has to. The
                        // Align lets the card hug its words.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: MissionCard(
                              text: l10n.profileHeader,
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
                    const SizedBox(height: 14),
                    Expanded(
                      child: ListView(
                        children: [
                          _label(text, l10n.profilePseudoLabel),
                          // The field and its save side by side, the button
                          // live only once the pseudo actually changed.
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _pseudoController,
                                  onChanged: (_) => setState(() {}),
                                  autocorrect: false,
                                  style: text.bodyMedium?.copyWith(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  decoration: spotInputDecoration(
                                    context,
                                    hint: l10n.profilePseudoHint,
                                    prefixText: '@',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _saveButton(text, l10n),
                            ],
                          ),
                          const SizedBox(height: 24),
                          _label(text, l10n.commonLanguage),
                          _languageRow(text),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: _label(
                                  text,
                                  l10n.profileNudgeLabel,
                                  bottom: 0,
                                ),
                              ),
                              Switch(
                                value: _remindersOn,
                                onChanged: (_) => _toggleReminders(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // The two hours, read off the constants that arm
                          // them, so the card cannot drift from the clock.
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            decoration: _cardDecoration,
                            child: Column(
                              children: [
                                _nudgeRow(
                                    text, morning, l10n.profileNudgeMorning),
                                Divider(
                                  height: 1,
                                  color: SpotColors.pureWhite
                                      .withValues(alpha: 0.08),
                                ),
                                _nudgeRow(
                                    text, evening, l10n.profileNudgeEvening),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          _linkRow(
                            text,
                            l10n.profileReadRules,
                            () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const RulesScreen(isOnboarding: false),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SpotButton(
                      label: l10n.profileDoneCta,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  static final _cardDecoration = BoxDecoration(
    color: SpotColors.surfaceDark,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: SpotColors.pureWhite.withValues(alpha: 0.1)),
  );

  // A small capital label over a block.
  Widget _label(TextTheme text, String label, {double bottom = 10}) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Text(label.toUpperCase(), style: text.labelSmall),
    );
  }

  // The lime sticker beside the pseudo field. It melts while there is
  // nothing to save.
  Widget _saveButton(TextTheme text, AppLocalizations l10n) {
    final live = _dirty && !_saving;
    return SizedBox(
      height: 52,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: SpotColors.bratLime,
          foregroundColor: SpotColors.stickerBlack,
          disabledBackgroundColor: Color.lerp(
              SpotColors.bratLime, SpotColors.surfaceButton, 0.55),
          disabledForegroundColor: SpotColors.stickerBlack,
          side: const BorderSide(
            color: SpotColors.stickerBlack,
            width: SpotSizes.stickerBorder,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SpotRadius.ctaQuiet),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: text.labelLarge?.copyWith(fontSize: 13),
        ),
        onPressed: live ? _savePseudo : null,
        child: Text(
          (_saving ? l10n.profileSaving : l10n.profileSave).toUpperCase(),
        ),
      ),
    );
  }

  // The three endonyms side by side, the one in force in violet. Same switch
  // as the one on Today, setAppLocale keeps the choice on the device.
  Widget _languageRow(TextTheme text) {
    final current = Localizations.localeOf(context);
    return Row(
      children: [
        for (final locale in AppLocalizations.supportedLocales) ...[
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: SpotColors.pureWhite,
                backgroundColor: locale.languageCode == current.languageCode
                    ? SpotColors.electricViolet
                    : null,
                side: BorderSide(
                  color: SpotColors.pureWhite.withValues(alpha: 0.3),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SpotRadius.ctaQuiet),
                ),
              ),
              onPressed: () => setAppLocale(locale),
              child: Text(languageLabel(locale), style: text.bodyMedium),
            ),
          ),
          if (locale != AppLocalizations.supportedLocales.last)
            const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _nudgeRow(TextTheme text, String hour, String body) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              hour,
              style: text.titleMedium?.copyWith(
                fontSize: 22,
                color: SpotColors.bratLime,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              body,
              style: text.bodySmall?.copyWith(
                height: 1.4,
                color: SpotColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // A full width row that leads somewhere, with its chevron.
  Widget _linkRow(TextTheme text, String label, VoidCallback onTap) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: SpotColors.textPrimary,
        padding: const EdgeInsets.all(16),
        side: BorderSide(color: SpotColors.pureWhite.withValues(alpha: 0.3)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      onPressed: onTap,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const Icon(
            Icons.chevron_right,
            size: 20,
            color: SpotColors.violetSoft,
          ),
        ],
      ),
    );
  }
}
