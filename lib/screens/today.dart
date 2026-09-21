import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../notifications.dart';
import '../l10n/app_localizations.dart';
import '../prompt_text.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/screen_nav.dart';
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
  // Signed URLs of OTHER crew members' photos for today's prompt, shown
  // blurred. This is the whole lever: seeing shapes you want to unlock
  // before you have posted is the point. Arbitration 4, V2.md: blurring
  // happens on the device, the real photo is downloaded before it is
  // hidden, same as the app-side gate on the feed itself.
  List<String> _crewPhotoUrls = [];
  // autoOpenFeed fires once and only once. _openFeed() calls _load() again
  // on the way back, so without this flag closing the crew page would just
  // reopen it.
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Map<String, dynamic>? prompt;
    String? groupId;
    var spotted = false;
    var crewPhotoUrls = <String>[];
    // Today's prompt AND the week behind it, in one round trip. The screen
    // reads the first day, the notifications read all seven: a dare has to
    // travel into the notification that carries it, and only a fetch that
    // reaches ahead can do that. If THIS fetch fails we fall back to the
    // empty state with a Retry.
    var week = const <Map<String, dynamic>>[];
    try {
      final rows = await supabase
          .from('prompts')
          .select()
          .gte('date', todayKey())
          .lte('date', dateKey(
            DateTime.now().add(const Duration(days: kScheduledDays - 1)),
          ))
          // postgrest-dart defaults order() to descending, so without
          // ascending: true week.first is the LATEST day in range rather
          // than today, and the check below always misses.
          .order('date', ascending: true);
      week = List<Map<String, dynamic>>.from(rows);
    } catch (e) {
      debugPrint('[today] prompt load failed: $e');
      week = const [];
    }
    // A week starting tomorrow means today has no dare, which is the empty
    // state and not the first row.
    prompt = week.isNotEmpty && week.first['date'] == todayKey()
        ? week.first
        : null;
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
        // One photo per OTHER player on today's prompt, me excluded. RLS
        // scopes the read to my own crew, so there is no group filter to
        // pass, and the gate on seeing them clearly stays app-side: today's
        // shapes are the same files the feed shows once posted.
        final crew = await supabase
            .from('spots')
            .select('player_id, photo_url')
            .eq('prompt_id', prompt['id'] as String);
        final pathByPlayer = <String, String>{
          for (final r in crew) r['player_id'] as String: r['photo_url'] as String,
        }..remove(uid);
        if (pathByPlayer.isNotEmpty) {
          final signed = await supabase.storage
              .from('spots')
              .createSignedUrlsResult(pathByPlayer.values.toList(), 3600);
          crewPhotoUrls = [
            for (final s in signed.whereType<SignedUrlSuccess>()) s.signedUrl,
          ];
        }
      } catch (e) {
        debugPrint('[today] group/spotted check failed: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _prompt = prompt;
      _groupId = groupId;
      _spotted = spotted;
      _crewPhotoUrls = crewPhotoUrls;
      _loading = false;
    });
    // Stage 2 of the notification ask, which only re-arms the ritual for a
    // player who already said yes. The banner that used to nag about it is
    // gone: Today is the dare, not a settings page. The switch lives in the
    // profile. Passing `spotted` is what keeps the 17h reminder quiet for a
    // player who answered before opening the app again.
    await syncReminders(prompts: week, spottedToday: spotted);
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

  // One shape per crew member already in on today's prompt, shown blurred.
  // Nothing at zero, same as the counter it replaces: the empty case has its
  // own screen on the crew page.
  Widget _crewTeaser() {
    return Row(
      children: [
        for (final url in _crewPhotoUrls) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(SpotRadius.image),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Image.network(
                url,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: SpotColors.surfaceDark),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ],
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
            if (_crewPhotoUrls.isNotEmpty) ...[
              const SizedBox(height: 20),
              _crewTeaser(),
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
              // The title line is the title's alone again. Rules and Profile
              // came off it and joined the language switcher under the
              // zigzag, the same row the crew page carries, so the two
              // screens a player lives on offer the same three entries in
              // the same place, screen_nav.dart.
              ScreenHeader(label: l10n.todayHeader, reverse: true),
              ScreenNav(onRules: _openRules, onProfile: _openProfile),
              const SizedBox(height: 20),
              body,
            ],
          ),
        ),
      ),
    );
  }
}
