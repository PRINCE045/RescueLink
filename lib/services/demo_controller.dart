import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/search_zone.dart';
import '../models/signal_model.dart';

class DemoController extends ChangeNotifier {
  static const Duration tickInterval = Duration(seconds: 2);
  static const int historyLimit = 10;

  final Random _random = Random(42);

  Timer? _timer;
  DateTime? _startedAt;
  bool _isRunning = false;
  String? _lockedDeviceId;
  bool _rescueTriggered = false;

  List<DemoDevice> _devices = const [];
  List<SearchZone> _zones = const [];
  double _confidence = 0;
  bool _soundDetected = false;
  String _stage = 'Scanning';
  String _instruction = 'Initializing demo mission.';
  String _missionStatus = 'SEARCHING';

  DemoController() {
    reset();
  }

  List<DemoDevice> get devices => _visibleDevices;
  List<SearchZone> get zones => _zones;
  double get confidence => _confidence;
  bool get soundDetected => _soundDetected;
  String get stage => _stage;
  String get instruction => _instruction;
  String get missionStatus => _missionStatus;
  bool get rescueTriggered => _rescueTriggered;
  bool get isRunning => _isRunning;
  String? get lockedDeviceId => _lockedDeviceId;

  DemoDevice? get primaryDevice {
    if (_visibleDevices.isEmpty) return null;
    final selected = _lockedDeviceId == null
        ? _visibleDevices
              .where((device) => device.isPrimaryTarget)
              .cast<DemoDevice?>()
              .firstWhere((device) => device != null, orElse: () => null)
        : _visibleDevices
              .where((device) => device.id == _lockedDeviceId)
              .cast<DemoDevice?>()
              .firstWhere((device) => device != null, orElse: () => null);
    return selected ?? _visibleDevices.first;
  }

  List<DemoDevice> get _visibleDevices =>
      _devices.where((device) => !device.isHidden).toList(growable: false);

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _startedAt ??= DateTime.now();
    _timer ??= Timer.periodic(tickInterval, (_) => _tick());
    _tick();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isRunning = false;
    notifyListeners();
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _startedAt = DateTime.now();
    _isRunning = false;
    _lockedDeviceId = null;
    _rescueTriggered = false;
    _confidence = 12;
    _soundDetected = false;
    _stage = 'Scanning';
    _instruction = 'Sweep the area. RescueLink is scanning for signals.';
    _missionStatus = 'SEARCHING';
    _zones = List.generate(
      25,
      (index) => SearchZone(x: index % 5, y: index ~/ 5),
    );
    _devices = [
      const DemoDevice(
        id: 'demo-a',
        name: 'Responder Beacon A',
        isTarget: true,
        isHidden: false,
        history: [-90],
        rssi: -90,
      ),
      const DemoDevice(
        id: 'demo-b',
        name: 'Utility Sensor B',
        isTarget: false,
        isHidden: false,
        history: [-80],
        rssi: -80,
      ),
      const DemoDevice(
        id: 'demo-c',
        name: 'Collapsed Node C',
        isTarget: false,
        isHidden: false,
        history: [-92],
        rssi: -92,
      ),
      const DemoDevice(
        id: 'demo-d',
        name: 'Noise Source D',
        isTarget: false,
        isHidden: false,
        history: [-88],
        rssi: -88,
      ),
      const DemoDevice(
        id: 'demo-e',
        name: 'Hidden Relay E',
        isTarget: false,
        isHidden: true,
        history: [-100],
        rssi: -100,
      ),
    ];
    _recalculateDerivedState();
    notifyListeners();
  }

  void lockTarget(String deviceId) {
    _lockedDeviceId = deviceId;
    _recalculateDerivedState();
    notifyListeners();
  }

  void unlockTarget() {
    _lockedDeviceId = null;
    _recalculateDerivedState();
    notifyListeners();
  }

  double get simulatedSoundLevel => _soundDetected
      ? 72 + (_confidence - 60).clamp(0, 20)
      : 18 + _confidence * 0.2;

  void _tick() {
    final startedAt = _startedAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(startedAt).inSeconds;
    final nextDevices = _devices
        .map((device) => _updateDevice(device, elapsed))
        .toList(growable: false);

    final strongestVisibleId = nextDevices
        .where((device) => !device.isHidden)
        .reduce((current, next) => current.rssi > next.rssi ? current : next)
        .id;

    _devices = nextDevices
        .map(
          (device) => device.copyWith(
            isPrimaryTarget:
                !device.isHidden &&
                (_lockedDeviceId != null
                    ? device.id == _lockedDeviceId
                    : device.id == strongestVisibleId),
          ),
        )
        .toList(growable: false);

    _recalculateDerivedState(elapsed: elapsed);
    notifyListeners();
  }

  DemoDevice _updateDevice(DemoDevice device, int elapsed) {
    final nextRssi = switch (device.id) {
      'demo-a' => _targetRssi(elapsed),
      'demo-b' => _mediumRssi(elapsed),
      'demo-c' => _weakUnstableRssi(elapsed),
      'demo-d' => _noiseRssi(elapsed),
      'demo-e' => _hiddenRssi(elapsed),
      _ => -100,
    };

    final nextHistory = [...device.history, nextRssi];
    if (nextHistory.length > historyLimit) {
      nextHistory.removeAt(0);
    }

    final revealHidden = device.id == 'demo-e' && elapsed >= 16;
    return device.copyWith(
      rssi: nextRssi,
      history: nextHistory,
      isHidden: revealHidden ? false : device.isHidden,
    );
  }

  int _targetRssi(int elapsed) {
    if (elapsed < 5) return -90 + (elapsed ~/ 2);
    if (elapsed < 10) return -84 + ((elapsed - 4) ~/ 2) * 4;
    if (elapsed < 15) return -72 + ((elapsed - 10) ~/ 2) * 5;
    if (elapsed < 20) return -60 + ((elapsed - 15) ~/ 2) * 3;
    return -50;
  }

  int _mediumRssi(int elapsed) {
    if (elapsed < 8) return -80 + (elapsed ~/ 4);
    if (elapsed < 16) return -78 + ((elapsed - 8) ~/ 4) * 4;
    return -66;
  }

  int _weakUnstableRssi(int elapsed) {
    final pattern = [-91, -95, -88, -94, -86, -93, -89, -96];
    return pattern[(elapsed ~/ 2) % pattern.length];
  }

  int _noiseRssi(int elapsed) {
    final pattern = [-89, -75, -92, -70, -95, -73, -90, -78];
    return pattern[(elapsed ~/ 2) % pattern.length];
  }

  int _hiddenRssi(int elapsed) {
    if (elapsed < 16) return -100;
    final pattern = [-83, -79, -81, -78];
    return pattern[(elapsed ~/ 2) % pattern.length];
  }

  void _recalculateDerivedState({int? elapsed}) {
    final seconds =
        elapsed ??
        DateTime.now().difference(_startedAt ?? DateTime.now()).inSeconds;
    final focus = primaryDevice;
    final avgRssi = focus?.averageRssi ?? -100;
    final stability = focus?.stabilityScore ?? 0;
    _soundDetected = seconds >= 15 || _confidence > 60;

    final baseConfidence = switch (seconds) {
      < 5 => 18.0,
      < 10 => 38.0,
      < 15 => 58.0,
      < 20 => 74.0,
      _ => 88.0,
    };

    final signalBoost = ((avgRssi + 100) * 0.45).clamp(0, 24).toDouble();
    final stabilityBoost = (stability * 1.8).clamp(0, 18).toDouble();
    final soundBoost = _soundDetected ? 12.0 : 0.0;

    _confidence =
        (baseConfidence +
                signalBoost * 0.35 +
                stabilityBoost * 0.25 +
                soundBoost)
            .clamp(0, 92)
            .toDouble();

    _stage = switch (seconds) {
      < 5 => 'Scanning',
      < 10 => 'Signal detected',
      < 15 => 'Signal improving',
      < 20 => 'Sound detected',
      _ => 'High probability survivor',
    };

    _missionStatus = _confidence > 75 && _soundDetected
        ? 'LOCKED'
        : _confidence > 40
        ? 'TRACKING'
        : 'SEARCHING';

    _instruction = switch (_stage) {
      'Scanning' => 'Sweep left to right and watch for the first stable signal.',
      'Signal detected' =>
        'A promising device is online. Hold direction and narrow the search lane.',
      'Signal improving' =>
        'Target signal is strengthening. Advance steadily toward the source.',
      'Sound detected' =>
        'Pause movement. Audio confirmation detected near the strongest device.',
      _ =>
        'High probability of survivor presence. Mark this zone and deploy rescue.',
    };

    _rescueTriggered = _confidence > 75 && _soundDetected;
    _updateZones(focus);
  }

  void _updateZones(DemoDevice? focus) {
    final targetZoneX = focus == null
        ? 2
        : ((100 + focus.rssi) ~/ 12).clamp(0, 4);
    final targetZoneY = focus == null
        ? 2
        : (focus.stabilityScore ~/ 2).clamp(0, 4);

    _zones = _zones
        .map((zone) {
          final distance =
              (zone.x - targetZoneX).abs() + (zone.y - targetZoneY).abs();
          final zoneConfidence =
              (_confidence - distance * 14 + _random.nextInt(4))
                  .clamp(5, 100)
                  .toDouble();
          return SearchZone(
            x: zone.x,
            y: zone.y,
            confidence: zoneConfidence,
            visited: zone.x == targetZoneX && zone.y == targetZoneY,
          );
        })
        .toList(growable: false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
