// Comment moderation, V2 session 9. Full feed moderation stays out of MVP
// scope (SPEC.md section 11) for cost, so this is a wordlist check rather
// than a call to an outside service, run here before a comment ever leaves
// the device and again in Postgres (supabase/migrations, contains_blocked_word)
// as the backstop for anything that reaches the database some other way.
//
// The two lists are kept in sync by hand, the same way kReactionEmoji in
// config.dart and reactions_emoji_check are two copies of one list.

// English, French and Spanish, the app's three shipped languages, I18N.md.
const List<String> kBlockedWords = [
  // English
  'fuck', 'shit', 'bitch', 'asshole', 'cunt', 'nigger', 'faggot', 'whore',
  // French
  'connard', 'connasse', 'pute', 'salope', 'encule', 'enfoire', 'pd',
  // Spanish
  'puta', 'mierda', 'pendejo', 'maricon', 'gilipollas', 'zorra',
];

// A word has to START with a blocked entry, not just contain one:
// "classy" never trips on "ass" mid-word, but "fucking" still trips on
// "fuck" since that is where the word itself begins. Splits on anything
// that is not a letter, so accents and punctuation both fall away cleanly,
// and blocked words are matched with their own accents already stripped.
bool containsBlockedWord(String text) {
  final words = text
      .toLowerCase()
      .split(RegExp(r'[^\p{L}]+', unicode: true))
      .map(_stripDiacritics);
  return words.any((w) => kBlockedWords.any(w.startsWith));
}

const Map<String, String> _diacritics = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'ô': 'o',
  'ö': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ñ': 'n',
};

String _stripDiacritics(String word) =>
    word.split('').map((c) => _diacritics[c] ?? c).join();
