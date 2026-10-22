import 'package:flutter_test/flutter_test.dart';
import 'package:spota/rankings.dart';

// The top spot counts reactions, a slay two, the way the reactions pill does.
Map<String, dynamic> _r(String spot, String at, {bool swept = false, String prompt = 'p1'}) => {
      'spot_id': spot,
      'swept': swept,
      'created_at': at,
      'spots': {'prompt_id': prompt},
    };

void main() {
  test('more reactions wins, not more people', () {
    // A: one person, three emoji. B: two people, one emoji each.
    final rows = [
      _r('B', '2026-10-21T08:00:00Z'),
      _r('A', '2026-10-21T08:01:00Z'),
      _r('A', '2026-10-21T08:02:00Z'),
      _r('A', '2026-10-21T08:03:00Z'),
      _r('B', '2026-10-21T08:04:00Z'),
    ];
    expect(topSpotIdsOf(rows), {'A'});
  });

  test('a slay counts two', () {
    final rows = [
      _r('A', '2026-10-21T08:00:00Z'),
      _r('A', '2026-10-21T08:01:00Z'),
      _r('B', '2026-10-21T08:02:00Z', swept: true),
      _r('B', '2026-10-21T08:03:00Z'),
    ];
    expect(topSpotIdsOf(rows), {'B'});
  });

  test('a tie goes to the spot that was reacted to first', () {
    final rows = [
      _r('B', '2026-10-21T08:00:00Z'),
      _r('A', '2026-10-21T08:01:00Z'),
    ];
    expect(topSpotIdsOf(rows), {'B'});
  });

  test('one winner per dare', () {
    final rows = [
      _r('A', '2026-10-21T08:00:00Z'),
      _r('C', '2026-10-21T08:01:00Z', prompt: 'p2'),
    ];
    expect(topSpotIdsOf(rows), {'A', 'C'});
  });
}
