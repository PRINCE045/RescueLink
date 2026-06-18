import 'package:flutter/material.dart';

class SoundScreen extends StatelessWidget {
  final bool soundDetected;
  final double soundLevel;
  final String stage;

  const SoundScreen({
    super.key,
    required this.soundDetected,
    required this.soundLevel,
    required this.stage,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedLevel = (soundLevel / 100).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(title: const Text('Sound Monitor')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      soundDetected
                          ? 'Human-like sound confirmed'
                          : 'Listening for patterns',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: normalizedLevel,
                      minHeight: 12,
                    ),
                    const SizedBox(height: 12),
                    Text('Level: ${soundLevel.toStringAsFixed(1)} / 100'),
                    Text('Stage: $stage'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(16, (index) {
                  final barValue =
                      ((normalizedLevel * 100) +
                              (index.isEven ? 8 : -4) -
                              index * 2)
                          .clamp(12, 100)
                          .toDouble();
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      height: barValue * 2.1,
                      decoration: BoxDecoration(
                        color: soundDetected
                            ? Colors.redAccent.withValues(alpha: 0.75)
                            : Colors.blueGrey.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
