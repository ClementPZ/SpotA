import 'main.dart';

// Distinctions computed across the whole community, never across the page
// currently on screen.
//
// Why a dedicated query rather than deriving this from the loaded feed: the
// feed pages in batches of 40 sorted NEWEST first, so the first spot on a
// prompt is precisely the last one to arrive, usually on a page nobody has
// loaded yet. Computing it from the current page would crown the wrong
// player.
//
// The query stays cheap: two columns, no join, no signed URL. RLS
// (spots_select_group) already scopes reads to the player's own group, so
// there is no group_id filter to pass here.
Future<Set<String>> fetchFirstSpotIds() async {
  // Free spots are excluded, their prompt_id is null. You cannot be first on
  // a dare that does not exist.
  final rows = await _readAll(
    (from, to) => supabase
        .from('spots')
        .select('id, prompt_id')
        .not('prompt_id', 'is', null)
        .order('created_at', ascending: true)
        .order('id', ascending: true)
        .range(from, to),
  );

  final firstByPrompt = <String, String>{};
  for (final r in rows) {
    firstByPrompt.putIfAbsent(
      r['prompt_id'] as String,
      () => r['id'] as String,
    );
  }
  return firstByPrompt.values.toSet();
}

// Most reacted-to spot per prompt, a single winner per day. The count is
// REACTIONS, the same number the reactions pill shows: every emoji dropped
// counts one, a slay counts two. Clement's call 21 Oct 2026, it counted
// distinct people before and read as stale next to the pill. Comments and
// reactions to comments do not count. Free spots are excluded, their
// prompt_id is null, same as fetchFirstSpotIds. Same reasoning as above for
// the dedicated query: the ranking has to cover the whole community, not the
// rendered page. RLS already scopes reactions to the player's crew.
Future<Set<String>> fetchTopSpotIds() async {
  final rows = await _readAll(
    (from, to) => supabase
        .from('reactions')
        .select('spot_id, swept, created_at, spots!inner(prompt_id)')
        .not('spots.prompt_id', 'is', null)
        .order('created_at', ascending: true)
        .order('spot_id', ascending: true)
        .order('voter_id', ascending: true)
        .order('emoji', ascending: true)
        .range(from, to),
  );
  return topSpotIdsOf(rows);
}

// The ranking itself, apart from the read so a test can feed it rows. Rows
// arrive sorted by created_at, oldest first.
Set<String> topSpotIdsOf(List<Map<String, dynamic>> rows) {
  // Per spot: its reaction count, the timestamp of its FIRST reaction (rows
  // arrive sorted, so the earliest write is the one kept), which prompt it
  // belongs to.
  final countBySpot = <String, int>{};
  final firstReaction = <String, String>{};
  final promptOf = <String, String>{};
  for (final r in rows) {
    final spotId = r['spot_id'] as String;
    countBySpot[spotId] =
        (countBySpot[spotId] ?? 0) + (r['swept'] == true ? 2 : 1);
    firstReaction.putIfAbsent(spotId, () => r['created_at'] as String);
    promptOf.putIfAbsent(
      spotId,
      () => (r['spots'] as Map)['prompt_id'] as String,
    );
  }

  // One winner per prompt, the most reactions. On a tie, whoever started
  // collecting reactions FIRST keeps it, otherwise the badge would hop
  // between spots at random on every refresh.
  final winnerByPrompt = <String, String>{};
  for (final spotId in countBySpot.keys) {
    final promptId = promptOf[spotId]!;
    final count = countBySpot[spotId]!;
    final champion = winnerByPrompt[promptId];
    final championCount = champion == null ? 0 : countBySpot[champion]!;
    final wins = champion == null ||
        count > championCount ||
        (count == championCount &&
            firstReaction[spotId]!.compareTo(firstReaction[champion]!) < 0);
    if (wins) winnerByPrompt[promptId] = spotId;
  }
  return winnerByPrompt.values.toSet();
}

// The server hands back 1000 rows at most per read and says nothing about the
// rest. Both rankings read the whole crew history, which outgrows that, and
// the rows past it were the NEWEST ones: the badges froze on old reactions.
// So the read goes page by page until a short page.
const int _kPage = 1000;

Future<List<Map<String, dynamic>>> _readAll(
  Future<List<Map<String, dynamic>>> Function(int from, int to) page,
) async {
  final all = <Map<String, dynamic>>[];
  for (var from = 0;; from += _kPage) {
    final rows = await page(from, from + _kPage - 1);
    all.addAll(rows);
    if (rows.length < _kPage) return all;
  }
}
