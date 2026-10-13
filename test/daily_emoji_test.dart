import 'package:flutter_test/flutter_test.dart';

import 'package:spota/daily_emoji.dart';

void main() {
  test('the emoji of a day is fixed, and tomorrow brings another', () {
    final a = emojiOfDay(DateTime(2026, 10, 13, 8));
    expect(emojiOfDay(DateTime(2026, 10, 13, 23, 59)), a);
    expect(emojiOfDay(DateTime(2026, 10, 14)), isNot(a));
    expect(kDailyEmoji, contains(a));
  });

  test('no emoji appears twice in the list', () {
    expect(kDailyEmoji.toSet().length, kDailyEmoji.length);
  });
}
