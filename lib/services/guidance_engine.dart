class GuidanceEngine {
  String generateInstruction({
    required String trend,
    required double confidence,
    required bool soundDetected,
  }) {
    if (confidence > 75 && soundDetected) {
      return 'Strong probability of survivor nearby. Focus search here.';
    }

    if (trend == 'closer') {
      return 'Continue moving forward.';
    }

    if (trend == 'farther') {
      return 'Signal weakening, change direction.';
    }

    if (soundDetected) {
      return 'Sound detected. Pause and scan carefully.';
    }

    return 'Scan area slowly.';
  }

  String getStage(double confidence, bool soundDetected) {
    if (confidence < 30) return 'Signal detected';
    if (confidence < 60) return 'Signal improving';
    if (confidence >= 60 && !soundDetected) return 'Possible presence';
    if (confidence >= 70 && soundDetected) return 'High probability survivor';
    return 'Scanning';
  }
}
