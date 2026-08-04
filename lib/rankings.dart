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

// Most upvoted spot per prompt, a single winner per day. Same reasoning as
// above: the ranking has to cover the whole community, not the rendered
// page. RLS already scopes upvotes to the player's group.
Future<Set<String>> fetchTopSpotIds() async {
  final rows = await supabase
      .from('upvotes')
      .select('spot_id, prompt_id, created_at')
      .order('created_at', ascending: true);

  // Per spot: vote count, timestamp of the LAST vote received (rows arrive
  // sorted, so the final write wins), and which prompt it belongs to.
  final counts = <String, int>{};
  final lastVote = <String, String>{};
  final promptOf = <String, String>{};
  for (final r in rows) {
    final spotId = r['spot_id'] as String;
    counts[spotId] = (counts[spotId] ?? 0) + 1;
    lastVote[spotId] = r['created_at'] as String;
    promptOf[spotId] = r['prompt_id'] as String;
  }

  // One winner per prompt, the highest vote count. On a tie, whoever reached
  // that score FIRST keeps it, otherwise the badge would hop between spots
  // at random on every refresh.
  final winnerByPrompt = <String, String>{};
  for (final entry in counts.entries) {
    final spotId = entry.key;
    final promptId = promptOf[spotId]!;
    final champion = winnerByPrompt[promptId];
    final wins = champion == null ||
        entry.value > counts[champion]! ||
        (entry.value == counts[champion]! &&
            lastVote[spotId]!.compareTo(lastVote[champion]!) < 0);
    if (wins) winnerByPrompt[promptId] = spotId;
  }
  return winnerByPrompt.values.toSet();
}
