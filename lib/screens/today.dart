import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../free_spot.dart';
import '../invite_flow.dart';
import '../main.dart';
import '../notification_ask.dart';
import '../notification_routes.dart';
import '../notifications.dart';
import '../config.dart';
import '../l10n/app_localizations.dart';
import '../prompt_text.dart';
import '../push.dart';
import '../signed_urls.dart';
import '../theme.dart';
import '../widgets/slay_burst.dart';
import '../widgets/today_bar.dart';
import 'capture.dart';
import 'feed.dart';
import 'profile.dart';
import 'rules.dart';
import 'spotted.dart';

// Today screen: the dare of the day, for a player who has not spotted it yet.
// The CTA sends them to capture, and posting replaces this screen with the
// crew page. A player who already spotted never sees it: the crew page is the
// home of the app. The gate is enforced app-side only, see RLS 0002.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, this.autoOpenFeed = false});

  // Set by the splash on a cold start. A player who already posted today
  // has nothing left to answer here, so the crew page REPLACES this screen
  // once the load says so. Nothing sits underneath it, there is no way back
  // to Today.
  final bool autoOpenFeed;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  bool _loading = true;
  Map<String, dynamic>? _prompt;
  bool _spotted = false;
  // True once the player row has been read. A failed read is a network
  // problem, not a player with no account, so the CTA offers a retry.
  bool _playerReady = false;
  // One entry per OTHER crew member who posted today's dare, shown blurred
  // behind a padlock. This is the whole lever: seeing shapes you want to
  // unlock before you have posted is the point (arbitration 4, V2.md). Since
  // 16 Nov 2026 the base holds the gate, the real photo is out of reach until
  // I post, so the entry is the signed URL of the spot's TEASER, a few pixels
  // of colour (photo.dart), or null for a spot that has none: a plain padlock.
  List<String?> _crewTeasers = [];
  // Players in my crew, me included, null when the count could not be read.
  // It sets how many circles the progress row draws.
  int? _crewSize;
  // My pseudo, for the first letter on the profile circle.
  String? _pseudo;
  // Free spots taken in the current window, null when the count could not be
  // read. The button offers nothing until it is known.
  int? _freeSpotsUsed;
  // autoOpenFeed fires once and only once.
  bool _autoOpened = false;
  // The slay explosion plays once per visit, not once per reload.
  bool _slaysPlayed = false;
  // The day the dare on screen was read for.
  String _day = todayKey();

  @override
  void initState() {
    super.initState();
    appResumed.addListener(_onResumed);
    _load();
  }

  @override
  void dispose() {
    appResumed.removeListener(_onResumed);
    super.dispose();
  }

  // Back from the background on another day: yesterday's dare was still on
  // screen, and a post went to it.
  void _onResumed() {
    if (mounted && !_loading && todayKey() != _day) _load();
  }

  Future<void> _load() async {
    _day = todayKey();
    // The base needs my zone to know which day is mine, see reportZone.
    unawaited(reportZone());
    setState(() => _loading = true);
    Map<String, dynamic>? prompt;
    var playerReady = false;
    var spotted = false;
    var crewTeasers = <String?>[];
    int? crewSize;
    String? pseudo;
    int? freeSpotsUsed;
    // The player's row and the crew size need nothing from the prompt, so
    // they leave WITH it instead of after it: three round trips in a row
    // instead of six. Each catches its own failure, so none errors into the
    // void while another one is being awaited.
    final uid = supabase.auth.currentUser?.id;
    final meFuture = uid == null ? null : _fetchMe(uid);
    final crewSizeFuture = uid == null ? null : _fetchCrewSize();
    final freeSpotsFuture = uid == null ? null : tryFetchFreeSpotsUsed(uid);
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
    if (prompt != null && uid != null) {
      try {
        final me = await meFuture!;
        playerReady = me != null;
        pseudo = me?['display_name'] as String?;
        // A failed count must not take the spotted check or the teaser down
        // with it, the row then draws only who posted.
        crewSize = await crewSizeFuture!;
        freeSpotsUsed = await freeSpotsFuture;
        final promptId = prompt['id'] as String;
        // Both need the prompt and nothing from each other.
        final results = await Future.wait<List<Map<String, dynamic>>>([
          // limit(1), not maybeSingle: a player holding two rows for one
          // dare (a merged old account) made maybeSingle throw, which read
          // as "not spotted" and sent a player who had posted back to the
          // dare.
          supabase
              .from('spots')
              .select('id')
              .eq('player_id', uid)
              .eq('prompt_id', promptId)
              .limit(1),
          // Who else posted today's dare, and where their teaser is.
          _fetchProgress(promptId),
        ]);
        spotted = results[0].isNotEmpty;
        final teaserByPlayer = <String, String?>{
          for (final r in results[1])
            r['player_id'] as String: r['teaser'] as String?,
        }..remove(uid);
        final paths = [
          for (final t in teaserByPlayer.values) ?t,
        ];
        // A teaser that cannot be signed (a spot posted before teasers, a
        // failed call) leaves a plain padlock, never one player less.
        var signed = const <String, String>{};
        if (paths.isNotEmpty) {
          try {
            signed = await signedUrls(paths, rememberMisses: true);
          } catch (e) {
            debugPrint('[today] teasers failed: $e');
          }
        }
        crewTeasers = [
          for (final t in teaserByPlayer.values) t == null ? null : signed[t],
        ];
      } catch (e) {
        debugPrint('[today] group/spotted check failed: $e');
      }
    }
    if (!mounted) return;
    // A player who already spotted never sees Today: the crew page replaces
    // it at once, before anything is drawn and before the slower steps below
    // (the reminders, a held invite), which the crew page picks up itself.
    // Drawing Today first and leaving after those awaits was the bounce.
    if (widget.autoOpenFeed && !_autoOpened && spotted && prompt != null) {
      _autoOpened = true;
      _prompt = prompt;
      unawaited(syncReminders(prompts: week, spottedToday: true));
      _openFeed(instant: true);
      return;
    }
    setState(() {
      _prompt = prompt;
      _playerReady = playerReady;
      _spotted = spotted;
      _crewTeasers = crewTeasers;
      _crewSize = crewSize;
      _pseudo = pseudo;
      _freeSpotsUsed = freeSpotsUsed;
      _loading = false;
    });
    // Today stays, a notification tapped while the app was closed opens now.
    markHomeReady();
    // Stage 2 of the notification ask, which only re-arms the ritual for a
    // player who already said yes. The banner that used to nag about it is
    // gone: Today is the dare, not a settings page. The switch lives in the
    // profile. Passing `spotted` is what keeps the 19h reminder quiet for a
    // player who answered before opening the app again.
    await syncReminders(prompts: week, spottedToday: spotted);
    // A friend invite the player is holding, from a link opened before they
    // had an account or while the app was closed.
    if (mounted && playerReady) {
      final added = await offerPendingInvite(Navigator.of(context));
      if (added && mounted) await _load();
    }
    if (!mounted) return;
    if (!_slaysPlayed) {
      _slaysPlayed = true;
      await playNewSlays(context);
    }
    if (mounted) await offerNotificationsWeekly(context);
  }

  // The other crew members who posted this dare, one row each, `teaser` the
  // path of their teaser. The base answers it with the gate shut
  // (crew_progress). A base that does not have the gate yet has no such
  // function: there the spots themselves are still readable before posting,
  // and the photo stands in for the teaser, as it did until build 29.
  Future<List<Map<String, dynamic>>> _fetchProgress(String promptId) async {
    try {
      final rows = await supabase.rpc(
        'crew_progress',
        params: {'p_prompt_id': promptId},
      );
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (e) {
      debugPrint('[today] crew_progress failed, reading spots: $e');
      final rows = await supabase
          .from('spots')
          .select('player_id, photo_url')
          .eq('prompt_id', promptId);
      return [
        for (final r in rows)
          {'player_id': r['player_id'], 'teaser': r['photo_url']},
      ];
    }
  }

  // My own row, null when I have none yet. A failure is rethrown where it is
  // awaited, not here, so it lands in the same catch as before.
  Future<Map<String, dynamic>?> _fetchMe(String uid) {
    // A plain Future first: a query builder runs again on every listener.
    Future<Map<String, dynamic>?> query() async => await supabase
        .from('players')
        .select('display_name')
        .eq('id', uid)
        .maybeSingle();
    // ignore() marks the error as handled until it is awaited.
    return query()..ignore();
  }

  // The size of the crew, me included. RLS scopes players to me and my
  // friends, so a count over the table is the crew. Null on failure.
  Future<int?> _fetchCrewSize() async {
    try {
      return await supabase.from('players').count();
    } catch (e) {
      debugPrint('[today] crew size failed: $e');
      return null;
    }
  }

  // Replaces Today rather than stacking on it: the crew page is the home of
  // the app, so it has no Today to go back to. The slay explosion for a spot
  // slayed since the last visit plays there, see the crew page's initState.
  //
  // `instant` is the cold start: no slide, the spinner under the opening gives
  // way to the crew page in one frame, so nothing reads as a screen bouncing.
  //
  // `celebrate` is the spot just posted: the crew page goes in instantly and
  // the spotted moment is pushed over it in the same frame, so the crew loads
  // during the celebration rather than after it. Both are instant, the
  // camera's own pop is still sliding away underneath and a second slide on
  // top of it was half the stutter.
  void _openFeed({bool celebrate = false, bool instant = false}) {
    final prompt = _prompt;
    if (prompt == null) return;
    final navigator = Navigator.of(context);
    PageRoute<void> now(Widget page) => PageRouteBuilder(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => page,
        );
    if (celebrate) {
      // The celebration comes in at once, the crew page is already loading
      // under it, and goes out on a fade: the cut to the crew page was the
      // jolt Clement saw on 19 Oct. The crew page waits for the fade to end
      // before it replays anything, see feed.dart.
      final spotted = PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: kSpottedFade,
        pageBuilder: (_, _, _) => const SpottedScreen(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      );
      navigator.pushReplacement(
        now(CommunityFeedScreen(prompt: prompt, celebration: spotted.popped)),
      );
      navigator.push(spotted);
      return;
    }
    final feed = CommunityFeedScreen(prompt: prompt);
    navigator.pushReplacement(
      instant ? now(feed) : MaterialPageRoute(builder: (_) => feed),
    );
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
    if (prompt == null) return;
    if (!_playerReady) {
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
        builder: (_) => CaptureScreen(prompt: prompt),
      ),
    );
    // The payoff: posting is what unlocks the crew, so open it rather than
    // asking for one more tap.
    if (posted == true && mounted) {
      _openFeed(celebrate: true);
      return;
    }
    await _load();
  }

  // A capture outside today's dare. Nothing to open afterwards, it does not
  // unlock the crew, so Today just reloads the allowance.
  Future<void> _freeSpot() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CaptureScreen()),
    );
    if (mounted) await _load();
  }

  // The crew as a row of circles, one per player. Before I post, each player
  // who already did shows as a blurred photo behind a padlock and the others
  // as empty rings: seeing shapes you want to unlock is the whole lever,
  // arbitration 4, V2.md, the photo is blurred on the device. After I post
  // the padlocks open in lime. Nothing at zero, the empty case has its own
  // screen on the crew page. Circles are capped by the crew size, falling
  // back to who posted when the count could not be read.
  Widget _crewProgress(TextTheme text, AppLocalizations l10n) {
    final spotted = _crewTeasers.length + (_spotted ? 1 : 0);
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
              for (final url in _crewTeasers) _lockedPhoto(url),
            for (var i = spotted; i < size; i++) _emptySlot(),
          ],
        ),
      ],
    );
  }

  static const double _slot = 36;

  Widget _lockedPhoto(String? url) {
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
          if (url == null)
            const ColoredBox(color: SpotColors.surfaceDark)
          else
          Transform.scale(
            scale: 1.5,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                // A blurred 36 point circle: decoding the full photo for it
                // cost a 1440 pixel decode per crew member on every load.
                cacheWidth:
                    (_slot * 1.5 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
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

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    // The dare in the language in force, English when the row has no
    // translation yet. Empty means there is nothing to show, same as null.
    final dare = promptText(_prompt);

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
      // To play: the date, the dare on its mission card, the crew's
      // padlocks and the one CTA.
      final date = MaterialLocalizations.of(context)
          .formatMediumDate(DateTime.now());
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            // 16 above and below, Clement's call 19 Oct 2026.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l10n.todayDateLine(date).toUpperCase(),
                style: text.labelLarge?.copyWith(
                  fontSize: 12,
                  letterSpacing: 1.68,
                  color: SpotColors.pink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            MissionCard(text: dare, fontSize: 36),
            const SizedBox(height: 22),
            _crewProgress(text, l10n),
            const Spacer(),
            // No line over the button any more, Clement's call 19 Oct 2026:
            // "Post your spot to see your team's" is gone, and so is the solo
            // fallback of the SOCIAL dares (promptHint, prompt_text.dart,
            // kept). No dare asks for another person for now, DARES.md.
            // A player who already answered lands here only through the
            // onboarding (a new phone, an account just linked). Capture would
            // shoot, upload both photos and only then hit the one spot per
            // dare rule, so the button opens the crew instead.
            if (_spotted)
              SpotButton(label: l10n.todaySeeCrew, onPressed: _openFeed)
            else
              SpotButton(label: l10n.todayGoSpotIt, onPressed: _spotIt),
            // A notification tapped before posting: the gate held it back,
            // and this says what posting will show, Clement's call 21 Oct
            // 2026. White, at the bottom of the page, under the button.
            if (!_spotted)
              ValueListenableBuilder<HeldNotification?>(
                valueListenable: heldNotification,
                builder: (context, held, _) => held == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            held.line(l10n),
                            textAlign: TextAlign.center,
                            style: text.bodyMedium?.copyWith(
                              color: SpotColors.pureWhite,
                            ),
                          ),
                        ),
                      ),
              ),
            // For a player who is not in the right place for the dare but
            // wants to post anyway. Same allowance and same recharge as on
            // the crew page, free_spot.dart. It does not answer the dare, so
            // it does not unlock the crew. Hidden behind kFreeSpotOnToday.
            if (kFreeSpotOnToday) const SizedBox(height: 8),
            if (kFreeSpotOnToday)
              SpotButton(
                label: _freeSpotsUsed == null
                    ? l10n.commonRetry
                    : freeSpotLabel(l10n, _freeSpotsUsed!),
                emphasis: SpotEmphasis.tertiary,
                variant: SpotButtonVariant.text,
                onPressed: _freeSpotsUsed == null
                    ? _load
                    : (_freeSpotsUsed! >= kFreeSpotsPerDay ? null : _freeSpot),
              ),
          ],
        ),
      );
    }

    // Cold start: nothing of Today is drawn while the load decides whether it
    // stays. A player who already spotted goes straight to the crew page, and
    // would otherwise see this screen flash by.
    if (widget.autoOpenFeed && _loading && !_autoOpened && !_slaysPlayed) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: SpotColors.electricViolet),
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
