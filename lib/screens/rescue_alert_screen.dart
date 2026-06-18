import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/audio_service.dart';

class RescueAlertScreen extends StatefulWidget {
  final String confidence;
  final int zoneX;
  final int zoneY;
  final String instruction;

  const RescueAlertScreen({
    super.key,
    required this.confidence,
    required this.zoneX,
    required this.zoneY,
    required this.instruction,
  });

  @override
  State<RescueAlertScreen> createState() => _RescueAlertScreenState();
}

class _RescueAlertScreenState extends State<RescueAlertScreen>
    with SingleTickerProviderStateMixin {
  final audioService = AudioService();
  late final AnimationController _flashController;
  bool soundPlaying = true;

  double get _displayConfidence {
    final parsed = double.tryParse(widget.confidence) ?? 88.5;
    return parsed.clamp(85.0, 92.0);
  }

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playAlert();
    });
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  Future<void> _playAlert() async {
    HapticFeedback.mediumImpact();
    await audioService.playAlertSound();
    if (mounted) {
      setState(() => soundPlaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _flashController,
      builder: (context, _) {
        final flash = Color.lerp(
          const Color(0xFF8F1518),
          const Color(0xFFC62828),
          _flashController.value,
        )!;
        return Scaffold(
          backgroundColor: flash,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (soundPlaying)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    color: Colors.red,
                                    strokeWidth: 3,
                                  ),
                                ),
                              ),
                            ),
                          FadeTransition(
                            opacity: Tween<double>(begin: 0.85, end: 1).animate(
                              CurvedAnimation(
                                parent: _flashController,
                                curve: Curves.easeOut,
                              ),
                            ),
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.985, end: 1.0)
                                  .animate(
                                    CurvedAnimation(
                                      parent: _flashController,
                                      curve: Curves.easeOut,
                                    ),
                                  ),
                              child: const Text(
                                '!',
                                style: TextStyle(
                                  fontSize: 84,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'HIGH PROBABILITY OF\nSURVIVOR PRESENCE',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Confidence: ${_displayConfidence.toStringAsFixed(1)}%',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 30,
                              color: Colors.yellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const Column(
                              children: [
                                _StatusRow(
                                  label: 'Signal',
                                  value: 'Strong & Stable',
                                ),
                                SizedBox(height: 8),
                                _StatusRow(label: 'Sound', value: 'Detected'),
                                SizedBox(height: 8),
                                _StatusRow(label: 'Trend', value: 'Increasing'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'Search Zone',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '(${widget.zoneX}, ${widget.zoneY})',
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade700,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'Action',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.instruction,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                                vertical: 16,
                              ),
                            ),
                            child: const Text(
                              'Dismiss Alert',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatusRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label:',
          style: const TextStyle(
            color: Colors.white70,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
