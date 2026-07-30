import 'main.dart';

// Distinctions calculees a l'echelle de la communaute (pas de la page affichee).
//
// Pourquoi une requete dediee plutot que de deduire depuis la liste du feed:
// le feed est pagine par lots de 40 et trie du plus RECENT au plus ancien, donc
// le premier spot d'un prompt est justement celui qui arrive en dernier,
// souvent sur une page pas encore chargee. Le calculer sur la page courante
// designerait un faux gagnant.
//
// La requete reste legere: deux colonnes, aucune jointure, aucune URL signee.
// La RLS (spots_select_group) limite deja la lecture au groupe du joueur, donc
// pas de filtre group_id a passer ici.
Future<Set<String>> fetchFirstSpotIds() async {
  // Free spots exclus: prompt_id est null, on ne peut pas etre "premier" sur
  // un defi qui n'existe pas.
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

// Spot le plus upvote de chaque prompt (un seul gagnant par jour). Meme raison
// que ci-dessus: le classement doit porter sur toute la communaute, pas sur la
// page affichee. La RLS limite deja upvotes au groupe du joueur.
Future<Set<String>> fetchTopSpotIds() async {
  final rows = await supabase
      .from('upvotes')
      .select('spot_id, prompt_id, created_at')
      .order('created_at', ascending: true);

  // Par spot: nombre de votes, date du DERNIER vote recu (les lignes arrivent
  // triees, la derniere ecriture gagne), et le prompt concerne.
  final counts = <String, int>{};
  final lastVote = <String, String>{};
  final promptOf = <String, String>{};
  for (final r in rows) {
    final spotId = r['spot_id'] as String;
    counts[spotId] = (counts[spotId] ?? 0) + 1;
    lastVote[spotId] = r['created_at'] as String;
    promptOf[spotId] = r['prompt_id'] as String;
  }

  // Un gagnant par prompt: le plus de votes. A egalite, celui qui a atteint ce
  // score en PREMIER, sinon le badge sauterait d'un spot a l'autre au hasard.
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
