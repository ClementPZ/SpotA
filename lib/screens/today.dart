import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../invite.dart';
import '../main.dart';
import '../notifications.dart';
import '../l10n/app_localizations.dart';
import '../prompt_text.dart';
import '../slay_seen.dart';
import '../theme.dart';
import '../widgets/slay_burst.dart';
import '../widgets/today_bar.dart';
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
  bool _crewWoken = false; // the wake up button was tapped today
  String? _groupId; // the player's group, required to upload the spot
  String? _groupName; // for the message beside the dare card
  // Signed URLs of OTHER crew members' photos for today's prompt, shown
  // blurred. This is the whole lever: seeing shapes you want to unlock
  // before you have posted is the point. Arbitration 4, V2.md: blurring
  // happens on the device, the real photo is downloaded before it is
  // hidden, same as the app-side gate on the feed itself.
  List<String> _crewPhotoUrls = [];
  // Players in my crew, me included, null when the count could not be read.
  // It sets how many circles the progress row draws.
  int? _crewSize;
  // My pseudo, for the first letter on the profile circle.
  String? _pseudo;
  // autoOpenFeed fires once and only once. _openFeed() calls _load() again
  // on the way back, so without this flag closing the crew page would just
  // reopen it.
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
    crewWokenToday().then((v) {
      if (mounted && v) setState(() => _crewWoken = true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _playNewSlays());
  }

  // Somebody slayed one of my spots since I last opened the app: the same
  // explosion, once, with who did it.
  Future<void> _playNewSlays() async {
    final names = await takeNewSlayers();
    if (!mounted || names.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    showSlayBurst(
      context,
      caption: names.length == 1
          ? l10n.slayedYourSpot(
              names.first.isEmpty ? l10n.commonAMate : names.first,
            )
          : l10n.slayedYourSpots(names.length),
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Map<String, dynamic>? prompt;
    String? groupId;
    String? groupName;
    var spotted = false;
    var crewPhotoUrls = <String>[];
    int? crewSize;
    String? pseudo;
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
            .select('group_id, display_name, groups(name)')
            .eq('id', uid)
            .maybeSingle();
        groupId = me?['group_id'] as String?;
        groupName = (me?['groups'] as Map?)?['name'] as String?;
        pseudo = me?['display_name'] as String?;
        // The size of the crew, me included. RLS scopes players to my own
        // group, so the group filter only names what the policy already does.
        // Its own try: a failed count must not take the spotted check or
        // the teaser down with it, the row then draws only who posted.
        if (groupId != null) {
          try {
            final members = await supabase
                .from('players')
                .select('id')
                .eq('group_id', groupId);
            crewSize = members.length;
          } catch (e) {
            debugPrint('[today] crew size failed: $e');
          }
        }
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
      _groupName = groupName;
      _spotted = spotted;
      _crewPhotoUrls = crewPhotoUrls;
      _crewSize = crewSize;
      _pseudo = pseudo;
      _loading = false;
    });
    // Stage 2 of the notification ask, which only re-arms the ritual for a
    // player who already said yes. The banner that used to nag about it is
    // gone: Today is the dare, not a settings page. The switch lives in the
    // profile. Passing `spotted` is what keeps the 19h reminder quiet for a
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

  // The crew as a row of circles, one per player. Before I post, each player
  // who already did shows as a blurred photo behind a padlock and the others
  // as empty rings: seeing shapes you want to unlock is the whole lever,
  // arbitration 4, V2.md, the photo is blurred on the device. After I post
  // the padlocks open in lime. Nothing at zero, the empty case has its own
  // screen on the crew page. Circles are capped by the crew size, falling
  // back to who posted when the count could not be read.
  Widget _crewProgress(TextTheme text, AppLocalizations l10n) {
    final spotted = _crewPhotoUrls.length + (_spotted ? 1 : 0);
    if (spotted == 0) return const SizedBox.shrink();
    final size = (_crewSize ?? 0) < spotted ? spotted : _crewSize!;
    final label = _spotted
        ? l10n.todayProgressDone(spotted, size)
        : l10n.todayProgressLocked(spotted, size);
    return Column(
      crossAxisAlignment: .start,
      children: [
        Text(label.toUpperCase(), style: text.labelSmall),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (_spotted)
              for (var i = 0; i < spotted; i++) _openLock()
            else
              for (final url in _crewPhotoUrls) _lockedPhoto(url),
            for (var i = spotted; i < size; i++) _emptySlot(),
          ],
        ),
      ],
    );
  }

  static const double _slot = 36;

  Widget _lockedPhoto(String url) {
    return Container(
      width: _slot,
      height: _slot,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: SpotColors.violetSoft.withValues(alpha: 0.6),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Scaled up so the blur never fades to transparent at the rim.
          Transform.scale(
            scale: 1.5,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: SpotColors.surfaceDark),
              ),
            ),
          ),
          ColoredBox(color: SpotColors.background.withValues(alpha: 0.28)),
          const Center(
            child: Icon(Icons.lock, size: 13, color: SpotColors.pureWhite),
          ),
        ],
      ),
    );
  }

  Widget _openLock() {
    return Container(
      width: _slot,
      height: _slot,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: SpotColors.bratLime.withValues(alpha: 0.14),
        border: Border.all(color: SpotColors.bratLime.withValues(alpha: 0.6)),
      ),
      child: const Icon(
        Icons.lock_open_rounded,
        size: 14,
        color: SpotColors.bratLime,
      ),
    );
  }

  Widget _emptySlot() {
    return Container(
      width: _slot,
      height: _slot,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: SpotColors.pureWhite.withValues(alpha: 0.16),
        ),
      ),
    );
  }

  // Once I have posted: the dare, small, behind a lime check.
  Widget _doneCard(String dare, TextTheme text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SpotColors.surfaceDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SpotColors.pureWhite.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: SpotColors.bratLime,
              shape: BoxShape.circle,
              border: Border.fromBorderSide(
                BorderSide(color: SpotColors.stickerBlack, width: 2),
              ),
            ),
            child: const Icon(
              Icons.check,
              size: 14,
              color: SpotColors.stickerBlack,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              dare.toUpperCase(),
              style: text.titleMedium?.copyWith(
                fontSize: 17,
                height: 1.1,
                color: SpotColors.white,
              ),
            ),
          ),
        ],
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
    } else if (_spotted) {
      // Played: the dare as a compact card, the crew's padlocks open, and
      // the way into their spots. The canvas draws the photo grid here too,
      // the crew page owns it, Clement's call 9 Oct.
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            _doneCard(dare, text),
            const SizedBox(height: 20),
            _crewProgress(text, l10n),
            const SizedBox(height: 14),
            Text(
              l10n.todayDone,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: SpotColors.pink,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.todayResets,
                  style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // First spotter only, as on the crew page: once somebody else
            // has posted the crew is awake and the card has nothing to ask.
            if (_crewPhotoUrls.isEmpty && _groupName != null && !_crewWoken) ...[
              SpotButton(
                label: l10n.feedPanelFirstCta,
                emphasis: SpotEmphasis.secondary,
                variant: SpotButtonVariant.outlined,
                onPressed: () {
                  setState(() => _crewWoken = true);
                  markCrewWoken();
                  shareDareCard(
                    l10n: l10n,
                    groupName: _groupName!,
                    promptText: promptText(_prompt),
                    // Required on iPad, ignored on iPhone.
                    origin: Rect.fromLTWH(
                      MediaQuery.sizeOf(context).width / 2,
                      MediaQuery.sizeOf(context).height / 2,
                      1,
                      1,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
            SpotButton(label: l10n.todaySeeCrewSpots, onPressed: _openFeed),
          ],
        ),
      );
    } else {
      // To play: the date, the dare on its mission card, the crew's
      // padlocks and the one CTA.
      final date = MaterialLocalizations.of(context)
          .formatMediumDate(DateTime.now());
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Text(
              l10n.todayDateLine(date).toUpperCase(),
              style: text.labelLarge?.copyWith(
                fontSize: 12,
                letterSpacing: 1.68,
                color: SpotColors.pink,
              ),
            ),
            const SizedBox(height: 10),
            MissionCard(text: dare, fontSize: 36),
            // The way in for a player with nobody around. Only the SOCIAL
            // rows carry one, and it stays quiet: it is read after the dare
            // has already failed them, never instead of it.
            if (hint != null) ...[
              const SizedBox(height: 12),
              Text(hint, style: text.bodySmall),
            ],
            const SizedBox(height: 22),
            _crewProgress(text, l10n),
            const SizedBox(height: 16),
            Text(
              l10n.todayLockedHint,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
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
              // The Mix 3 top bar, see today_bar.dart. Rules and profile are
              // round icons now, the language rides beside them.
              TodayBar(
                initial: _pseudo,
                onRules: _openRules,
                onProfile: _openProfile,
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
