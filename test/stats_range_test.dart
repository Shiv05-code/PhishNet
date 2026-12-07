import 'package:flutter_test/flutter_test.dart';
import 'package:phishnet_app/models/stats_range.dart';

void main() {
  test('scam rate is the percent of high-risk scans', () {
    const s = RangeStats(total: 3, high: 1, medium: 1, low: 1);
    expect(s.scamRate, 33);
  });

  test('no scans gives a zero scam rate', () {
    const s = RangeStats(total: 0, high: 0, medium: 0, low: 0);
    expect(s.scamRate, 0);
  });

  test('fromJson reads the backend counts', () {
    final s = RangeStats.fromJson({
      'total': 4,
      'high': 1,
      'medium': 1,
      'low': 2,
    });
    expect((s.total, s.high, s.medium, s.low), (4, 1, 1, 2));
  });

  test('fromJson treats missing counts as zero', () {
    final s = RangeStats.fromJson({});
    expect((s.total, s.high, s.medium, s.low), (0, 0, 0, 0));
  });
}
