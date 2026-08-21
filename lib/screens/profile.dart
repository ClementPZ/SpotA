import 'package:flutter/material.dart';

import '../main.dart';
import '../notifications.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import 'rules.dart';

// Profile: the few things a player must be able to change on their own.
// There was no such screen at all, so a tester who mistyped their pseudo on
// the register screen carried it for the whole test, and the daily nudge
// could only be reached from a banner that nagged on Today.
// Deliberately thin: pseudo, crew, nudge, rules. Leaving the crew and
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
  String? _groupName;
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
          .select('display_name, groups(name)')
          .eq('id', uid)
          .single();
      _savedPseudo = row['display_name'] as String? ?? '';
      _pseudoController.text = _savedPseudo;
      _groupName = (row['groups'] as Map?)?['name'] as String?;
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
    final at = '$kReminderHour:${kReminderMinute.toString().padLeft(2, '0')}';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: SpotColors.electricViolet),
                )
              : Column(
                  crossAxisAlignment: .start,
                  children: [
                    ScreenHeader(label: l10n.profileHeader),
                    const SizedBox(height: 28),
                    Expanded(
                      child: ListView(
                        children: [
                          Text(l10n.profilePseudoLabel, style: text.bodySmall),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _pseudoController,
                            onChanged: (_) => setState(() {}),
                            autocorrect: false,
                            style: text.bodyMedium,
                            decoration: spotInputDecoration(
                              context,
                              hint: l10n.profilePseudoHint,
                              prefixText: '@',
                            ),
                          ),
                          const SizedBox(height: 12),
                          SpotButton(
                            label:
                                _saving ? l10n.profileSaving : l10n.profileSave,
                            emphasis: SpotEmphasis.secondary,
                            variant: SpotButtonVariant.outlined,
                            onPressed:
                                _dirty && !_saving ? _savePseudo : null,
                          ),
                          const SizedBox(height: 32),
                          Text(l10n.profileCrewLabel, style: text.bodySmall),
                          const SizedBox(height: 6),
                          Text(_groupName ?? l10n.profileCrewUnknown,
                              style: text.bodyMedium),
                          const SizedBox(height: 32),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: .start,
                                  children: [
                                    Text(l10n.profileNudgeLabel,
                                        style: text.bodyMedium),
                                    const SizedBox(height: 2),
                                    Text(l10n.profileNudgeBody(at),
                                        style: text.bodySmall),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _remindersOn,
                                onChanged: (_) => _toggleReminders(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          SpotButton(
                            label: l10n.profileReadRules,
                            emphasis: SpotEmphasis.secondary,
                            variant: SpotButtonVariant.outlined,
                            onPressed: () => Navigator.of(context).push(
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
                      label: l10n.commonBack,
                      emphasis: SpotEmphasis.system,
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
