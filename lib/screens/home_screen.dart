import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart'
    show BluetoothAdapterState, ScanResult;

import '../main.dart';
import '../models/search_zone.dart';
import '../models/signal_model.dart';
import '../services/audio_service.dart';
import '../services/bluetooth_service.dart';
import '../services/decision_engine.dart';
import '../services/demo_controller.dart';
import '../services/guidance_engine.dart';
import './heatmap_screen.dart';
import './radar_screen.dart';
import './emergency_broadcast_screen.dart';
import './rescue_alert_screen.dart';
import './signal_list_screen.dart';
import './sound_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final decisionEngine = DecisionEngine();
  final audioService = AudioService();
  final bluetoothService = BluetoothService();
  final guidanceEngine = GuidanceEngine();
  final demoController = DemoController();

  late List<SearchZone> zones;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  Timer? _sensorTimer;
  Timer? _uiTimer;
  Timer? _glowTimer;

  bool _isRefreshing = false;
  bool _isScanning = false;
  bool _isMonitoringStarted = false;
  bool _isRescueScreenOpen = false;
  bool _scoreBoosting = false;
  bool _demoModeEnabled = isDemoMode;

  String deviceName = 'No device';
  String? currentDeviceId;
  int avgRssi = -100;
  String trend = 'unknown';
  int stability = 0;
  double soundLevel = 0.0;
  double score = 0.0;
  double _previousScore = 0.0;
  String suggestion = 'Start scan';
  String instruction = 'Tap Start Scan to begin search.';
  String stage = 'Idle';
  bool soundDetected = false;
  SearchZone? bestZone;
  String? lockedDeviceId;
  int signalsDetected = 0;
  String statusMessage = 'Waiting to scan';
  String previousTrend = '';
  String scanStatus = 'Bluetooth idle';
  String reliability = 'Unknown';
  List<SignalListItem> detectedSignals = const [];

  @override
  void initState() {
    super.initState();
    _initializeZones();
    demoController.addListener(_handleDemoUpdate);
    if (_demoModeEnabled) {
      demoController.start();
      _applyDemoState();
    } else {
      unawaited(_refreshComputedState());
    }
  }

  @override
  void dispose() {
    demoController.removeListener(_handleDemoUpdate);
    demoController.dispose();
    _scanSubscription?.cancel();
    _sensorTimer?.cancel();
    _uiTimer?.cancel();
    _glowTimer?.cancel();
    unawaited(bluetoothService.stopScan());
    unawaited(audioService.stopListening());
    super.dispose();
  }

  void _initializeZones() {
    zones = [];
    for (int i = 0; i < 5; i++) {
      for (int j = 0; j < 5; j++) {
        zones.add(SearchZone(x: i, y: j));
      }
    }
  }

  void _handleDemoUpdate() {
    if (!_demoModeEnabled || !mounted) return;
    setState(_applyDemoState);
    _handleRescueTrigger();
  }

  void _applyDemoState() {
    final visibleDevices = [...demoController.devices]
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    final primary = demoController.primaryDevice;

    detectedSignals = visibleDevices
        .map(
          (device) => SignalListItem(
            id: device.id,
            name: device.name,
            rssi: device.rssi,
            trend: device.trend,
            stability: device.stabilityScore,
            distanceMeters: decisionEngine.estimateDistance(
              device.averageRssi.round(),
            ),
            distanceBand: bluetoothService.getDistanceBand(device.averageRssi),
            directionHint: bluetoothService.getDirectionHint(device.trend),
            isTarget: device.isTarget,
            isPrimaryTarget: device.isPrimaryTarget,
          ),
        )
        .toList(growable: false);

    currentDeviceId = primary?.id;
    deviceName = primary?.name ?? 'No device';
    avgRssi = primary?.averageRssi.round() ?? -100;
    trend = primary?.trend ?? 'unknown';
    stability = primary?.stabilityScore ?? 0;
    reliability = primary?.stabilityLabel ?? 'Unknown';
    soundLevel = demoController.simulatedSoundLevel;
    soundDetected = demoController.soundDetected;
    score = demoController.confidence;
    suggestion = getSuggestion(trend);
    instruction = demoController.instruction;
    stage = demoController.stage;
    scanStatus = demoController.isRunning
        ? 'Demo timeline active'
        : 'Demo ready. Press Start Demo.';
    statusMessage = stage;
    signalsDetected = detectedSignals.length;
    zones = [...demoController.zones];
    bestZone = _getBestZone();
    lockedDeviceId = demoController.lockedDeviceId;
  }

  Future<void> _setDemoMode(bool enabled) async {
    setState(() {
      _demoModeEnabled = enabled;
      isDemoMode = enabled;
      lockedDeviceId = null;
      currentDeviceId = null;
      _isScanning = false;
      _previousScore = 0;
    });

    if (enabled) {
      await _stopRealMonitoring();
      demoController.reset();
      demoController.start();
      if (mounted) {
        setState(_applyDemoState);
      }
      return;
    }

    demoController.stop();
    _resetRealModeUi();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _stopRealMonitoring() async {
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    _sensorTimer?.cancel();
    _sensorTimer = null;
    _uiTimer?.cancel();
    _uiTimer = null;
    _isMonitoringStarted = false;
    await bluetoothService.stopScan();
    await audioService.stopListening();
  }

  void _resetRealModeUi() {
    _initializeZones();
    deviceName = 'No device';
    currentDeviceId = null;
    avgRssi = -100;
    trend = 'unknown';
    stability = 0;
    soundLevel = 0;
    score = 0;
    suggestion = 'Start scan';
    instruction = 'Tap Start Scan to begin search.';
    stage = 'Idle';
    soundDetected = false;
    bestZone = null;
    signalsDetected = 0;
    statusMessage = 'Waiting to scan';
    previousTrend = '';
    scanStatus = 'Bluetooth idle';
    reliability = 'Unknown';
    detectedSignals = const [];
  }

  void _startMonitoring() {
    if (_isMonitoringStarted || _demoModeEnabled) return;
    _isMonitoringStarted = true;

    _scanSubscription = bluetoothService.scanResults.listen((results) {
      if (results.isEmpty) {
        detectedSignals = const [];
        signalsDetected = 0;
        deviceName = 'No device';
        currentDeviceId = null;
        avgRssi = -100;
        trend = 'unknown';
        stability = 0;
        reliability = 'Unknown';
        return;
      }

      for (final result in results) {
        final deviceId = result.device.remoteId.str;
        final deviceName = _displayNameForResult(result);
        debugPrint(
          'FOUND DEVICE: $deviceName ($deviceId) RSSI: ${result.rssi}',
        );
        bluetoothService.updateRSSI(deviceId, result.rssi);
      }

      final nextSignals = results.map((result) {
        final deviceId = result.device.remoteId.str;
        final currentTrend = bluetoothService.getTrend(deviceId);
        final smoothedRssi = bluetoothService.getSmoothedRssi(deviceId);
        return SignalListItem(
          id: deviceId,
          name: _displayNameForResult(result),
          rssi: smoothedRssi.round(),
          trend: currentTrend,
          stability: bluetoothService.getSignalStability(deviceId),
          distanceMeters: bluetoothService.estimateDistanceMeters(smoothedRssi),
          distanceBand: bluetoothService.getDistanceBand(smoothedRssi),
                directionHint: bluetoothService.getDirectionHint(currentTrend),
          isPrimaryTarget: lockedDeviceId != null
              ? deviceId == lockedDeviceId
              : false,
        );
      }).toList()..sort((a, b) => b.rssi.compareTo(a.rssi));

      final selectedSignal = lockedDeviceId != null
          ? results
                .where((r) => r.device.remoteId.str == lockedDeviceId)
                .toList()
          : const <ScanResult>[];

      final strongestSignal = selectedSignal.isNotEmpty
          ? selectedSignal.first
          : results.reduce(
              (current, next) => current.rssi >= next.rssi ? current : next,
            );

      final nextDeviceId = strongestSignal.device.remoteId.str;
      if (mounted) {
        setState(() {
          detectedSignals = nextSignals;
          currentDeviceId = nextDeviceId;
          deviceName = _displayNameForResult(strongestSignal);
          avgRssi = bluetoothService.getSmoothedRssi(nextDeviceId).round();
          trend = bluetoothService.getTrend(nextDeviceId);
          stability = bluetoothService.getSignalStability(nextDeviceId);
          reliability = bluetoothService.getReliabilityLabel(nextDeviceId);
          signalsDetected = nextSignals.length;
          scanStatus = 'Tracking ${nextSignals.length} signal(s)';
        });
      }
    });

    unawaited(audioService.startListening());

    _sensorTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      await bluetoothService.triggerScan();
      await _collectSensorData();
    });

    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || _isRefreshing) return;

      _isRefreshing = true;
      try {
        await _refreshComputedState();
        if (mounted) {
          setState(() {});
        }
      } finally {
        _isRefreshing = false;
      }
    });
  }

  Future<void> _handleStartScan() async {
    if (_demoModeEnabled) {
      demoController.start();
      setState(_applyDemoState);
      return;
    }

    if (_isScanning) return;

    setState(() {
      _isScanning = true;
      statusMessage = 'Scanning...';
      instruction = 'Searching for nearby signals...';
      stage = 'Scanning';
      scanStatus = 'Preparing Bluetooth scan';
    });

    final state = await bluetoothService.getAdapterState();
    if (state != BluetoothAdapterState.on) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        scanStatus = 'Bluetooth is off';
        statusMessage = 'Bluetooth unavailable';
        instruction = 'Turn on Bluetooth, then start scan again.';
        stage = 'Bluetooth Off';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Turn on Bluetooth to scan')),
      );
      return;
    }

    final hasPermissions = await bluetoothService.ensureScanPermissions();
    if (!hasPermissions) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        scanStatus = 'Permissions or location unavailable';
        statusMessage = 'Bluetooth scan blocked';
        instruction =
            'Allow Location, Nearby Devices, and Bluetooth permissions, then turn on location services.';
        stage = 'Permission Required';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enable Location, Bluetooth, and Nearby Devices permissions to scan',
          ),
        ),
      );
      return;
    }

    _startMonitoring();
    await bluetoothService.triggerScan();
    await _collectSensorData();
    await _refreshComputedState();

    if (!mounted) return;

    setState(() {
      scanStatus = signalsDetected > 0
          ? 'Receiving live scan data'
          : 'No signals found yet';
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Scan started')));

    Future<void>.delayed(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
      });
    });
  }

  Future<void> _collectSensorData() async {
    final filteredSoundScore = await audioService.getFilteredSoundScore();
    final strongSignalDetected = avgRssi > -60;
    final simulatedSoundLevel = strongSignalDetected ? 72.0 : 0.0;
    soundLevel = math.max(
      (filteredSoundScore * 100).clamp(0.0, 100.0),
      simulatedSoundLevel,
    );
    soundDetected =
        audioService.repeatedPatternDetected() || strongSignalDetected;
    stability = bluetoothService.getSignalStability(
      lockedDeviceId ?? currentDeviceId ?? bluetoothService.lastSeenDeviceId,
    );
    reliability = bluetoothService.getReliabilityLabel(
      lockedDeviceId ?? currentDeviceId ?? bluetoothService.lastSeenDeviceId,
    );
  }

  Future<void> _refreshComputedState() async {
    if (_demoModeEnabled) {
      _applyDemoState();
      return;
    }

    if (signalsDetected == 0) {
      score = 0.0;
      suggestion = 'Move closer to a transmitting device';
      instruction = _isMonitoringStarted
          ? 'No signal source detected yet. Move and scan again.'
          : 'Tap Start Scan to begin search.';
      stage = _isMonitoringStarted ? 'No Signal' : 'Idle';
      statusMessage = _generateStatusMessage();
      previousTrend = trend;
      return;
    }

    suggestion = getSuggestion(trend);
    score = decisionEngine.calculateScore(avgRssi, soundLevel, stability);
    stage = guidanceEngine.getStage(score, soundDetected);
    instruction = guidanceEngine.generateInstruction(
      trend: trend,
      confidence: score,
      soundDetected: soundDetected,
    );
    statusMessage = _generateStatusMessage();

    if (score > _previousScore + 2) {
      HapticFeedback.lightImpact();
      await audioService.playBeep(frequency: 1700);
      _triggerConfidenceGlow();
    }

    if (previousTrend != trend && trend == 'closer') {
      await audioService.playFastBeep();
    } else if (previousTrend != trend && trend == 'farther') {
      await audioService.playBeep();
    }

    _previousScore = score;
    previousTrend = trend;

    final zoneX = avgRssi.abs() % 5;
    final zoneY = soundLevel.toInt() % 5;
    _updateZone(zoneX, zoneY, score);
    bestZone = _getBestZone();
    _handleRescueTrigger();
  }

  void _triggerConfidenceGlow() {
    if (!mounted) return;
    _glowTimer?.cancel();
    setState(() {
      _scoreBoosting = true;
    });
    _glowTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _scoreBoosting = false;
      });
    });
  }

  void _updateZone(int x, int y, double nextScore) {
    try {
      final zone = zones.firstWhere((z) => z.x == x && z.y == y);
      zone.confidence = nextScore;
      zone.visited = true;
    } catch (_) {
      // No-op for sample data.
    }
  }

  SearchZone? _getBestZone() {
    final sorted = [...zones];
    sorted.sort((a, b) => b.confidence.compareTo(a.confidence));
    return sorted.isNotEmpty ? sorted.first : null;
  }

  String _generateStatusMessage() {
    if (!_isMonitoringStarted) return 'Waiting to scan';
    if (_isScanning) return 'Scanning...';
    if (signalsDetected == 0) return 'No signal source found';
    if (soundDetected && score > 70) return 'High probability survivor';
    if (soundDetected && score > 50) return 'Sound patterns detected';
    if (score > 60) return 'Possible presence';
    if (score > 40) return 'Signal improving';
    return 'Signal detected';
  }

  String get _missionStatus {
    if (_demoModeEnabled) return demoController.missionStatus;
    if (!_isMonitoringStarted) return 'SEARCHING';
    if (signalsDetected == 0) return 'SEARCHING';
    if (soundDetected && score > 75) return 'LOCKED';
    if (score > 35) return 'TRACKING';
    return 'SEARCHING';
  }

  void _handleRescueTrigger() {
    if (!(score > 75 && soundDetected) || _isRescueScreenOpen) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_showRescueMode());
      }
    });
  }

  Future<void> _showRescueMode() async {
    if (_isRescueScreenOpen) return;

    _isRescueScreenOpen = true;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RescueAlertScreen(
          confidence: score.toStringAsFixed(1),
          zoneX: bestZone?.x ?? 0,
          zoneY: bestZone?.y ?? 0,
          instruction: instruction,
        ),
      ),
    );
    _isRescueScreenOpen = false;
  }

  String getSuggestion(String nextTrend) {
    if (nextTrend == 'closer') return 'Move forward';
    if (nextTrend == 'farther') return 'Change direction';
    return 'Scan around';
  }

  String _displayNameForResult(ScanResult result) {
    final localName = result.advertisementData.advName;
    if (localName.isNotEmpty) return localName;

    final platformName = result.device.platformName;
    if (platformName.isNotEmpty) return platformName;

    return result.device.remoteId.str;
  }

  Color getColor(double value) {
    if (value > 70) return Colors.red;
    if (value > 40) return Colors.orange;
    return Colors.green;
  }

  String get scoreLabel => '${score.toStringAsFixed(1)}%';

  Future<void> _openSignalList() async {
    final selectedDevice = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => SignalListScreen(
          signals: detectedSignals,
          lockedDeviceId: lockedDeviceId,
        ),
      ),
    );

    if (!mounted || selectedDevice == null) return;

    if (_demoModeEnabled) {
      demoController.lockTarget(selectedDevice);
    } else {
      setState(() {
        lockedDeviceId = selectedDevice;
      });
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Device locked for tracking')));
  }

  Future<void> _openRadar() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RadarScreen(
          devices: detectedSignals,
          targetDeviceId: lockedDeviceId ?? currentDeviceId,
          bluetoothService: bluetoothService,
        ),
      ),
    );
  }

  Future<void> _openHeatmap() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HeatmapScreen(confidence: score, zones: zones),
      ),
    );
  }

  Future<void> _openSoundScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SoundScreen(
          soundDetected: soundDetected,
          soundLevel: soundLevel,
          stage: stage,
        ),
      ),
    );
  }

  void _showInfoSheet({required String title, required List<String> details}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                ...details.map(
                  (detail) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(detail),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopControls() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DEMO MODE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Deterministic multi-device timeline for presentations.',
                    ),
                  ],
                ),
              ),
              Switch(value: _demoModeEnabled, onChanged: _setDemoMode),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _handleStartScan,
                  icon: Icon(
                    _demoModeEnabled ? Icons.play_circle : Icons.play_arrow,
                  ),
                  label: Text(_demoModeEnabled ? 'Start Demo' : 'Start Scan'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _demoModeEnabled
                      ? () {
                          demoController.reset();
                          demoController.start();
                        }
                      : () async {
                          setState(() {
                            _isScanning = true;
                            scanStatus = 'Refreshing scan';
                          });
                          await bluetoothService.triggerScan();
                          await _collectSensorData();
                          await _refreshComputedState();
                          if (mounted) {
                            setState(() {
                              _isScanning = false;
                            });
                          }
                        },
                  icon: const Icon(Icons.restart_alt),
                  label: Text(
                    _demoModeEnabled ? 'Reset Demo' : 'Refresh Search',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMissionBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF102542), Color(0xFF1C4E80)],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_circle_outlined, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MISSION STATUS',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _missionStatus,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            children: [
              Icon(icon, color: Colors.white70, size: 26),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTappableCard({
    required Widget child,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: child,
      ),
    );
  }

  Widget _buildLiveStatusPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'LIVE STATUS',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            scanStatus,
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatusTile(
                icon: Icons.sensors,
                label: 'Signals',
                value: '$signalsDetected detected',
                onTap: _openSignalList,
              ),
              const SizedBox(width: 8),
              _buildStatusTile(
                icon: Icons.volume_up_outlined,
                label: 'Sound',
                value: soundDetected ? 'Detected' : 'Listening...',
                onTap: _openSoundScreen,
              ),
              const SizedBox(width: 8),
              _buildStatusTile(
                icon: Icons.radar_outlined,
                label: 'Radar',
                value: signalsDetected == 0 ? 'No target' : 'Open view',
                onTap: _openRadar,
              ),
            ],
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              _showInfoSheet(
                title: 'Live Summary',
                details: [
                  statusMessage,
                  'Current instruction: $instruction',
                  'Suggested move: $suggestion',
                ],
              );
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.psychology_alt_outlined,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      statusMessage,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white70),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfidenceCard() {
    final signalContribution = signalsDetected == 0
        ? 0.0
        : (((100 + avgRssi) / 100) * 50).clamp(0, 50);
    final soundContribution = signalsDetected == 0
        ? 0.0
        : ((soundLevel / 100) * 30).clamp(0, 30);
    final stabilityContribution = signalsDetected == 0
        ? 0.0
        : ((stability / 10) * 20).clamp(0, 20);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: _scoreBoosting
            ? [
                BoxShadow(
                  color: getColor(score).withValues(alpha: 0.35),
                  blurRadius: 26,
                  spreadRadius: 4,
                ),
              ]
            : const [],
      ),
      child: _buildTappableCard(
        onTap: () {
          _showInfoSheet(
            title: 'Confidence Breakdown',
            details: [
              'Total confidence: $scoreLabel',
              'Signal score: ${signalContribution.toStringAsFixed(1)}/50',
              'Sound score: ${soundContribution.toStringAsFixed(1)}/30',
              'Stability score: ${stabilityContribution.toStringAsFixed(1)}/20',
            ],
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: getColor(score).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: getColor(score), width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CONFIDENCE SCORE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                scoreLabel,
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (score / 100).clamp(0.0, 1.0),
                  minHeight: 10,
                  backgroundColor: Colors.black12,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tap for score breakdown',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                  TextButton(
                    onPressed: _openHeatmap,
                    child: const Text('Heatmap'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInstructionCard() {
    return _buildTappableCard(
      onTap: () {
        _showInfoSheet(
          title: 'Instruction',
          details: [
            instruction,
            'Suggested move: $suggestion',
            'Stage: $stage',
          ],
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'INSTRUCTION',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              instruction,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap for more detail',
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniCard({
    required String title,
    required String value,
    required Color color,
    required VoidCallback onTap,
  }) {
    return _buildTappableCard(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trendLabel = trend == 'closer'
        ? 'Getting Closer'
        : trend == 'farther'
        ? 'Getting Farther'
        : trend == 'stable'
        ? 'Stable'
        : 'Unknown';

    return Scaffold(
      appBar: AppBar(
        title: const Text('RescueLink Home'),
        actions: [
          if (lockedDeviceId != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Chip(
                  avatar: const Icon(Icons.gps_fixed, size: 18),
                  label: const Text('Locked'),
                  backgroundColor: Colors.orange.shade100,
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopControls(),
              const SizedBox(height: 16),
              _buildMissionBanner(),
              const SizedBox(height: 16),
              _buildLiveStatusPanel(),
              const SizedBox(height: 20),
              if (_isScanning)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                      SizedBox(width: 12),
                      Text('Scanning for nearby signals...'),
                    ],
                  ),
                ),
              _buildConfidenceCard(),
              const SizedBox(height: 24),
              _buildInstructionCard(),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _buildMiniCard(
                      title: 'TREND',
                      value: trendLabel,
                      color: Colors.blue,
                      onTap: () {
                        _showInfoSheet(
                          title: 'Trend',
                          details: [
                            'Current trend: $trendLabel',
                            'Average RSSI: $avgRssi',
                            'Stability: $stability/10',
                            'Reliability: $reliability',
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMiniCard(
                      title: 'RELIABILITY',
                      value: reliability,
                      color: Colors.purple,
                      onTap: () {
                        _showInfoSheet(
                          title: 'Signal Reliability',
                          details: [
                            'Current stage: $stage',
                            'Reliability: $reliability',
                            'Status: $statusMessage',
                            'Best zone: (${bestZone?.x ?? 0}, ${bestZone?.y ?? 0})',
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const EmergencyBroadcastScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.campaign_outlined),
                label: const Text('Emergency Broadcast Mode'),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: detectedSignals.isEmpty && currentDeviceId == null
                    ? null
                    : () {
                        if (_demoModeEnabled) {
                          if (lockedDeviceId == null &&
                              currentDeviceId != null) {
                            demoController.lockTarget(currentDeviceId!);
                          } else {
                            demoController.unlockTarget();
                          }
                          setState(_applyDemoState);
                        } else {
                          final nextLockedState = lockedDeviceId == null
                              ? currentDeviceId
                              : null;
                          setState(() {
                            lockedDeviceId = nextLockedState;
                          });
                        }

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              lockedDeviceId != null
                                  ? 'Target locked'
                                  : 'Target unlocked',
                            ),
                          ),
                        );
                      },
                icon: _isScanning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Icon(
                        lockedDeviceId != null ? Icons.lock : Icons.lock_open,
                      ),
                label: Text(
                  lockedDeviceId != null ? 'Tracking Target' : 'Lock Target',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
