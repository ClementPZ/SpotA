import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../invite.dart';
import '../main.dart';
import '../rankings.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_tile.dart';
import 'capture.dart';
import 'favorites.dart';
import 'invitation.dart';
import 'member.dart';

// Crew page: les spots du groupe en liste infinie, divisee par jour (section =
// jour + prompt du jour), pagination par lots au scroll. Photos en URLs
// signees (bucket prive). Tap sur une vignette -> member page (permutation
// spot/selfy, poke, favori, validation, suppression de son propre spot).
// Acces a l'album Favorites, et capture libre via Free spotting.
// On n'arrive ici qu'apres avoir poste son spot du jour (gate cote app).
class CommunityFeedScreen extends StatefulWidget {
  const CommunityFeedScreen({super.key, this.prompt});

  // Ligne de la table prompts du jour (id, text), point d'entree du gate.
  // Null quand on arrive d'un free spot ou du raccourci demo.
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
  String? _inviteCode;
  String? _groupId;
  String? _uid;
  List<MemberSpot> _spots = const [];
  Set<String> _favorites = {};
  // Distinctions calculees sur toute la communaute et pas sur la page
  // courante (cf. rankings.dart).
  Set<String> _firstSpotIds = {};
  Set<String> _topSpotIds = {};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _refresh();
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
          .select('group_id, groups(name, invite_code)')
          .eq('id', uid)
          .single();
      final group = player['groups'] as Map;
      _groupName = group['name'] as String;
      _inviteCode = group['invite_code'] as String;
      _groupId = player['group_id'] as String;
      _favorites = {};
      _firstSpotIds = await fetchFirstSpotIds();
      _topSpotIds = await fetchTopSpotIds();
      spots = await _fetchPage(0);
      _hasMore = spots.length == _pageSize;
    } catch (e) {
      // Erreur reseau: liste vide, pull-to-refresh pour recharger.
      debugPrint('[feed] load failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _spots = spots;
      _loading = false;
    });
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

  // Une page de spots du groupe (tous jours confondus, du plus recent au plus
  // ancien), avec URLs signees, favoris et validations.
  Future<List<MemberSpot>> _fetchPage(int offset) async {
    // players! avec la FK explicite: favorites et validations creent d'autres
    // chemins de jointure spots<->players -> sans elle PostgREST refuse
    // l'embed (PGRST201) et le feed sortirait vide.
    final rows = await supabase
        .from('spots')
        .select('id, player_id, photo_url, selfie_url, location, created_at, '
            'prompts(date, text), '
            'players!spots_player_id_fkey(display_name), '
            'validations(voter_id), '
            'upvotes(voter_id)')
        .eq('group_id', _groupId!)
        .order('created_at', ascending: false)
        .range(offset, offset + _pageSize - 1);

    // Une URL signee par fichier (bucket prive). Les chemins introuvables
    // (SignedUrlFailure) sont simplement absents de la map.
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

    // Mes favoris parmi cette page.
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
    final prompt = r['prompts'] as Map?;
    final created = r['created_at'] as String? ?? '';
    final voters = [
      for (final v in (r['validations'] as List? ?? const []))
        (v as Map)['voter_id'] as String,
    ];
    final upvoters = [
      for (final u in (r['upvotes'] as List? ?? const []))
        (u as Map)['voter_id'] as String,
    ];
    final id = r['id'] as String;
    return MemberSpot(
      id: id,
      playerId: r['player_id'] as String,
      displayName:
          (r['players'] as Map?)?['display_name'] as String? ?? 'A mate',
      spotUrl: signed[r['photo_url'] as String]!,
      spotPath: r['photo_url'] as String,
      selfieUrl:
          r['selfie_url'] == null ? null : signed[r['selfie_url'] as String],
      selfiePath: r['selfie_url'] as String?,
      location: r['location'] as String?,
      // Free spot: pas de prompt, rattache au jour de sa creation.
      promptDate: (prompt?['date'] as String?) ??
          (created.length >= 10 ? created.substring(0, 10) : ''),
      promptText: (prompt?['text'] as String?) ?? 'Freestyle',
      isFree: prompt == null,
      validationCount: voters.length,
      validatedByMe: voters.contains(_uid),
      isFirstSpot: _firstSpotIds.contains(id),
      isTopSpot: _topSpotIds.contains(id),
      upvoteCount: upvoters.length,
      upvotedByMe: upvoters.contains(_uid),
    );
  }

  // Tap sur une vignette: member page. Recharge au retour si favori,
  // validation ou suppression ont change quelque chose.
  Future<void> _openMember(MemberSpot spot) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MemberSpotScreen(
          member: spot,
          isMine: spot.playerId == _uid,
          isFavorite: _favorites.contains(spot.id),
        ),
      ),
    );
    if (changed == true) await _refresh();
  }

  // Album des favoris. Recharge au retour (favoris modifiables la-bas).
  Future<void> _openFavorites() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FavoritesScreen()),
    );
    await _refresh();
  }

  // Capture libre, hors prompt du jour.
  Future<void> _freeSpot() async {
    final groupId = _groupId;
    if (groupId == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CaptureScreen(groupId: groupId)),
    );
    await _refresh();
  }

  // Demo: repart de zero (deconnexion de l'utilisateur anonyme) pour rejouer
  // toute la journey depuis l'ecran "Join crew".
  Future<void> _confirmRestart() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restart the demo?'),
        content: const Text(
          'Signs you out and goes back to the Join crew screen, so the whole '
          'journey can be replayed. For demo purposes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restart'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const InvitationScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
              const ScreenHeader(label: 'Your crew', reverse: true),
              // Album des favoris (marque-pages perso, vert = self).
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _openFavorites,
                  icon: const Icon(
                    Icons.favorite,
                    size: 16,
                    color: SpotColors.billiesGreen,
                  ),
                  label: Text(
                    'Favorites',
                    style: text.bodySmall
                        ?.copyWith(color: SpotColors.billiesGreen),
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
                                    'No spots yet.\nPull to refresh.',
                                    style: text.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              )
                            : ListView(
                                controller: _scroll,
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
              // Capture libre a partager avec la crew (hors prompt du jour).
              SpotButton(label: 'Free spotting', onPressed: _freeSpot),
              const SizedBox(height: 12),
              SpotButton(
                label: 'Invite a friend',
                intent: SpotIntent.self,
                onPressed: _groupName == null || _inviteCode == null
                    ? null
                    : () => shareInvite(
                          groupName: _groupName!,
                          inviteCode: _inviteCode!,
                        ),
              ),
              const SizedBox(height: 12),
              // CTA systeme (blanc): rejoue toute la journey depuis Join crew.
              SpotButton(
                label: 'Restart demo',
                intent: SpotIntent.system,
                variant: SpotButtonVariant.outlined,
                onPressed: _confirmRestart,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Sections par jour: "Today" (ou la date) + le prompt du jour, puis la
  // grille des spots de ce jour (prompt du jour et free spots melanges).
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
    return [
      for (final date in order) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Text.rich(
            TextSpan(
              text: _dayLabel(date),
              style: text.titleLarge,
              children: [
                TextSpan(
                  text: '   ${_sectionText(byDate[date]!)}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (final spot in byDate[date]!)
              SpotTile(
                spot: spot,
                favorite: _favorites.contains(spot.id),
                onTap: () => _openMember(spot),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  // Le libelle de section = le prompt du jour; si la section n'a que des
  // free spots, Freestyle.
  String _sectionText(List<MemberSpot> spots) {
    for (final s in spots) {
      if (!s.isFree) return s.promptText;
    }
    return 'Freestyle';
  }

  String _dayLabel(String date) {
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    if (date == today) return 'Today';
    final parts = date.split('-');
    if (parts.length != 3) return date;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = (int.tryParse(parts[1]) ?? 1).clamp(1, 12);
    final d = int.tryParse(parts[2]) ?? 0;
    return '$d ${months[m - 1]}';
  }
}
