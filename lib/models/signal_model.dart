class DemoDevice {
  final String id;
  final String name;
  final bool isTarget;
  final bool isHidden;
  final List<int> history;
  final int rssi;
  final bool isPrimaryTarget;

  const DemoDevice({
    required this.id,
    required this.name,
    required this.isTarget,
    required this.isHidden,
    required this.history,
    required this.rssi,
    this.isPrimaryTarget = false,
  });

  DemoDevice copyWith({
    String? id,
    String? name,
    bool? isTarget,
    bool? isHidden,
    List<int>? history,
    int? rssi,
    bool? isPrimaryTarget,
  }) {
    return DemoDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      isTarget: isTarget ?? this.isTarget,
      isHidden: isHidden ?? this.isHidden,
      history: history ?? this.history,
      rssi: rssi ?? this.rssi,
      isPrimaryTarget: isPrimaryTarget ?? this.isPrimaryTarget,
    );
  }

  double get averageRssi {
    if (history.isEmpty) return rssi.toDouble();
    return history.reduce((a, b) => a + b) / history.length;
  }

  String get trend {
    if (history.length < 4) return 'stable';

    final midpoint = history.length ~/ 2;
    final firstHalf = history.take(midpoint).toList();
    final secondHalf = history.skip(midpoint).toList();
    final firstAverage = firstHalf.reduce((a, b) => a + b) / firstHalf.length;
    final secondAverage =
        secondHalf.reduce((a, b) => a + b) / secondHalf.length;
    final delta = secondAverage - firstAverage;

    if (delta > 2) return 'closer';
    if (delta < -2) return 'farther';
    return 'stable';
  }

  int get stabilityScore {
    if (history.length < 2) return 0;

    final deltas = <int>[];
    for (int index = 1; index < history.length; index++) {
      deltas.add((history[index] - history[index - 1]).abs());
    }

    final averageDelta = deltas.reduce((a, b) => a + b) / deltas.length;
    return (10 - averageDelta).clamp(1, 10).round();
  }

  String get stabilityLabel {
    final score = stabilityScore;
    if (score >= 8) return 'Very stable';
    if (score >= 6) return 'Stable';
    if (score >= 4) return 'Variable';
    return 'Noisy';
  }
}

class SignalListItem {
  final String id;
  final String name;
  final int rssi;
  final String trend;
  final int stability;
  final double distanceMeters;
  final String distanceBand;
  final String directionHint;
  final bool isTarget;
  final bool isPrimaryTarget;

  const SignalListItem({
    required this.id,
    required this.name,
    required this.rssi,
    required this.trend,
    required this.stability,
    required this.distanceMeters,
    required this.distanceBand,
    required this.directionHint,
    this.isTarget = false,
    this.isPrimaryTarget = false,
  });
}
