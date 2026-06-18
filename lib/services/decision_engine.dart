import 'dart:math';

import 'package:flutter/foundation.dart';

class DecisionEngine {
  double estimateDistance(int rssi) {
    const txPower = -59;
    const environmentFactor = 2.4;
    return pow(10, (txPower - rssi) / (10 * environmentFactor)).toDouble();
  }

  double calculateScore(int avgRssi, double soundLevel, int stability) {
    double signalScore = (100 + avgRssi) / 100;
    double soundScore = soundLevel / 100;
    double stabilityScore = stability / 10;

    return (signalScore * 0.5 + soundScore * 0.3 + stabilityScore * 0.2) * 100;
  }

  void outputConfidence(int avgRssi, double soundLevel, int stability) {
    double score = calculateScore(avgRssi, soundLevel, stability);
    debugPrint('Confidence: ${score.toStringAsFixed(2)}%');
  }
}
