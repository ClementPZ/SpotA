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
}
