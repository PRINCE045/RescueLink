import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/signal_model.dart';
import '../services/bluetooth_service.dart';

class RadarScreen extends StatefulWidget {
  final List<SignalListItem> devices;
  final String? targetDeviceId;
  final BluetoothService bluetoothService;

  const RadarScreen({
    super.key,
    required this.devices,
    required this.targetDeviceId,
    required this.bluetoothService,
  });

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _samplingTimer;
  Offset _currentPoint = const Offset(0.5, 0.82);
  double _smoothedRssi = -100;
  double _distanceMeters = 99;
  String _distanceBand = 'Far';
  String _trend = 'unknown';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _refreshLiveTarget();
    _samplingTimer = Timer.periodic(
      const Duration(milliseconds: 700),
      (_) => _refreshLiveTarget(),
    );
  }

  @override
  void dispose() {
    _samplingTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _refreshLiveTarget() {
    final targetId = widget.targetDeviceId;
    if (targetId == null) return;

    final smoothedRssi = widget.bluetoothService.getSmoothedRssi(targetId);
    final trend = widget.bluetoothService.getTrend(targetId);
    final distanceMeters = widget.bluetoothService.estimateDistanceMeters(
      smoothedRssi,
    );
    final distanceBand = widget.bluetoothService.getDistanceBand(smoothedRssi);

    final normalizedDistance = (distanceMeters / 12).clamp(0.12, 0.9);
    final targetOffset = Offset(0.5, normalizedDistance.toDouble());

    if (!mounted) return;
    setState(() {
      _smoothedRssi = smoothedRssi;
      _trend = trend;
      _distanceMeters = distanceMeters;
      _distanceBand = distanceBand;
      _currentPoint = Offset(
        _currentPoint.dx + (targetOffset.dx - _currentPoint.dx) * 0.2,
        _currentPoint.dy + (targetOffset.dy - _currentPoint.dy) * 0.2,
      );
    });
  }

  Color _bandColor(String band) {
    switch (band) {
      case 'Near':
        return const Color(0xFFFF6B6B);
      case 'Medium':
        return const Color(0xFFFFB020);
      default:
        return const Color(0xFF7CC7FF);
    }
  }

  IconData _trendIcon(String trend) {
    switch (trend) {
      case 'closer':
        return Icons.arrow_upward_rounded;
      case 'farther':
        return Icons.arrow_downward_rounded;
      case 'stable':
        return Icons.remove_rounded;
      default:
        return Icons.radio_button_unchecked_rounded;
    }
  }

  String _movementText(String trend) {
    switch (trend) {
      case 'closer':
        return 'Signal improved after movement. Keep moving this way.';
      case 'farther':
        return 'Signal dropped after movement. Turn and rescan.';
      case 'stable':
        return 'Signal is flat. Sweep left and right for a better angle.';
      default:
        return 'Tracker is learning from your motion.';
    }
  }

  double _ringFactor(String band) {
    switch (band) {
      case 'Near':
        return 0.22;
      case 'Medium':
        return 0.48;
      default:
        return 0.78;
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseTarget = widget.devices.firstWhere(
      (device) => device.id == widget.targetDeviceId,
      orElse: () => widget.devices.isEmpty
          ? const SignalListItem(
              id: 'none',
              name: 'No target',
              rssi: -100,
              trend: 'stable',
              stability: 0,
              distanceMeters: 0,
              distanceBand: 'Far',
              directionHint: 'Learning',
            )
          : widget.devices.first,
    );

    final activeTarget = SignalListItem(
      id: baseTarget.id,
      name: baseTarget.name,
      rssi: _smoothedRssi == -100 ? baseTarget.rssi : _smoothedRssi.round(),
      trend: _trend == 'unknown' ? baseTarget.trend : _trend,
      stability: baseTarget.stability,
      distanceMeters: _distanceMeters == 99
          ? baseTarget.distanceMeters
          : _distanceMeters,
      distanceBand: _distanceBand == 'Far' && _smoothedRssi == -100
          ? baseTarget.distanceBand
          : _distanceBand,
      directionHint: widget.bluetoothService.getDirectionHint(
        _trend == 'unknown' ? baseTarget.trend : _trend,
      ),
      isTarget: baseTarget.isTarget,
      isPrimaryTarget: true,
    );

    final focusedDevices = widget.targetDeviceId == null
        ? widget.devices.take(4).toList(growable: false)
        : widget.devices
              .where(
                (device) =>
                    device.id == widget.targetDeviceId ||
                    device.isPrimaryTarget,
              )
              .followedBy(
                widget.devices.where(
                  (device) =>
                      device.id != widget.targetDeviceId &&
                      !device.isPrimaryTarget,
                ),
              )
              .take(4)
              .map(
                (device) =>
                    device.id == activeTarget.id ? activeTarget : device,
              )
              .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: const Text('Smart Tracker')),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final pulse = _controller.value;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF182C56), Color(0xFF243B6B)],
                    ),
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1A2F5B).withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Tracking: ${activeTarget.name}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _TrackerChip(
                            label: activeTarget.distanceBand,
                            icon: Icons.tune,
                            color: _bandColor(activeTarget.distanceBand),
                          ),
                          _TrackerChip(
                            label: '${activeTarget.rssi} dBm',
                            icon: Icons.signal_cellular_alt,
                            color: const Color(0xFFE8EDF8),
                          ),
                          _TrackerChip(
                            label: activeTarget.directionHint,
                            icon: _trendIcon(activeTarget.trend),
                            color: const Color(0xFFB8F0C9),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _movementText(activeTarget.trend),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xFF444444),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 340,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = math.min(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      final center = size / 2;

                      return Center(
                        child: SizedBox(
                          width: size,
                          height: size,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              for (final scale in [1.0, 0.68, 0.36])
                                Container(
                                  width: size * scale,
                                  height: size * scale,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFE6E2DE),
                                      width: 1.3,
                                    ),
                                  ),
                                ),
                              Container(
                                width: 22 + (pulse * 14),
                                height: 22 + (pulse * 14),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _bandColor(
                                    activeTarget.distanceBand,
                                  ).withValues(alpha: 0.16),
                                ),
                              ),
                              Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFFF7070),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFFFF7070,
                                      ).withValues(alpha: 0.35),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                              ),
                              for (
                                int index = 0;
                                index < focusedDevices.length;
                                index++
                              )
                                Builder(
                                  builder: (context) {
                                    final device = focusedDevices[index];
                                    final isTarget =
                                        device.id == activeTarget.id;
                                    final angle = (index * 1.7) - 2.0;
                                    final radius =
                                        center *
                                        _ringFactor(device.distanceBand);
                                    final dx = isTarget
                                        ? ((_currentPoint.dx - 0.5) * size)
                                        : math.cos(angle) * radius;
                                    final dy = isTarget
                                        ? ((_currentPoint.dy - 0.5) * size)
                                        : math.sin(angle) * radius;
                                    final markerColor = isTarget
                                        ? const Color(0xFFFF7070)
                                        : const Color(0xFFFFB020);

                                    return Positioned(
                                      left: center + dx - (isTarget ? 14 : 11),
                                      top: center + dy - (isTarget ? 14 : 11),
                                      child: Column(
                                        children: [
                                          Container(
                                            width: isTarget ? 28 : 22,
                                            height: isTarget ? 28 : 22,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: markerColor,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: markerColor.withValues(
                                                    alpha: 0.35,
                                                  ),
                                                  blurRadius: 10,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Icon(
                                            _trendIcon(device.trend),
                                            color: Colors.black87,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                if (focusedDevices.isNotEmpty)
                  _LockedTargetCard(
                    device: activeTarget,
                    movementText: _movementText(activeTarget.trend),
                    trendIcon: _trendIcon(activeTarget.trend),
                    accent: _bandColor(activeTarget.distanceBand),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TrackerChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _TrackerChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LockedTargetCard extends StatelessWidget {
  final SignalListItem device;
  final String movementText;
  final IconData trendIcon;
  final Color accent;

  const _LockedTargetCard({
    required this.device,
    required this.movementText,
    required this.trendIcon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE7E7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFF7F7F), width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(trendIcon, size: 26, color: const Color(0xFF3D2A2A)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2F2222),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${device.distanceBand}  |  ${device.distanceMeters.toStringAsFixed(1)} m  |  ${device.rssi} dBm',
                  style: const TextStyle(
                    fontSize: 17,
                    color: Color(0xFF4D4343),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  movementText,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.25,
                    color: Color(0xFF4D4343),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE1D5D5)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.power_settings_new, size: 18),
                SizedBox(width: 8),
                Text('Locked', style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
