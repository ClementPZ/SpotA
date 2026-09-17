import 'package:flutter_test/flutter_test.dart';
import 'package:spota/comment_filter.dart';

// The client half of the wordlist check, V2 session 9. The database half
// (contains_blocked_word, supabase/migrations) is the same list normalised
// the same way, translate() standing in for _stripDiacritics.

void main() {
  test('a clean comment passes', () {
    expect(containsBlockedWord('nice find, love the colours'), isFalse);
  });

  test('a blocked English word is caught, any case', () {
    expect(containsBlockedWord('this is FUCKING great'), isTrue);
  });

  test('an inflected form is caught too, matched on where the word starts', () {
    expect(containsBlockedWord('you fuckers'), isTrue);
  });

  test('a blocked French word is caught, accent and all', () {
    expect(containsBlockedWord("quelle enculé de spot"), isTrue);
  });

  test('a blocked Spanish word is caught', () {
    expect(containsBlockedWord('vaya mierda de foto'), isTrue);
  });

  test(
    'a word only containing a blocked word as a substring is not caught',
    () {
      // "ass" sits inside "class" and "classy", a whole-word match only.
      expect(containsBlockedWord('that is a classy shot'), isFalse);
    },
  );

  test('120 characters is the caller\'s job, not the filter\'s', () {
    // The filter answers one question, whether a blocked word is present.
    // The 120 cap is enforced by the TextField (comment_overlay.dart) and
    // the migration's comments_text_length_check, not here.
    expect(containsBlockedWord('x' * 200), isFalse);
  });
}
