enum StatsRange {
  week('Weekly', 'this week', 7),
  month('Monthly', 'this month', 30),
  year('Yearly', 'this year', 365);

  const StatsRange(this.label, this.phrase, this.days);
  final String label;
  final String phrase;
  final int days;
}

enum StatsSource {
  both('All scans'),
  monitored('Live Monitoring'),
  manual('Manual scans');

  const StatsSource(this.label);
  final String label;
}

class RangeStats {
  const RangeStats({
    required this.total,
    required this.high,
    required this.medium,
    required this.low,
  });

  factory RangeStats.fromJson(Map<String, dynamic> json) {
    int count(String key) => (json[key] as num?)?.toInt() ?? 0;
    return RangeStats(
      total: count('total'),
      high: count('high'),
      medium: count('medium'),
      low: count('low'),
    );
  }

  final int total;
  final int high;
  final int medium;
  final int low;

  /// Percent of scans rated high risk.
  int get scamRate => total == 0 ? 0 : (high * 100 / total).round();
}
