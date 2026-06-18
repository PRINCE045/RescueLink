import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math' as math;

class BluetoothService {
  final Map<String, List<int>> rssiHistory = {};
  String? lastSeenDeviceId;
  static const int smoothingWindow = 5;

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  Stream<BluetoothAdapterState> get adapterState =>
      FlutterBluePlus.adapterState;

  Future<BluetoothAdapterState> getAdapterState() async {
    return await FlutterBluePlus.adapterState.first;
  }

  Future<bool> ensureBluetoothReady() async {
    final state = await getAdapterState();
    return state == BluetoothAdapterState.on;
  }

  Future<bool> ensureScanPermissions() async {
    final permissions = <Permission>[
      Permission.location,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ];

    final result = await permissions.request();
    final hasAllPermissions = result.values.every((status) => status.isGranted);
    final locationServiceEnabled =
        await Permission.location.serviceStatus.isEnabled;

    debugPrint('BLE permissions granted: $hasAllPermissions');
    debugPrint('Location service enabled: $locationServiceEnabled');

    return hasAllPermissions && locationServiceEnabled;
  }

  Future<void> triggerScan() async {
    final ready = await ensureBluetoothReady();
    if (!ready) {
      debugPrint('Bluetooth is off. Scan aborted.');
      return;
    }

    final hasPermissions = await ensureScanPermissions();
    if (!hasPermissions) {
      debugPrint('Missing Bluetooth/location permissions. Scan aborted.');
      return;
    }

    if (FlutterBluePlus.isScanningNow) {
      debugPrint('Scan already in progress.');
      return;
    }

    debugPrint('SCAN STARTED');
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
  }

  void updateRSSI(String deviceId, int rssi) {
    lastSeenDeviceId = deviceId;
    rssiHistory.putIfAbsent(deviceId, () => []);
    rssiHistory[deviceId]!.add(rssi);

    if (rssiHistory[deviceId]!.length > 20) {
      rssiHistory[deviceId]!.removeAt(0);
    }
  }

  double getAverage(List<int> values) {
    if (values.isEmpty) return -100;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double getAverageRssi(String? deviceId) {
    if (deviceId == null) return -100;
    final list = rssiHistory[deviceId];
    if (list == null || list.isEmpty) return -100;
    return getAverage(list);
  }

  int getLatestRssi(String? deviceId) {
    if (deviceId == null) return -100;
    final list = rssiHistory[deviceId];
    if (list == null || list.isEmpty) return -100;
    return list.last;
  }

  double getSmoothedRssi(String? deviceId) {
    if (deviceId == null) return -100;
    final list = rssiHistory[deviceId];
    if (list == null || list.isEmpty) return -100;
    final recent = list.length <= smoothingWindow
        ? list
        : list.sublist(list.length - smoothingWindow);
    return getAverage(recent);
  }

  double calculateVariance(String? deviceId) {
    if (deviceId == null) return double.infinity;
    final list = rssiHistory[deviceId];
    if (list == null || list.length < 2) return double.infinity;

    final mean = getAverage(list);
    final squaredDiffs = list
        .map((value) => (value - mean) * (value - mean))
        .toList();
    return squaredDiffs.reduce((a, b) => a + b) / squaredDiffs.length;
  }

  String getTrend(String deviceId) {
    final list = rssiHistory[deviceId];
    if (list == null || list.length < 5) return 'unknown';

    final firstAvg = getAverage(list.take(5).toList());
    final lastAvg = getAverage(list.skip(list.length - 5).toList());

    if (lastAvg > firstAvg) return 'closer';
    if (lastAvg < firstAvg) return 'farther';
    return 'stable';
  }

  double estimateDistanceMeters(
    double rssi, {
    int txPower = -59,
    double environmentFactor = 2.0,
  }) {
    final exponent = (txPower - rssi) / (10 * environmentFactor);
    return math.pow(10, exponent).toDouble();
  }

  String getDistanceBand(double rssi) {
    final distance = estimateDistanceMeters(rssi);
    if (distance <= 2) return 'Near';
    if (distance <= 8) return 'Medium';
    return 'Far';
  }

  String getDirectionHint(String trend) {
    switch (trend) {
      case 'closer':
        return 'Forward';
      case 'farther':
        return 'Backtrack';
      case 'stable':
        return 'Sweep';
      default:
        return 'Learning';
    }
  }

  String getDirectionArrow(String trend) {
    switch (trend) {
      case 'closer':
        return '↑';
      case 'farther':
        return '↓';
      case 'stable':
        return '↔';
      default:
        return '•';
    }
  }

  int getSignalStability(String? deviceId) {
    if (deviceId == null) return 0;

    final list = rssiHistory[deviceId];
    if (list == null || list.length < 2) return 0;

    final deltas = <int>[];
    for (int i = 1; i < list.length; i++) {
      deltas.add((list[i] - list[i - 1]).abs());
    }

    final averageDelta = deltas.reduce((a, b) => a + b) / deltas.length;
    final stability = (10 - averageDelta).clamp(0, 10);
    return stability.round();
  }

  String getReliabilityLabel(String? deviceId) {
    final variance = calculateVariance(deviceId);
    if (variance == double.infinity) return 'Unknown';
    if (variance < 6) return 'Reliable';
    if (variance < 18) return 'Moderate';
    return 'Weak signal';
  }

  Future<void> stopScan() async {
    if (FlutterBluePlus.isScanningNow) {
      await FlutterBluePlus.stopScan();
    }
  }
}
