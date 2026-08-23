import 'package:flutter/material.dart';

import '../main.dart';
import '../notifications.dart';
import '../l10n/app_localizations.dart';
import '../locale.dart';
import '../prompt_text.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
import 'capture.dart';
import 'feed.dart';
import 'profile.dart';
import 'rules.dart';

// Today screen: the prompt of the day plus where the player stands.
// Not spotted yet, the CTA sends them to capture. Already spotted, the crew
// feed unlocks. That gate is enforced app-side only, see RLS 0002.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, this.autoOpenFeed = false});

  // Set by the splash on a cold start. A player who already posted today
  // has nothing left to answer here, so the crew page is where they belong.
  // Today still mounts UNDERNEATH rather than being skipped, which is what
  // keeps the crew page's "Back to today" from popping into nothing.
  final bool autoOpenFeed;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  bool _loading = true;
  Map<String, dynamic>? _prompt;
  bool _spotted = false;
  String? _groupId; // the player's group, required to upload the spot
  // How many OTHER crew members are already in on today's prompt. This is
  // the whole lever: seeing it before you have posted is the point.
  int _crewSpotted = 0;
  // autoOpenFeed fires once and only once. _openFeed() calls _load() again
  // on the way back, so without this flag closing the crew page would just
  // reopen it.
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Local date, formatted like the prompts.date column (yyyy-MM-dd).
  static String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Map<String, dynamic>? prompt;
    String? groupId;
    var spotted = false;
    var crewSpotted = 0;
    // Today's prompt. If THIS fetch fails we fall back to the empty state
    // with a Retry.
    try {
      prompt = await supabase
          .from('prompts')
          .select()
          .eq('date', _todayKey())
          .maybeSingle();
    } catch (e) {
      debugPrint('[today] prompt load failed: $e');
      prompt = null;
    }
    // The player's group, and whether they already spotted today. Not fatal:
    // on failure we still show the prompt and capture stays available.
    final uid = supabase.auth.currentUser?.id;
    if (prompt != null && uid != null) {
      try {
        final me = await supabase
            .from('players')
            .select('group_id')
            .eq('id', uid)
            .maybeSingle();
        groupId = me?['group_id'] as String?;
        final spot = await supabase
            .from('spots')
            .select('id')
            .eq('player_id', uid)
            .eq('prompt_id', prompt['id'] as String)
            .maybeSingle();
        spotted = spot != null;
        // Distinct players on today's prompt, me excluded. RLS scopes the
        // read to my own crew, so there is no group filter to pass.
        final crew = await supabase
            .from('spots')
            .select('player_id')
            .eq('prompt_id', prompt['id'] as String);
        crewSpotted = {
          for (final r in crew) r['player_id'] as String,
        }.difference({uid}).length;
      } catch (e) {
        debugPrint('[today] group/spotted check failed: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _prompt = prompt;
      _groupId = groupId;
      _spotted = spotted;
      _crewSpotted = crewSpotted;
      _loading = false;
    });
    // Stage 2 of the notification ask, which only re-arms the reminder for a
    // player who already said yes. The banner that used to nag about it is
    // gone: Today is the dare, not a settings page. The switch lives in the
    // profile.
    await syncReminder();
    if (widget.autoOpenFeed && !_autoOpened && spotted && prompt != null) {
      _autoOpened = true;
      if (!mounted) return;
      await _openFeed();
    }
  }

  Future<void> _openFeed() async {
    final prompt = _prompt;
    if (prompt == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CommunityFeedScreen(prompt: prompt)),
    );
    await _load();
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    // The pseudo or the reminder may have moved while we were in there.
    await _load();
  }

  // The rules were reachable through the profile alone, two taps deep, on
  // the one screen a player opens every day. isOnboarding false, so this one
  // pops back here instead of replacing itself with Today.
  Future<void> _openRules() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RulesScreen(isOnboarding: false),
      ),
    );
  }

  Future<void> _spotIt() async {
    final prompt = _prompt;
    final groupId = _groupId;
    if (prompt == null) return;
    if (groupId == null) {
      // The crew lookup failed, which is a network problem rather than a
      // player who never joined. The bare message was a dead end, so it
      // carries a retry now.
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.todayCrewError),
          action: SnackBarAction(
              label: l10n.commonRetry, onPressed: () { _load(); }),
        ),
      );
      return;
    }
    final posted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CaptureScreen(prompt: prompt, groupId: groupId),
      ),
    );
    // Reload so the CTA flips between spotting and viewing the crew.
    await _load();
    // The payoff: posting is what unlocks the crew, so open it rather than
    // asking for one more tap.
    if (posted == true && mounted) await _openFeed();
  }

  // How many of the crew are already in, shown under the dare. Nothing at
  // zero: "0 of your crew" reads as a dead app on day one, and the empty
  // case has its own screen on the crew page.
  Widget _crewLine(TextTheme text, AppLocalizations l10n) {
    return Text.rich(
      TextSpan(
        children: spotSpans(
          l10n.todayCrewSpotted(_crewSpotted),
          base: text.bodyMedium,
          accent: text.bodyMedium?.copyWith(
            color: SpotColors.electricViolet,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // Language switcher. The menu lists the three endonyms and marks the one in
  // force, the button carries it beside a neutral flag. Never a country flag:
  // Spanish is not Spain and English is not England, and a test opening on
  // three languages at once is the wrong place to imply otherwise.
  //
  // The menu is forced onto surfaceDark because Material renders a popup
  // white by default, which on a black screen reads as a different app.
  Widget _languageSwitcher(TextTheme text, AppLocalizations l10n) {
    final current = Localizations.localeOf(context);
    return PopupMenuButton<Locale>(
      tooltip: l10n.commonLanguage,
      color: SpotColors.surfaceDark,
      onSelected: (locale) { setAppLocale(locale); },
      itemBuilder: (_) => [
        for (final locale in AppLocalizations.supportedLocales)
          PopupMenuItem<Locale>(
            value: locale,
            child: Text(
              languageLabel(locale),
              style: text.bodyMedium?.copyWith(
                color: locale.languageCode == current.languageCode
                    ? SpotColors.electricViolet
                    : SpotColors.pureWhite,
                fontWeight: locale.languageCode == current.languageCode
                    ? FontWeight.w800
                    : FontWeight.normal,
              ),
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisSize: .min,
          children: [
            const Icon(Icons.outlined_flag, size: 16,
                color: SpotColors.pureWhite),
            const SizedBox(width: 8),
            Text(languageLabel(current),
                style: text.bodySmall?.copyWith(color: SpotColors.pureWhite)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    // The dare in the language in force, English when the row has no
    // translation yet. Empty means there is nothing to show, same as null.
    final dare = promptText(_prompt);
    final hint = promptHint(_prompt);

    Widget body;
    if (_loading) {
      body = const Expanded(
        child: Center(
          child: CircularProgressIndicator(color: SpotColors.electricViolet),
        ),
      );
    } else if (dare.isEmpty) {
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Text(l10n.todayEmptyTitle, style: text.displayMedium),
            const SizedBox(height: 12),
            Text(l10n.todayEmptyBody, style: text.bodySmall),
            const Spacer(),
            SpotButton(
              label: l10n.commonRetry,
              emphasis: SpotEmphasis.system,
              variant: SpotButtonVariant.outlined,
              onPressed: _load,
            ),
          ],
        ),
      );
    } else {
      // First word in violet, as in the mockup (a | happy dog doing...).
      final space = dare.indexOf(' ');
      final lead = space == -1 ? dare : dare.substring(0, space + 1);
      final rest = space == -1 ? '' : dare.substring(space + 1);
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            SpotTitle(lead: lead, rest: rest),
            // The way in for a player with nobody around. Only the SOCIAL
            // rows carry one, and it stays quiet: it is read after the dare
            // has already failed them, never instead of it.
            if (hint != null) ...[
              const SizedBox(height: 12),
              Text(
                hint,
                style: text.bodySmall?.copyWith(color: SpotColors.textMuted),
              ),
            ],
            if (_crewSpotted > 0) ...[
              const SizedBox(height: 20),
              _crewLine(text, l10n),
            ],
            const Spacer(),
            if (_spotted) ...[
              // Viewing the crew's spots is about the spot, so violet.
              SpotButton(
                label: l10n.todaySeeCrewSpots,
                onPressed: _openFeed,
              ),
            ] else
              SpotButton(label: l10n.todayGoSpotIt, onPressed: _spotIt),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              // Rules and Profile ride the title line now, the slot the crew
              // page already uses for Profile. 'Today ...' dropped its verb
              // on 22 Aug and freed it, and the switcher needed the line
              // below to itself: three entries at 13px do not fit under a
              // French title. Icon only up here, the labels overflow beside
              // 'Aujourd'hui ...' at 28px, so the tooltip carries the name.
              // Both white: neither entry is what the screen is for.
              ScreenHeader(
                label: l10n.todayHeader,
                reverse: true,
                trailing: Row(
                  mainAxisSize: .min,
                  children: [
                    IconButton(
                      onPressed: _openRules,
                      tooltip: l10n.commonRules,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.help_outline, size: 20,
                          color: SpotColors.pureWhite),
                    ),
                    IconButton(
                      onPressed: _openProfile,
                      tooltip: l10n.commonProfile,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.person, size: 20,
                          color: SpotColors.pureWhite),
                    ),
                  ],
                ),
              ),
              // Alone on its line, right aligned where the two entries used
              // to sit. It is the only way to re-read the other two languages
              // without going through iOS Settings, I18N.md.
              Align(
                alignment: Alignment.centerRight,
                child: _languageSwitcher(text, l10n),
              ),
              const SizedBox(height: 20),
              body,
            ],
          ),
        ),
      ),
    );
  }
}
