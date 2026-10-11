import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../rankings.dart';
import '../config.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_tile.dart';
import 'member.dart';

// Favourites album, laid out like a photo album: every spot the player
// hearted, all days mixed, newest first. Favourites live in the database
// (favourites table), so they survive anything. Tapping a tile opens the
// member page, and un-hearting there drops it from the album on the way
// back.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  bool _loading = true;
  List<MemberSpot> _spots = const [];
  String? _uid;
  // Same distinctions as the feed, so a decorated spot keeps its frame
  // inside the album.
  Set<String> _firstSpotIds = {};
  Set<String> _topSpotIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var spots = const <MemberSpot>[];
    try {
      final uid = supabase.auth.currentUser!.id;
      _uid = uid;
      _firstSpotIds = await fetchFirstSpotIds();
      _topSpotIds = await fetchTopSpotIds();
      // Explicit FKs: favourites, reactions and comments open several join
      // paths between these tables, and PostgREST bails with PGRST201
      // otherwise. Same story as the feed.
      final rows = await supabase
          .from('favorites')
          .select('spots!favorites_spot_id_fkey('
              'id, player_id, photo_url, selfie_url, location, created_at, '
              'prompts(date, text), '
              'players!spots_player_id_fkey(display_name), '
              'reactions(voter_id, emoji, swept), '
              'comments(id, author_id, text, created_at, '
              'players!comments_author_id_fkey(display_name)))')
          .eq('player_id', uid)
          .order('created_at', ascending: false);

      final spotRows = [
        for (final r in rows)
          if (r['spots'] != null) (r['spots'] as Map).cast<String, dynamic>(),
      ];

      // Signed URLs, the bucket is private.
      final paths = <String>[];
      for (final r in spotRows) {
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

      spots = [
        for (final r in spotRows)
          if (signedByPath[r['photo_url'] as String] != null)
            _toSpot(r, signedByPath, uid),
      ];
    } catch (e) {
      debugPrint('[favorites] load failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _spots = spots;
      _loading = false;
    });
  }

  // Read through a getter rather than captured up front: _toSpot runs after
  // an await, and State.context stays valid as long as the screen is mounted.
  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  MemberSpot _toSpot(
    Map<String, dynamic> r,
    Map<String, String> signed,
    String uid,
  ) {
    final prompt = r['prompts'] as Map?;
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
      final mine = map['voter_id'] as String == uid;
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
      promptDate: (prompt?['date'] as String?) ??
          (created.length >= 10 ? created.substring(0, 10) : ''),
      promptText: (prompt?['text'] as String?) ?? _l10n.commonFreestyle,
      isFree: prompt == null,
      isFirstSpot: _firstSpotIds.contains(id),
      isTopSpot: _topSpotIds.contains(id),
      reactionCounts: reactionCounts,
      myReactions: myReactions,
      comments: comments,
    );
  }

  // Same pager as the feed, over the album instead of the crew page.
  Future<void> _openMember(MemberSpot spot) async {
    final index = _spots.indexWhere((s) => s.id == spot.id);
    if (index < 0) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MemberSpotScreen(
          spots: _spots,
          initialIndex: index,
          uid: _uid,
          // Everything in the album is a favourite, that is what it is.
          favorites: {for (final s in _spots) s.id},
        ),
      ),
    );
    if (changed == true) {
      setState(() => _loading = true);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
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
              ScreenHeader(label: l10n.favoritesHeader, reverse: true),
              const SizedBox(height: 16),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: SpotColors.electricViolet,
                        ),
                      )
                    : _spots.isEmpty
                        ? Center(
                            child: Text(
                              l10n.favoritesEmpty,
                              style: text.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          )
                        : GridView.count(
                            crossAxisCount: 2,
                            childAspectRatio: SpotSizes.tileAspect,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            children: [
                              for (final spot in _spots)
                                SpotTile(
                                  spot: spot,
                                  favorite: true,
                                  onTap: () => _openMember(spot),
                                ),
                            ],
                          ),
              ),
              const SizedBox(height: 16),
              SpotButton(
                label: l10n.favoritesBack,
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
