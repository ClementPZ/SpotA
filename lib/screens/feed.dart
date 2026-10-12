import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../invite.dart';
import '../invite_flow.dart';
import '../pending_invite.dart';
import '../main.dart';
import '../notifications.dart';
import '../prompt_text.dart';
import '../rankings.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/spot_tile.dart';
import '../widgets/today_bar.dart';
import 'capture.dart';
import 'favorites.dart';
import 'member.dart';
import 'profile.dart';
import 'rules.dart';

// Crew page: the group's spots as an endless list cut into days, where a
// section is one day plus that day's prompt, paged in batches as you scroll.
// Photos come through signed URLs since the bucket is private. Tapping a
// tile opens the member page (swap spot/selfy, favourite, validate, delete
// your own). From here you also reach the Favourites album and off-prompt
// Free spotting.
// You only land here once you have posted your own spot, gated app-side.
class CommunityFeedScreen extends StatefulWidget {
  const CommunityFeedScreen({super.key, this.prompt});

  // Today's row from the prompts table (id, text), which the gate keys on.
  // Null when arriving from a free spot or the demo shortcut.
  final Map<String, dynamic>? prompt;

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  static const _pageSize = 40;

  final _scroll = ScrollController();
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  // The player's own invite code, the one their invite link carries. Read off
  // their own row, so it is never anybody else's.
  String? _inviteCode;
  String? _uid;
  String? _displayName;
  // Players in my crew, me included, null when the count could not be read.
  int? _crewSize;
  // Free spots already taken today, against kFreeSpotsPerDay.
  int _freeSpotsUsed = 0;
  // False until the count was actually read, and again after a failed load.
  // An unread count is not zero: it offered a free spot past the daily cap.
  bool _freeSpotsKnown = false;
  // Drives the first-spotter panel's second CTA. Starts true so the offer
  // never flashes at a player who already granted the reminder.
  bool _remindersOn = true;
  bool _crewWoken = false; // the wake up button was tapped today
  bool _panelClosed = false; // the first spot card was closed today
  List<MemberSpot> _spots = const [];
  Set<String> _favorites = {};
  // Distinctions computed across the whole community rather than the
  // current page, see rankings.dart.
  Set<String> _firstSpotIds = {};
  Set<String> _topSpotIds = {};
  // One key per tile, to bring the last spot seen back into view on return.
  final Map<String, GlobalKey> _tileKeys = {};
  // The spot the pager was on when the player left it.
  String? _lastViewedId;
  // Shown once the list has been scrolled two screens down.
  bool _showTop = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _refresh();
    crewWokenToday().then((v) {
      if (mounted && v) setState(() => _crewWoken = true);
    });
    firstPanelClosedToday().then((v) {
      if (mounted && v) setState(() => _panelClosed = true);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final far = _scroll.hasClients &&
        _scroll.offset > 2 * _scroll.position.viewportDimension;
    if (far != _showTop) setState(() => _showTop = far);
    if (_loading || _loadingMore || !_hasMore) return;
    if (_scroll.position.extentAfter < 400) _loadMore();
  }

  Future<void> _refresh() async {
    // The spinner replaces the list, which throws the scroll position away.
    // Only the first load shows it, a reload keeps the list where it is.
    if (_spots.isEmpty) setState(() => _loading = true);
    var spots = const <MemberSpot>[];
    try {
      final uid = supabase.auth.currentUser!.id;
      _uid = uid;
      final player = await supabase
          .from('players')
          .select('display_name, invite_code')
          .eq('id', uid)
          .single();
      _inviteCode = player['invite_code'] as String?;
      _displayName = player['display_name'] as String?;
      _favorites = {};
      // The three leave together instead of one after the other, two fewer
      // round trips on every feed open. The ranking queries need nothing from
      // the player row, RLS scopes them to the group on its own. Future.wait
      // rather than three bare awaits: it attaches a handler to each, so a
      // failure on the first does not leave the other two erroring into the
      // void.
      final results = await Future.wait<Object>([
        fetchFirstSpotIds(),
        fetchTopSpotIds(),
        _fetchPage(0),
        _fetchFreeSpotsUsed(),
        _fetchCrewSize(),
      ]);
      _firstSpotIds = results[0] as Set<String>;
      _topSpotIds = results[1] as Set<String>;
      spots = results[2] as List<MemberSpot>;
      _freeSpotsUsed = results[3] as int;
      _freeSpotsKnown = true;
      final size = results[4] as int;
      _crewSize = size < 0 ? null : size;
      _hasMore = spots.length == _pageSize;
    } catch (e) {
      // Network error: show an empty list, pull to refresh to retry.
      debugPrint('[feed] load failed: $e');
      _freeSpotsKnown = false;
    }
    if (!mounted) return;
    setState(() {
      _spots = spots;
      _loading = false;
    });
    // The real OS state, not what we once asked for, so a player who turned
    // notifications off later is offered them again.
    final on = await notificationsEnabled();
    if (!mounted) return;
    setState(() => _remindersOn = on);
  }

  // Local date, formatted like the prompts.date column.
  // I posted today and nobody else did. Read off the loaded page, which is
  // safe: it holds the newest 40 spots, so today's are always on it.
  bool get _firstToday {
    final today = todayKey();
    var mine = false;
    for (final s in _spots) {
      if (s.promptDate != today) continue;
      if (s.playerId != _uid) return false;
      mine = true;
    }
    return mine;
  }

  // iOS spends its one permission dialog at sign-up, so a player who
  // refused there can only be recovered through the settings page.
  Future<void> _enableReminders() async {
    final granted = await requestAndScheduleReminder();
    if (!granted) await openNotificationSettings();
    final on = await notificationsEnabled();
    if (!mounted) return;
    setState(() => _remindersOn = on);
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final page = await _fetchPage(_spots.length);
      _spots = [..._spots, ...page];
      _hasMore = page.length == _pageSize;
    } catch (e) {
      debugPrint('[feed] load more failed: $e');
    }
    if (!mounted) return;
    setState(() => _loadingMore = false);
  }

  // The size of the crew, me included. RLS scopes players to me and my
  // friends, so a bare select is the crew. -1 on failure rather than a throw:
  // a missing count must not empty the whole page.
  Future<int> _fetchCrewSize() async {
    try {
      final members = await supabase.from('players').select('id');
      return members.length;
    } catch (e) {
      debugPrint('[feed] crew size failed: $e');
      return -1;
    }
  }

  // "4 of 12": who answered today's dare, out of the crew. Read off the
  // loaded page, which holds the newest 40 spots, so today's are on it. A
  // free spot does not count, it answers no dare.
  String? get _crewCount {
    final total = _crewSize;
    if (total == null) return null;
    final today = todayKey();
    final spotted = {
      for (final s in _spots)
        if (s.promptDate == today && !s.isFree) s.playerId,
    }.length;
    return _l10n.feedCrewCount(spotted, total);
  }

  // How many free spots I have taken today. A free spot is one with no
  // prompt, and the day runs from local midnight, the same boundary Today
  // keys its prompt on. Asked as its own query rather than deduced from the
  // loaded page: the page holds the whole crew's spots and a busy day could
  // push mine past its end, which would hand out extra ones.
  Future<int> _fetchFreeSpotsUsed() async {
    final now = DateTime.now();
    final since = DateTime(now.year, now.month, now.day).toUtc();
    final rows = await supabase
        .from('spots')
        .select('id')
        .eq('player_id', _uid!)
        .isFilter('prompt_id', null)
        .gte('created_at', since.toIso8601String());
    return rows.length;
  }

  // The allowance while it lasts, then how long until it comes back. A real
  // countdown rather than a flat "24 hours": the cap resets at local
  // midnight, so "24 hours" would be wrong for everyone who did not spend
  // their last one at midnight exactly.
  // Read through a getter rather than captured up front: several builders
  // below run after an await, and State.context stays valid while mounted.
  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  String get _freeSpotLabel {
    if (_freeSpotsUsed < kFreeSpotsPerDay) {
      return _l10n.feedFreeSpot(_freeSpotsUsed, kFreeSpotsPerDay);
    }
    final now = DateTime.now();
    final left = DateTime(now.year, now.month, now.day + 1).difference(now);
    // Two messages rather than one with a unit glued on: 'h' and 'min' are
    // not the same abbreviations in every language.
    return left.inHours >= 1
        ? _l10n.feedFreeSpotHours(left.inHours)
        : _l10n.feedFreeSpotMinutes(left.inMinutes);
  }

  // One page of the group's spots, all days mixed and newest first, with
  // signed URLs, favourites and reactions attached.
  Future<List<MemberSpot>> _fetchPage(int offset) async {
    // players! with the FK spelled out: favourites, reactions and comments
    // all add more spots<->players join paths, and without it PostgREST
    // rejects the embed (PGRST201) and the feed comes back empty. Same
    // reason comments carries its own FK-qualified players embed, for the
    // author's name on everyone else's bubble.
    final rows = await supabase
        .from('spots')
        .select('id, player_id, photo_url, selfie_url, location, created_at, '
            // The three language columns, not text alone: the feed labels each
            // day with its dare, and it has to be the dare the reader is
            // playing in (prompt_text.dart).
            'prompts(date, text, text_fr, text_es), '
            'players!spots_player_id_fkey(display_name), '
            'reactions(voter_id, emoji, swept), '
            'comments(id, author_id, text, created_at, '
            'players!comments_author_id_fkey(display_name))')
        .order('created_at', ascending: false)
        .range(offset, offset + _pageSize - 1);

    // One signed URL per file, the bucket being private. Paths that cannot
    // be resolved (SignedUrlFailure) are simply missing from the map.
    final paths = <String>[];
    for (final r in rows) {
      paths.add(r['photo_url'] as String);
      final selfie = r['selfie_url'] as String?;
      if (selfie != null) paths.add(selfie);
    }
    final signedByPath = <String, String>{};
    if (paths.isNotEmpty) {
      final signed = await supabase.storage
          .from('spots')
          .createSignedUrlsResult(paths, 3600);
      for (final s in signed.whereType<SignedUrlSuccess>()) {
        signedByPath[s.path] = s.signedUrl;
      }
    }

    // Which spots on this page I have favourited.
    final ids = [for (final r in rows) r['id'] as String];
    if (ids.isNotEmpty) {
      final favs = await supabase
          .from('favorites')
          .select('spot_id')
          .eq('player_id', _uid!)
          .inFilter('spot_id', ids);
      _favorites = {
        ..._favorites,
        for (final f in favs) f['spot_id'] as String,
      };
    }

    return [
      for (final r in rows)
        if (signedByPath[r['photo_url'] as String] != null)
          _toSpot(r, signedByPath),
    ];
  }

  MemberSpot _toSpot(Map<String, dynamic> r, Map<String, String> signed) {
    final prompt = (r['prompts'] as Map?)?.cast<String, dynamic>();
    final created = r['created_at'] as String? ?? '';
    final reactionCounts = <String, int>{};
    final myReactions = <String>{};
    var slayCount = 0;
    final mySwept = <String>{};
    for (final row in (r['reactions'] as List? ?? const [])) {
      final map = row as Map;
      final emoji = map['emoji'] as String;
      // A player who made the hidden sweep counts twice, see _sweepReact.
      final swept = map['swept'] == true;
      reactionCounts[emoji] = (reactionCounts[emoji] ?? 0) + (swept ? 2 : 1);
      final mine = map['voter_id'] as String == _uid;
      if (mine) {
        myReactions.add(emoji);
        if (swept) mySwept.add(emoji);
      }
      if (swept && emoji == kReactionEmoji.first) slayCount++;
    }
    final comments = MemberComment.listFrom(
      r['comments'] as List?,
      fallbackName: _l10n.commonAMate,
    );
    final id = r['id'] as String;
    return MemberSpot(
      slayCount: slayCount,
      mySwept: mySwept,
      id: id,
      playerId: r['player_id'] as String,
      displayName:
          (r['players'] as Map?)?['display_name'] as String? ??
              _l10n.commonAMate,
      spotUrl: signed[r['photo_url'] as String]!,
      spotPath: r['photo_url'] as String,
      selfieUrl:
          r['selfie_url'] == null ? null : signed[r['selfie_url'] as String],
      selfiePath: r['selfie_url'] as String?,
      location: r['location'] as String?,
      // Free spot: no prompt, so it files under the day it was created.
      promptDate: (prompt?['date'] as String?) ??
          (created.length >= 10 ? created.substring(0, 10) : ''),
      // Free spot: no prompt row at all, so there is nothing to translate.
      promptText: prompt == null ? _l10n.commonFreestyle : promptText(prompt),
      isFree: prompt == null,
      isFirstSpot: _firstSpotIds.contains(id),
      isTopSpot: _topSpotIds.contains(id),
      reactionCounts: reactionCounts,
      myReactions: myReactions,
      comments: comments,
    );
  }

  // Tapping a tile opens the member page on that spot, and the whole loaded
  // list travels with it so a swipe moves to the next one. Matched on id
  // rather than identity: the tile holds a reference off _spots today, and
  // this keeps working the day one is rebuilt. Reload on the way back if a
  // favourite, a validation or a deletion changed anything.
  Future<void> _openMember(MemberSpot spot) async {
    final index = _spots.indexWhere((s) => s.id == spot.id);
    if (index < 0) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MemberSpotScreen(
          spots: _spots,
          initialIndex: index,
          uid: _uid,
          favorites: _favorites,
          onViewed: (id) => _lastViewedId = id,
        ),
      ),
    );
    if (changed == true) await _refresh();
    _scrollToLastViewed();
  }

  // Back from the spot page, the list sits on the spot the player left on,
  // not the one they tapped. A tile the list has built is brought into view
  // directly. Otherwise the list walks toward it, one screen at a time from
  // the nearest built tile, until it is built, a few frames at most.
  Future<void> _scrollToLastViewed() async {
    final id = _lastViewedId;
    if (id == null || !_scroll.hasClients) return;
    final target = _spots.indexWhere((s) => s.id == id);
    if (target < 0) return;
    for (var step = 0; step < 40; step++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients) return;
      final ctx = _tileKeys[id]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, alignment: 0.2);
        return;
      }
      // Nearest built tile, to know which way the target lies.
      var nearest = -1;
      for (var i = 0; i < _spots.length; i++) {
        if (_tileKeys[_spots[i].id]?.currentContext == null) continue;
        if (nearest < 0 || (i - target).abs() < (nearest - target).abs()) {
          nearest = i;
        }
      }
      final screen = _scroll.position.viewportDimension;
      final next = _scroll.offset + (target > nearest ? screen : -screen);
      _scroll.jumpTo(
          next.clamp(0.0, _scroll.position.maxScrollExtent).toDouble());
    }
  }

  // The profile. Reload on the way back: the pseudo it edits is the name
  // printed on every tile of this page.
  // The rules, reachable from the nav row on both screens now. isOnboarding
  // false, so this one pops back here instead of replacing itself with Today.
  Future<void> _openRules() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RulesScreen(isOnboarding: false),
      ),
    );
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    await _refresh();
  }

  // Favourites album. Reload on return, favourites are editable in there.
  Future<void> _openFavorites() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FavoritesScreen()),
    );
    await _refresh();
  }

  // Free capture, outside today's prompt.
  Future<void> _freeSpot() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CaptureScreen()),
    );
    await _refresh();
  }

  // A friend's invite by hand, behind a long press on the header: the way in
  // when a link did not open the app, or was read out loud. It takes the code
  // or the whole link, stores it, and offers it through the same sheet a link
  // does, so a typed code and an opened one cannot behave differently.
  Future<void> _askFriendCode() async {
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SpotColors.surfaceDark,
        title: Text(_l10n.inviteEnterCta,
            style: Theme.of(ctx).textTheme.bodyMedium),
        content: TextField(
          controller: controller,
          autofocus: true,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          style: Theme.of(ctx).textTheme.bodyMedium,
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
          decoration: spotInputDecoration(ctx, hint: _l10n.inviteEnterHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(_l10n.authConfirm),
          ),
        ],
      ),
    );
    controller.dispose();
    final code = inviteCodeFrom(raw ?? '');
    if (!mounted) return;
    if (code == null) {
      if ((raw ?? '').trim().isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_l10n.inviteInvalid)));
      }
      return;
    }
    await savePendingInvite(code);
    if (!mounted) return;
    if (await offerPendingInvite(Navigator.of(context))) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = _l10n;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              // The Mix 3 top bar: logo, the crew's name over today's count,
              // then rules and profile. The long press on the logo and the
              // title is the crew switcher's only entry point: there is
              // nothing to advertise, and a tester who has not been told is
              // meant to go their whole test without meeting it.
              // The language pill is not here, it does not fit beside a
              // title. It stays on Today, one screen back.
              TodayBar(
                initial: _displayName,
                onRules: _openRules,
                onProfile: _openProfile,
                title: l10n.feedHeader.replaceAll('*', ''),
                subtitle: _crewCount,
                showLanguage: false,
                onTitleLongPress: _askFriendCode,
              ),
              const SizedBox(height: 18),
              // Favourites album. Private bookmarks, so lime for self. Off
              // its own line rather than a fourth nav entry: the row above
              // is navigation between screens, this one opens an album.
              if (kFavoritesEnabled)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _openFavorites,
                    icon: const Icon(
                      Icons.favorite,
                      size: 16,
                      color: SpotColors.bratLime,
                    ),
                    label: Text(
                      l10n.feedFavorites,
                      style: text.bodySmall
                          ?.copyWith(color: SpotColors.bratLime),
                    ),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: SpotColors.bratLime,
                        ),
                      )
                    : RefreshIndicator(
                        color: SpotColors.bratLime,
                        onRefresh: _refresh,
                        child: _spots.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 80),
                                  Text(
                                    l10n.feedEmpty,
                                    style: text.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              )
                            : ListView(
                                controller: _scroll,
                                // Room inside the list for the stickers
                                // that hang off the cards, top, left and
                                // right. The list still clips, or a card
                                // would scroll under the buttons below.
                                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                                children: [
                                  ..._sections(text),
                                  if (_loadingMore)
                                    const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: Center(
                                        child: SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: SpotColors.bratLime,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      )),
                    // Small, round, white, centred: back to the top once the
                    // list has been scrolled two screens down.
                    if (_showTop)
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Material(
                            color: Colors.white,
                            shape: const CircleBorder(),
                            elevation: 4,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _scroll.animateTo(
                                0,
                                duration: const Duration(milliseconds: 400),
                                curve: Curves.easeOut,
                              ),
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(Icons.arrow_upward,
                                    size: 20, color: Colors.black),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // The one button of the page: the invite, secondary. The crew
              // is the friends a player invited, so this is always here, not
              // only on the first spotter's card.
              if (_inviteCode != null)
                SpotButton(
                  label: l10n.feedInviteFriend,
                  emphasis: SpotEmphasis.secondary,
                  variant: SpotButtonVariant.outlined,
                  onPressed: () => shareInvite(
                    l10n: l10n,
                    groupName: l10n.crewWord,
                    inviteCode: _inviteCode!,
                  ),
                ),
              const SizedBox(height: 4),
              // Two plain links under it: back to today's dare on the left,
              // the free spot on the right (capped at kFreeSpotsPerDay, see
              // config). Until the count has been read the right link offers
              // nothing: a failed load turns it into a retry, never a free
              // spot.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.feedBackToToday),
                  ),
                  TextButton(
                    onPressed: !_freeSpotsKnown
                        ? (_loading ? null : _refresh)
                        : (_freeSpotsUsed >= kFreeSpotsPerDay
                            ? null
                            : _freeSpot),
                    child: Text(
                      _freeSpotsKnown
                          ? _freeSpotLabel
                          : (_loading ? '...' : l10n.commonRetry),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // The first spotter's card, and only theirs: the call site gates on
  // _firstToday. The app has no notification for "somebody posted" (SPEC
  // section 11), so the only thing that fills an empty crew page is the one
  // player already on it telling the others. It sits where the eye lands
  // after today's grid, which on that day holds a single tile.
  //
  // The four not-first strings it used to carry (feedPanelTitle,
  // feedPanelBody, feedPanelCta, and shareNudge in invite.dart) are still in
  // the ARB files, unused. Putting the everyday card back is those three keys
  // and a ternary, DESIGN.md.
  Widget _crewPanel(TextTheme text) {
    final l10n = _l10n;
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: BoxDecoration(
        color: SpotColors.surfaceDark,
        borderRadius: BorderRadius.circular(SpotRadius.button),
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 32),
            child: Text(l10n.feedPanelFirstTitle, style: text.titleMedium),
          ),
          const SizedBox(height: 10),
          Text(l10n.feedPanelFirstBody, style: text.bodySmall),
          const SizedBox(height: 18),
          // The dare card, since 10 Oct: a picture of today's dare and the
          // nudge line through the share sheet. Not the invite, the crew is
          // already here, it only needs waking.
          // Secondary and outlined: the page keeps its one primary at the
          // bottom, the lime version was tried on 21 Aug and read worse, and
          // filled violet still made the card the loudest thing on screen.
          if (!_crewWoken)
            SpotButton(
              label: l10n.feedPanelFirstCta,
              emphasis: SpotEmphasis.secondary,
              variant: SpotButtonVariant.outlined,
              onPressed: () {
                setState(() => _crewWoken = true);
                markCrewWoken();
                shareDareCard(
                  l10n: l10n,
                  groupName: l10n.crewWord,
                  promptText:
                      widget.prompt == null ? null : promptText(widget.prompt!),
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
          if (_inviteCode != null) ...[
            const SizedBox(height: 12),
            // The crew is the friends a player added, so an empty one is
            // fixed by inviting, not by waking anybody.
            SpotButton(
              label: l10n.commonShareInvite,
              emphasis: SpotEmphasis.secondary,
              variant: SpotButtonVariant.outlined,
              onPressed: () => shareInvite(
                l10n: l10n,
                groupName: l10n.crewWord,
                inviteCode: _inviteCode!,
              ),
            ),
          ],
          if (!_remindersOn) ...[
            const SizedBox(height: 12),
            // Deliberately not "tell me when they post": the only
            // notification this app has is the daily reminder, and copy that
            // promises more than the build does is a lie to a tester.
            SpotButton(
              label: l10n.feedEnableNudge,
              emphasis: SpotEmphasis.secondary,
              onPressed: _enableReminders,
            ),
          ],
        ],
      ),
    );
    // The cross sits in the corner over the card, 48 points to tap, the
    // title is kept clear of it by the card's own padding on the right.
    return Stack(
      children: [
        card,
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            icon: const Icon(Icons.close, size: 20),
            color: SpotColors.textMuted,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () {
              setState(() => _panelClosed = true);
              markFirstPanelClosed();
            },
          ),
        ),
      ],
    );
  }

  // One section per day: "Today" or the date, that day's prompt, then its
  // spots as a grid two cards wide, prompt spots and free spots mixed together.
  List<Widget> _sections(TextTheme text) {
    final order = <String>[];
    final byDate = <String, List<MemberSpot>>{};
    for (final s in _spots) {
      if (!byDate.containsKey(s.promptDate)) {
        order.add(s.promptDate);
        byDate[s.promptDate] = [];
      }
      byDate[s.promptDate]!.add(s);
    }
    order.sort((a, b) => b.compareTo(a));
    final today = todayKey();
    return [
      for (final date in order) ...[
        // The day on the left, pink for today and grey behind it, its dare
        // on the right in capitals.
        Padding(
          padding: EdgeInsets.only(top: date == order.first ? 0 : 22, bottom: 14),
          child: Row(
            crossAxisAlignment: .baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                dayLabel(date, _l10n.feedToday).toUpperCase(),
                style: text.labelLarge?.copyWith(
                  fontSize: 12,
                  letterSpacing: 1.68,
                  color:
                      date == today ? SpotColors.pink : SpotColors.textLabel,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _sectionText(byDate[date]!).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: text.titleMedium?.copyWith(
                    fontSize: 13,
                    color: date == today
                        ? SpotColors.textSecondary
                        : SpotColors.textLabel,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Two cards a row. An odd last card leaves its right half empty
        // rather than stretching across it.
        for (var i = 0; i < byDate[date]!.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Row(
              crossAxisAlignment: .start,
              children: [
                for (var j = i; j < i + 2; j++) ...[
                  if (j > i) const SizedBox(width: 18),
                  Expanded(
                    child: j < byDate[date]!.length
                        ? SpotTile(
                            key: _tileKeys.putIfAbsent(
                                byDate[date]![j].id, () => GlobalKey()),
                            spot: byDate[date]![j],
                            favorite: _favorites.contains(byDate[date]![j].id),
                            onTap: () => _openMember(byDate[date]![j]),
                            photoHeight: 200,
                            showFooter: true,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        // FIRST SPOTTER ONLY, which reverses the 21 Aug call that had the
        // card close today's section every day. Once somebody else has
        // posted, the crew is awake and the card has nothing left to ask:
        // it was repeating "the app will not remind them" to a player
        // looking at proof that it did not need to.
        if (date == todayKey() && _firstToday && !_panelClosed) ...[
          _crewPanel(text),
          const SizedBox(height: 12),
        ],
      ],
    ];
  }

  // The section label is that day's prompt, or Freestyle when the section
  // holds nothing but free spots.
  String _sectionText(List<MemberSpot> spots) {
    for (final s in spots) {
      if (!s.isFree) return s.promptText;
    }
    return _l10n.commonFreestyle;
  }
}
