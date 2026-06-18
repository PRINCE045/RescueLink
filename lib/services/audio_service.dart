import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

class AudioService {
  final AudioRecorder recorder = AudioRecorder();
  final List<double> amplitudeHistory = [];
  Stream<Uint8List>? _recordStream;

  Future<void> startListening() async {
    if (await recorder.isRecording()) {
      return;
    }

    final hasPermission = await recorder.hasPermission();
    if (!hasPermission) {
      return;
    }

    _recordStream ??= await recorder.startStream(const RecordConfig());
  }

  Future<void> stopListening() async {
    if (await recorder.isRecording()) {
      await recorder.stop();
    }
    _recordStream = null;
    await recorder.dispose();
  }

  Future<double> getAmplitude() async {
    final amplitude = await recorder.getAmplitude();
    final current = amplitude.current.toDouble();
    _addAmplitude(current);
    return current;
  }

  void _addAmplitude(double amplitude) {
    amplitudeHistory.add(amplitude);
    if (amplitudeHistory.length > 20) {
      amplitudeHistory.removeAt(0);
    }
  }

  bool repeatedPatternDetected({double threshold = 0.5}) {
    if (amplitudeHistory.length < 5) return false;

    final recent = amplitudeHistory.sublist(amplitudeHistory.length - 5);
    return recent.every((value) => value > threshold);
  }

  Future<double> getFilteredSoundScore({double threshold = 0.5}) async {
    final amplitude = await getAmplitude();
    final baseScore = amplitude / 100;

    if (amplitude > threshold &&
        repeatedPatternDetected(threshold: threshold)) {
      return (baseScore + 0.2).clamp(0.0, 1.0);
    }

    return baseScore.clamp(0.0, 1.0);
  }

  Future<void> detectPatterns({double threshold = 0.5}) async {
    final amplitude = await getAmplitude();
    if (amplitude > threshold &&
        repeatedPatternDetected(threshold: threshold)) {
      debugPrint('Possible sound detected');
    }
  }

  Future<void> playAlertSound() async {
    // Simulate alert sound by printing and delaying
    // In production: use flutter_sound or similar package
    debugPrint('ALERT SOUND PLAYING');
    await Future.delayed(const Duration(seconds: 2));
    debugPrint('Alert sound finished');
  }

  Future<void> playBeep({int frequency = 1000}) async {
    // Simulate beep sound
    // In production: use flutter_sound or similar package
    debugPrint('BEEP (${frequency}Hz)');
    await Future.delayed(const Duration(milliseconds: 100));
  }

  Future<void> playFastBeep() async {
    // Play rapid beeps when getting closer
    for (int i = 0; i < 3; i++) {
      await playBeep(frequency: 1500);
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }
}
