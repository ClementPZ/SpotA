import 'package:flutter_test/flutter_test.dart';
import 'package:spota/pending_invite.dart';

void main() {
  test('a code is read from the page link, the app link or by hand', () {
    expect(inviteCodeFrom('https://clementpz.com/spota/join/ab12cd34'), 'AB12CD34');
    expect(inviteCodeFrom('spota://join/AB12CD34'), 'AB12CD34');
    expect(inviteCodeFrom('  ab12cd34 '), 'AB12CD34');
  });

  test('anything that is not a code is refused', () {
    expect(inviteCodeFrom(''), isNull);
    expect(inviteCodeFrom('hello there'), isNull);
    expect(inviteCodeFrom('https://clementpz.com/spota/join/'), isNull);
    expect(inviteCodeFrom('abc'), isNull);
  });

  test('the clipboard link is taken from the page, or from a chat with a name', () {
    expect(
      inviteCodeFromLinkText('https://clementpz.com/spota/join/ab12cd34'),
      'AB12CD34',
    );
    expect(
      inviteCodeFromLinkText('https://clementpz.com/spota/join/from/Alice/ab12cd34'),
      'AB12CD34',
    );
    expect(
      inviteCodeFromLinkText('https://clementpz.com/spota/join/from/Jean%20Luc/ab12cd34'),
      'AB12CD34',
    );
    expect(
      inviteCodeFromLinkText('  https://clementpz.com/spota/join/ab12cd34\n'),
      'AB12CD34',
    );
  });

  test('anything else on the clipboard is left alone', () {
    expect(inviteCodeFromLinkText(null), isNull);
    expect(inviteCodeFromLinkText(''), isNull);
    expect(inviteCodeFromLinkText('ab12cd34'), isNull);
    expect(inviteCodeFromLinkText('https://example.com/spota/join/ab12cd34'), isNull);
    expect(inviteCodeFromLinkText('http://clementpz.com/spota/join/ab12cd34'), isNull);
    expect(inviteCodeFromLinkText('spota://join/ab12cd34'), isNull);
    expect(inviteCodeFromLinkText('https://clementpz.com/spota/join/abc'), isNull);
    expect(
      inviteCodeFromLinkText('join me https://clementpz.com/spota/join/ab12cd34'),
      isNull,
    );
    expect(
      inviteCodeFromLinkText('https://clementpz.com/spota/join/from/a/b/ab12cd34'),
      isNull,
    );
  });
}
