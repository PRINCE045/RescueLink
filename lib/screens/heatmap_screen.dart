import 'package:flutter/material.dart';

import '../models/search_zone.dart';

class HeatmapScreen extends StatelessWidget {
  final double confidence;
  final List<SearchZone> zones;

  const HeatmapScreen({
    super.key,
    required this.confidence,
    required this.zones,
  });

  Color getColorForSignal(double signalStrength) {
    if (signalStrength > 75) return Colors.red;
    if (signalStrength > 55) return Colors.deepOrange;
    if (signalStrength > 35) return Colors.orangeAccent;
    return Colors.lightGreen;
  }

  @override
  Widget build(BuildContext context) {
    final bestZone = [...zones]
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final topZone = bestZone.isEmpty ? null : bestZone.first;

    return Scaffold(
      appBar: AppBar(title: const Text('Confidence Heatmap')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: ListTile(
                title: Text('Confidence ${confidence.toStringAsFixed(1)}%'),
                subtitle: Text(
                  topZone == null
                      ? 'Best zone unavailable'
                      : 'Best zone: (${topZone.x}, ${topZone.y})',
                ),
                trailing: const Icon(Icons.grid_on),
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
              ),
              itemCount: zones.length,
              itemBuilder: (context, index) {
                final zone = zones[index];
                final isBest = topZone?.x == zone.x && topZone?.y == zone.y;
                return Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: getColorForSignal(zone.confidence),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isBest ? Colors.black : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${zone.x},${zone.y}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          zone.confidence.toStringAsFixed(0),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        if (isBest)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Icon(Icons.place, size: 18),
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
