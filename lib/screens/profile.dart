import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../account.dart';
import '../crew.dart';
import '../locale.dart';
import '../main.dart';
import '../notification_prefs.dart';
import '../notifications.dart';
import '../push.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'invitation.dart';
import 'rules.dart';

// Profile: the few things a player must be able to change on their own.
// There was no such screen at all, so a tester who mistyped their pseudo on
// the register screen carried it for the whole test, and the daily nudge
// could only be reached from a banner that nagged on Today.
// Thin on purpose: pseudo, nudge, rules, and since block B the crew list and
// the account, which is what the App Store asks of an app that makes accounts:
// take somebody out of the crew, sign out, delete the account.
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
  // The five switches, null while unread or when the read failed.
  Map<NotifPref, bool>? _prefs;
  // The friends in the crew, me excluded, and whether this session is still the
  // anonymous one of the closed test.
  List<({String id, String name})> _crew = const [];
  bool _anonymous = false;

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
      _anonymous = holdsAnonymousSession;
      // RLS scopes players to me and my friends.
      final crew = await supabase
          .from('players')
          .select('id, display_name')
          .neq('id', uid)
          .order('display_name');
      _crew = [
        for (final r in crew)
          (id: r['id'] as String, name: r['display_name'] as String? ?? '?'),
      ];
    } catch (e) {
      debugPrint('[profile] load failed: $e');
    }
    final on = await notificationsEnabled();
    final prefs = await fetchNotifPrefs();
    if (!mounted) return;
    setState(() {
      _remindersOn = on;
      _prefs = prefs;
      _loading = false;
    });
  }

  // Flips at once and flips back if the base refused, so a switch never
  // shows a choice the server does not hold.
  Future<void> _setPref(NotifPref pref, bool on) async {
    final prefs = _prefs;
    if (prefs == null) return;
    setState(() => _prefs = {...prefs, pref: on});
    final saved = await saveNotifPref(pref, on);
    if (saved || !mounted) return;
    setState(() => _prefs = {..._prefs!, pref: !on});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.profileNotifSaveFailed)),
    );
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
      setState(() => _crew = [
            for (final f in _crew)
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

  // Back to the landing with nothing behind it: the session is gone, so no
  // screen under this one may stay reachable.
  void _toLanding() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const InvitationScreen()),
      (route) => false,
    );
  }

  Future<void> _signOut() async {
    await unregisterPush();
    await supabase.auth.signOut();
    if (mounted) _toLanding();
  }

  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.profileDeleteTitle),
        content: Text(l10n.profileDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final res = await supabase.functions.invoke('delete-account');
      if (res.status != 200) throw 'HTTP ${res.status}';
      // The account is gone on the server, so a global sign out would only
      // ask it about a user it no longer has.
      await supabase.auth.signOut(scope: SignOutScope.local);
      if (mounted) _toLanding();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileDeleteFailed('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final morning =
        '$kMorningHour:${kMorningMinute.toString().padLeft(2, '0')}';
    final evening = '$kDigestHour:00';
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
                          if (_prefs != null) ...[
                            const SizedBox(height: 24),
                            _label(text, l10n.profileNotifLabel),
                            _prefsCard(text, l10n),
                          ],
                          const SizedBox(height: 24),
                          _label(text, l10n.profileCrewLabel),
                          if (_crew.isEmpty)
                            Text(l10n.profileCrewEmpty, style: text.bodySmall)
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              decoration: _cardDecoration,
                              child: Column(
                                children: [
                                  for (final friend in _crew)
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
                          const SizedBox(height: 12),
                          // A closed test session is anonymous: signing out of
                          // it would lose the account, so it is offered to be
                          // kept instead.
                          if (_anonymous)
                            _linkRow(
                              text,
                              l10n.profileKeepAccount,
                              () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const InvitationScreen(
                                    linkExisting: true,
                                  ),
                                ),
                              ),
                            )
                          else
                            _linkRow(text, l10n.profileSignOut, _signOut),
                          const SizedBox(height: 12),
                          _linkRow(
                            text,
                            l10n.profileDeleteAccount,
                            _deleteAccount,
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

  // A plain dropdown of the three endonyms, the one in force shown closed.
  // Same switch as the one on Today, setAppLocale keeps the choice on the
  // device.
  Widget _languageRow(TextTheme text) {
    final current = Localizations.localeOf(context);
    final selected = AppLocalizations.supportedLocales.firstWhere(
      (l) => l.languageCode == current.languageCode,
      orElse: () => AppLocalizations.supportedLocales.first,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: SpotColors.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SpotColors.pureWhite.withValues(alpha: 0.3),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Locale>(
          value: selected,
          isExpanded: true,
          dropdownColor: SpotColors.surfaceDark,
          icon: const Icon(Icons.expand_more, color: SpotColors.pureWhite),
          style: text.bodyMedium,
          items: [
            for (final locale in AppLocalizations.supportedLocales)
              DropdownMenuItem(
                value: locale,
                child: Text(languageLabel(locale)),
              ),
          ],
          onChanged: (locale) {
            if (locale != null) setAppLocale(locale);
          },
        ),
      ),
    );
  }

  // What reaches the phone, five switches, Clement's call 19 Oct 2026. They
  // are greyed while the OS holds notifications off: a switch that cannot
  // deliver anything would lie, the master switch above is the way in.
  Widget _prefsCard(TextTheme text, AppLocalizations l10n) {
    final prefs = _prefs!;
    final labels = {
      NotifPref.crewPost: l10n.profileNotifCrewPost,
      NotifPref.commentMine: l10n.profileNotifCommentMine,
      NotifPref.reactionMine: l10n.profileNotifReactionMine,
      NotifPref.commentAny: l10n.profileNotifCommentAny,
      NotifPref.reactionAny: l10n.profileNotifReactionAny,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: .start,
        children: [
          for (final pref in NotifPref.values)
            Row(
              children: [
                Expanded(
                  child: Text(
                    labels[pref]!,
                    style: text.bodySmall?.copyWith(
                      color: _remindersOn
                          ? SpotColors.textPrimary
                          : SpotColors.textMuted,
                    ),
                  ),
                ),
                Switch(
                  value: prefs[pref]!,
                  onChanged: _remindersOn ? (v) => _setPref(pref, v) : null,
                ),
              ],
            ),
          if (!_remindersOn)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, right: 8),
              child: Text(l10n.profileNotifOff, style: text.bodySmall),
            ),
        ],
      ),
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
