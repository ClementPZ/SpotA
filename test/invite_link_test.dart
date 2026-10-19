import 'package:flutter_test/flutter_test.dart';
import 'package:spota/invite.dart';
import 'package:spota/pending_invite.dart';

// The link a player sends, 19 Oct 2026: the inviter's name rides in the path so
// the preview can say who invited, and the code stays the last segment, the one
// the app reads back.
void main() {
  test('the name goes in front of the code', () {
    expect(
      inviteLink('AB12CD34', 'Clément'),
      'https://clementpz.com/spota/join/from/Cl%C3%A9ment/AB12CD34',
    );
  });

  test('no name, the old link', () {
    expect(inviteLink('AB12CD34', null),
        'https://clementpz.com/spota/join/AB12CD34');
    expect(inviteLink('AB12CD34', '   '),
        'https://clementpz.com/spota/join/AB12CD34');
  });

  test('a long name is cut to 24 characters', () {
    final link = inviteLink('AB12CD34', 'a' * 40);
    expect(link, endsWith('/from/${'a' * 24}/AB12CD34'));
  });

  test('a slash in a name cannot add a segment', () {
    expect(inviteLink('AB12CD34', 'a/b'), contains('/from/a%2Fb/AB12CD34'));
  });

  test('the app still finds the code in the new link, and the old one', () {
    expect(inviteCodeFrom(inviteLink('AB12CD34', 'Clément')), 'AB12CD34');
    expect(inviteCodeFrom(inviteLink('AB12CD34', null)), 'AB12CD34');
  });
}
