import 'dart:math';

import 'package:flutter/material.dart';

class EmergencyBroadcastScreen extends StatefulWidget {
  const EmergencyBroadcastScreen({super.key});

  @override
  State<EmergencyBroadcastScreen> createState() =>
      _EmergencyBroadcastScreenState();
}

class _EmergencyBroadcastScreenState extends State<EmergencyBroadcastScreen> {
  bool isBroadcasting = false;
  late String emergencyId;

  @override
  void initState() {
    super.initState();
    emergencyId = _generateEmergencyId();
  }

  String _generateEmergencyId() {
    final random = Random();
    final suffix = 1000 + random.nextInt(9000);
    return 'RLK-$suffix';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency Broadcast')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'EMERGENCY MODE',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isBroadcasting
                        ? 'Broadcast active. Nearby rescuers can use this ID as a target signal.'
                        : 'Broadcast inactive. Turn this on if you are trapped and need rescuers to track your signal.',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Broadcast ID: $emergencyId',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SwitchListTile.adaptive(
              value: isBroadcasting,
              title: const Text('I am trapped'),
              subtitle: const Text(
                'Prototype broadcast mode for signal-emitting rescue devices.',
              ),
              onChanged: (value) {
                setState(() {
                  isBroadcasting = value;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      value
                          ? 'Emergency broadcast enabled'
                          : 'Emergency broadcast disabled',
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reality Check',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'This screen represents the emergency broadcast workflow. A full BLE peripheral advertiser can be added later so this ID becomes a real beacon.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
