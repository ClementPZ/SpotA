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
  final rows = await supabase
      .from('spots')
      .select('id, prompt_id')
      .not('prompt_id', 'is', null)
      .order('created_at', ascending: true);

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
// DISTINCT people, not reactions: someone who drops all three emoji on one
// spot still counts once, see the 10 Sep emoji session. Free spots are
// excluded, their prompt_id is null, same as fetchFirstSpotIds. Same
// reasoning as above for the dedicated query: the ranking has to cover the
// whole community, not the rendered page. RLS already scopes reactions to
// the player's group.
Future<Set<String>> fetchTopSpotIds() async {
  final rows = await supabase
      .from('reactions')
      .select('spot_id, voter_id, created_at, spots!inner(prompt_id)')
      .not('spots.prompt_id', 'is', null)
      .order('created_at', ascending: true);

  // Per spot: distinct voters, and the timestamp of its FIRST reaction (rows
  // arrive sorted, so the earliest write is the one kept), which prompt it
  // belongs to.
  final votersBySpot = <String, Set<String>>{};
  final firstReaction = <String, String>{};
  final promptOf = <String, String>{};
  for (final r in rows) {
    final spotId = r['spot_id'] as String;
    votersBySpot.putIfAbsent(spotId, () => {}).add(r['voter_id'] as String);
    firstReaction.putIfAbsent(spotId, () => r['created_at'] as String);
    promptOf.putIfAbsent(
      spotId,
      () => (r['spots'] as Map)['prompt_id'] as String,
    );
  }

  // One winner per prompt, the most distinct voters. On a tie, whoever
  // started collecting reactions FIRST keeps it, otherwise the badge would
  // hop between spots at random on every refresh.
  final winnerByPrompt = <String, String>{};
  for (final spotId in votersBySpot.keys) {
    final promptId = promptOf[spotId]!;
    final count = votersBySpot[spotId]!.length;
    final champion = winnerByPrompt[promptId];
    final championCount = champion == null ? 0 : votersBySpot[champion]!.length;
    final wins = champion == null ||
        count > championCount ||
        (count == championCount &&
            firstReaction[spotId]!.compareTo(firstReaction[champion]!) < 0);
    if (wins) winnerByPrompt[promptId] = spotId;
  }
  return winnerByPrompt.values.toSet();
}
