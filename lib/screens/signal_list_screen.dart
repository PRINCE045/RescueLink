import 'package:flutter/material.dart';

import '../models/signal_model.dart';

class SignalListScreen extends StatelessWidget {
  final List<SignalListItem> signals;
  final String? lockedDeviceId;

  const SignalListScreen({
    super.key,
    required this.signals,
    required this.lockedDeviceId,
  });

  String _trendLabel(String trend) {
    switch (trend) {
      case 'closer':
        return 'Closer';
      case 'farther':
        return 'Farther';
      case 'stable':
        return 'Stable';
      default:
        return 'Learning';
    }
  }

  Color _trendColor(String trend) {
    switch (trend) {
      case 'closer':
        return Colors.green;
      case 'farther':
        return Colors.orange;
      case 'stable':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Color _distanceBandColor(String band) {
    switch (band) {
      case 'Near':
        return Colors.redAccent;
      case 'Medium':
        return Colors.amber.shade700;
      default:
        return Colors.lightBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detected Devices')),
      body: signals.isEmpty
          ? const Center(
              child: Text('No devices detected yet. Start a scan first.'),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.blueGrey.shade100),
                  ),
                  child: const Text(
                    'Lock one device to filter the tracker. Near signals are strongest, and direction updates are based on movement.',
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: signals.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final signal = signals[index];
                      final isLocked = signal.id == lockedDeviceId;
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: isLocked
                                        ? Colors.red.shade100
                                        : signal.isPrimaryTarget
                                        ? Colors.orange.shade100
                                        : Colors.blue.shade100,
                                    child: Icon(
                                      isLocked
                                          ? Icons.gps_fixed
                                          : signal.isPrimaryTarget
                                          ? Icons.track_changes
                                          : Icons.bluetooth_searching,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          signal.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          signal.id,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.pop(context, signal.id),
                                    child: Text(
                                      isLocked ? 'Locked' : 'Lock Target',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricChip(
                                      label: 'RSSI',
                                      value: '${signal.rssi} dBm',
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricChip(
                                      label: 'Distance',
                                      value: signal.distanceBand,
                                      color: _distanceBandColor(
                                        signal.distanceBand,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricChip(
                                      label: 'Direction',
                                      value: signal.directionHint,
                                      color: _trendColor(signal.trend),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Chip(
                                      avatar: const Icon(Icons.social_distance),
                                      label: Text(
                                        '${signal.distanceMeters.toStringAsFixed(1)} m',
                                      ),
                                    ),
                                    Chip(
                                      avatar: const Icon(Icons.explore),
                                      label: Text(_trendLabel(signal.trend)),
                                    ),
                                    Chip(
                                      avatar: const Icon(Icons.tune),
                                      label: Text(
                                        '${signal.stability}/10 stable',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (signal.isTarget ||
                                  signal.isPrimaryTarget ||
                                  isLocked)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Chip(
                                      avatar: Icon(
                                        isLocked
                                            ? Icons.filter_center_focus
                                            : signal.isPrimaryTarget
                                            ? Icons.radar
                                            : Icons.adjust,
                                        size: 18,
                                      ),
                                      label: Text(
                                        isLocked
                                            ? 'Tracker filter active'
                                            : signal.isPrimaryTarget
                                            ? 'Primary target'
                                            : 'Possible target',
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
