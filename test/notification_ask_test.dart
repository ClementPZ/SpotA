import 'package:flutter_test/flutter_test.dart';
import 'package:spota/notification_ask.dart';
import 'package:spota/notifications.dart';

// The weekly ask rule, Clement's calls of 19 Oct 2026: once a week, three times
// in all, never once notifications are on.
void main() {
  final now = DateTime.utc(2026, 10, 19, 12);

  test('a new player is asked straight away', () {
    expect(
      shouldAskAgain(
          status: NotifStatus.notAsked, lastAsk: null, asks: 0, now: now),
      isTrue,
    );
  });

  test('a player who is on is never asked', () {
    expect(
      shouldAskAgain(status: NotifStatus.on, lastAsk: null, asks: 0, now: now),
      isFalse,
    );
  });

  test('not twice inside a week, again after seven days', () {
    DateTime ago(int days) => now.subtract(Duration(days: days));
    expect(
      shouldAskAgain(
          status: NotifStatus.denied, lastAsk: ago(6), asks: 1, now: now),
      isFalse,
    );
    expect(
      shouldAskAgain(
          status: NotifStatus.denied, lastAsk: ago(7), asks: 1, now: now),
      isTrue,
    );
  });

  test('three asks and no more', () {
    expect(
      shouldAskAgain(
        status: NotifStatus.denied,
        lastAsk: now.subtract(const Duration(days: 30)),
        asks: kMaxWeeklyAsks,
        now: now,
      ),
      isFalse,
    );
    expect(
      shouldAskAgain(
        status: NotifStatus.denied,
        lastAsk: now.subtract(const Duration(days: 30)),
        asks: kMaxWeeklyAsks - 1,
        now: now,
      ),
      isTrue,
    );
  });
}
