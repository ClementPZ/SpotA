import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../invite.dart';
import '../joined_crews.dart';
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
  String? _groupName;
  // The crew's own invite_code, for the invite to carry. groups_select_member
  // scopes the row to the crew the player is in, so this reads their code and
  // never anybody else's.
  String? _groupCode;
  String? _groupId;
  String? _uid;
  // The player's own name, kept so the switcher can re-join another crew
  // without asking for it again. join_group() takes both or neither.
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
  List<MemberSpot> _spots = const [];
  Set<String> _favorites = {};
  // Distinctions computed across the whole community rather than the
  // current page, see rankings.dart.
  Set<String> _firstSpotIds = {};
  Set<String> _topSpotIds = {};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _refresh();
    crewWokenToday().then((v) {
      if (mounted && v) setState(() => _crewWoken = true);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loading || _loadingMore || !_hasMore) return;
    if (_scroll.position.extentAfter < 400) _loadMore();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    var spots = const <MemberSpot>[];
    try {
      final uid = supabase.auth.currentUser!.id;
      _uid = uid;
      final player = await supabase
          .from('players')
          .select('group_id, display_name, groups(name, invite_code)')
          .eq('id', uid)
          .single();
      final group = player['groups'] as Map;
      _groupName = group['name'] as String;
      _groupCode = group['invite_code'] as String;
      _displayName = player['display_name'] as String?;
      _groupId = player['group_id'] as String;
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

  // The size of the crew, me included. RLS scopes players to my own group,
  // so the filter only names what the policy already does. -1 on failure
  // rather than a throw: a missing count must not empty the whole page.
  Future<int> _fetchCrewSize() async {
    try {
      final members = await supabase
          .from('players')
          .select('id')
          .eq('group_id', _groupId!);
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
        .eq('group_id', _groupId!)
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
        ),
      ),
    );
    if (changed == true) await _refresh();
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
    final groupId = _groupId;
    if (groupId == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CaptureScreen(groupId: groupId)),
    );
    await _refresh();
  }

  // The crew switcher, behind a long press on the header and a local unlock
  // code. A tester never finds it by accident, and one who is told about it
  // gets there in two gestures.
  //
  // Interface mask only, and it has to be read as one: the invite codes are
  // what actually let a device into a crew, this list holds nothing the phone
  // did not already join, join_group() still checks the code, and there is no
  // policy or admin flag behind any of it. Decided 22 Aug, see HANDOFF.
  Future<void> _askCrewSwitch() async {
    if (!await _unlocked()) return;
    final crews = await loadJoinedCrews();
    if (!mounted) return;
    // What the unlock opens depends on what this phone holds. One crew means
    // there is nothing to switch between, so the code field is followed by
    // the join field rather than by a list of one line, which was a dead end
    // wearing the shape of a choice. Two or more and the list is the point.
    if (crews.length < 2) {
      await _askJoinCode();
      return;
    }
    final picked = await _pickCrew(crews);
    if (picked == null || !mounted) return;
    await _switchTo(picked);
  }

  // The unlock. One field, one CTA, nothing else: the second door is not a
  // button here any more, it is what the unlock opens when this phone has
  // only ever joined one crew.
  //
  // A wrong code says so. The silence was there so the dialog would not
  // confirm there is a door, but a dialog titled "Switch crew" carrying a CTA
  // has already confirmed it, and the silence only read as a dead button.
  Future<bool> _unlocked() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SpotColors.surfaceDark,
        title: Text(_l10n.crewSwitchUnlockTitle,
            style: Theme.of(ctx).textTheme.bodyMedium),
        content: TextField(
          controller: controller,
          autofocus: true,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          style: Theme.of(ctx).textTheme.bodyMedium,
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
          decoration:
              spotInputDecoration(ctx, hint: _l10n.crewSwitchUnlockHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(_l10n.crewSwitchGoCta),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || !mounted) return false;
    if (code.trim().toUpperCase() != kCrewSwitchUnlockCode) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_l10n.crewSwitchWrongCode)));
      return false;
    }
    return true;
  }

  // The second dialog, in the first one's place: a crew this phone has never
  // joined, by the invite code somebody sent them. The pseudo is not asked
  // again, they already have one and join_group() takes the code and the name
  // the same way onboarding does, so nothing new is minted and their row
  // simply moves.
  Future<void> _askJoinCode() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SpotColors.surfaceDark,
        title: Text(_l10n.crewSwitchJoinAnother,
            style: Theme.of(ctx).textTheme.bodyMedium),
        content: TextField(
          controller: controller,
          autofocus: true,
          autocorrect: false,
          // Never uppercased, only trimmed, as on the landing: join_group()
          // matches on upper(p_code) and a pasted code carries a space often
          // enough to be worth the call.
          textCapitalization: TextCapitalization.characters,
          style: Theme.of(ctx).textTheme.bodyMedium,
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
          decoration: spotInputDecoration(ctx, hint: _l10n.invitationCodeHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(_l10n.crewSwitchJoinCta),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = code?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return;
    await _joinByCode(trimmed);
  }

  Future<JoinedCrew?> _pickCrew(List<JoinedCrew> crews) {
    return showDialog<JoinedCrew>(
      context: context,
      builder: (ctx) {
        final text = Theme.of(ctx).textTheme;
        return SimpleDialog(
          backgroundColor: SpotColors.surfaceDark,
          title: Text(_l10n.crewSwitchPick, style: text.bodySmall),
          children: [
            for (final crew in crews)
              SimpleDialogOption(
                onPressed: () => Navigator.of(ctx).pop(crew),
                // The crew in force is marked rather than dropped from the
                // list, so it reads as a place you are in and not as a menu
                // of elsewheres.
                child: Text(
                  crew.name,
                  style: text.bodyMedium?.copyWith(
                    color: crew.code == _groupCode
                        ? SpotColors.electricViolet
                        : SpotColors.pureWhite,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // Switching is join_group() again, with the name the player already has.
  // Their row moves to the new group_id and every policy reads through
  // current_group_id(), so the spots they posted in the other crew go out of
  // reach until they switch back. Nothing is deleted, those spots belong to
  // that crew's feed and stay in it.
  Future<void> _switchTo(JoinedCrew crew) async {
    if (crew.code == _groupCode) return;
    await _joinByCode(crew.code);
  }

  // The one call both doors land on. A code the device already holds and a
  // code just typed do exactly the same thing, so they share the path.
  // 'invalid invite code' is worth naming here, unlike the unlock: this is a
  // code somebody gave them and a typo is the likely reason.
  Future<void> _joinByCode(String code) async {
    final name = _displayName;
    if (name == null) return;
    try {
      final group = await supabase.rpc('join_group', params: {
        'p_code': code,
        'p_display_name': name,
      });
      await rememberJoinedCrew(group);
    } catch (e) {
      debugPrint('[feed] crew join failed: $e');
      if (!mounted) return;
      final message = e is PostgrestException &&
              e.message.contains('invalid invite code')
          ? _l10n.registerInvalidCode
          : _l10n.crewSwitchFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (!mounted) return;
    await _refresh();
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
                title: _groupName ?? l10n.feedHeader.replaceAll('*', ''),
                subtitle: _crewCount,
                showLanguage: false,
                onTitleLongPress: _askCrewSwitch,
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
                child: _loading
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
                      ),
              ),
              const SizedBox(height: 16),
              // Free capture to share with the crew, off today's prompt.
              // Capped at kFreeSpotsPerDay, see config. PRIMARY: it is the one
              // thing this page lets you make, and the crew card above sends a
              // message rather than opening a camera.
              // Until the count has been read the button offers nothing: a
              // failed load turns it into a retry, never a free spot.
              SpotButton(
                label: _freeSpotsKnown
                    ? _freeSpotLabel
                    : (_loading ? '...' : l10n.commonRetry),
                onPressed: !_freeSpotsKnown
                    ? (_loading ? null : _refresh)
                    : (_freeSpotsUsed >= kFreeSpotsPerDay ? null : _freeSpot),
              ),
              const SizedBox(height: 12),
              // The crew page is where a player lands every day after
              // posting, and it had no way back but the iOS swipe.
              SpotButton(
                label: l10n.feedBackToToday,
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: BoxDecoration(
        color: SpotColors.surfaceDark,
        borderRadius: BorderRadius.circular(SpotRadius.button),
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Text(l10n.feedPanelFirstTitle, style: text.titleMedium),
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
              onPressed: _groupName == null
                  ? null
                  : () {
                      setState(() => _crewWoken = true);
                      markCrewWoken();
                      shareDareCard(
                        l10n: l10n,
                        groupName: _groupName!,
                        promptText: widget.prompt == null
                            ? null
                            : promptText(widget.prompt!),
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
        if (date == todayKey() && _firstToday) ...[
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
